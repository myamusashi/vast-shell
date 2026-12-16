#include "SettingsSearchModel.hpp"

#include "../Jobs/JobExecutor.hpp"
#include "SettingsQmlScanner.hpp"
#include "SettingsSearchIndex.hpp"

#include <qabstractitemmodel.h>
#include <qatomic.h>
#include <qbytearray.h>
#include <qcontainerfwd.h>
#include <qcoreapplication.h>
#include <qhash.h>
#include <qnamespace.h>
#include <qobject.h>
#include <qobjectdefs.h>
#include <qpointer.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtmetamacros.h>
#include <qvariant.h>

#include <algorithm>
#include <cstddef>
#include <memory>
#include <utility>
#include <vector>

namespace vast {

    namespace {

        std::vector<SettingsPageDescriptor> parsePageDescriptors(const QVariantList& list) {
            std::vector<SettingsPageDescriptor> out;
            out.reserve(static_cast<size_t>(list.size()));

            for (const QVariant& v : list) {
                const QVariantMap      map = v.toMap();
                SettingsPageDescriptor desc;
                desc.pageIndex        = map.value(QStringLiteral("pageIndex"), -1).toInt();
                desc.pageLabel        = map.value(QStringLiteral("pageLabel")).toString();
                desc.sourcePageLabel  = map.value(QStringLiteral("sourcePageLabel"), desc.pageLabel).toString();
                desc.groupLabel       = map.value(QStringLiteral("groupLabel")).toString();
                desc.sourceGroupLabel = map.value(QStringLiteral("sourceGroupLabel"), desc.groupLabel).toString();
                desc.pageIcon         = map.value(QStringLiteral("pageIcon")).toString();
                desc.qmlFile          = map.value(QStringLiteral("qmlFile")).toString();
                desc.hyprlandCategory = map.value(QStringLiteral("hyprlandCategory")).toString();
                if (desc.pageIndex >= 0)
                    out.push_back(std::move(desc));
            }
            return out;
        }

        std::vector<SettingsRawEntry> parseDynamicEntries(const QVariantList& list) {
            std::vector<SettingsRawEntry> out;
            out.reserve(static_cast<size_t>(list.size()));

            for (const QVariant& v : list) {
                const QVariantMap map = v.toMap();
                SettingsRawEntry  entry;
                entry.pageIndex        = map.value(QStringLiteral("pageIndex"), -1).toInt();
                entry.pageLabel        = map.value(QStringLiteral("pageLabel")).toString();
                entry.sourcePageLabel  = map.value(QStringLiteral("sourcePageLabel"), entry.pageLabel).toString();
                entry.groupLabel       = map.value(QStringLiteral("groupLabel")).toString();
                entry.sourceGroupLabel = map.value(QStringLiteral("sourceGroupLabel"), entry.groupLabel).toString();
                entry.pageIcon         = map.value(QStringLiteral("pageIcon")).toString();
                entry.cardKey          = map.value(QStringLiteral("cardKey")).toString();
                entry.cardTitle        = map.value(QStringLiteral("cardTitle"), entry.cardKey).toString();
                if (entry.cardKey.isEmpty())
                    entry.cardKey = entry.cardTitle;
                entry.optionKey   = map.value(QStringLiteral("optionKey")).toString();
                entry.optionLabel = map.value(QStringLiteral("optionLabel")).toString();
                if (entry.optionKey.isEmpty() && !entry.optionLabel.isEmpty())
                    entry.optionKey = SettingsQmlScanner::cleanOptionLabel(entry.optionLabel);
                entry.description  = map.value(QStringLiteral("description")).toString();
                entry.technicalKey = map.value(QStringLiteral("technicalKey")).toString();
                entry.isDynamic    = true;

                const QVariant termsVar = map.value(QStringLiteral("extraTerms"));
                if (termsVar.canConvert<QStringList>()) {
                    entry.extraTerms = termsVar.toStringList();
                } else if (termsVar.canConvert<QVariantList>()) {
                    for (const QVariant& tv : termsVar.toList()) {
                        const QString s = tv.toString().trimmed();
                        if (!s.isEmpty())
                            entry.extraTerms.append(s);
                    }
                }

                if (entry.pageIndex >= 0 && (!entry.cardTitle.isEmpty() || !entry.optionLabel.isEmpty()))
                    out.push_back(std::move(entry));
            }
            return out;
        }

    }

    SettingsSearchModel::SettingsSearchModel(QObject* parent) : QAbstractListModel(parent), mGeneration(std::make_shared<QAtomicInt>(0)) {}

    SettingsSearchModel::~SettingsSearchModel() {
        mGeneration->fetchAndAddRelaxed(1);
    }

    int SettingsSearchModel::rowCount(const QModelIndex& parent) const {
        if (parent.isValid())
            return 0;
        return static_cast<int>(mHits.size());
    }

    QVariant SettingsSearchModel::data(const QModelIndex& index, int role) const {
        if (!index.isValid() || index.row() < 0 || static_cast<size_t>(index.row()) >= mHits.size())
            return {};

        const SettingsSearchHit& hit = mHits.at(static_cast<size_t>(index.row()));
        switch (static_cast<Roles>(role)) {
            case Roles::PageIndexRole: return hit.pageIndex;
            case Roles::PageLabelRole: return hit.pageLabel;
            case Roles::GroupLabelRole: return hit.groupLabel;
            case Roles::PageIconRole: return hit.pageIcon;
            case Roles::CardTitleRole: return hit.cardTitle;
            case Roles::CardKeyRole: return hit.cardKey;
            case Roles::OptionLabelRole: return hit.optionLabel;
            case Roles::OptionKeyRole: return hit.optionKey;
            case Roles::DescriptionRole: return hit.description;
            case Roles::TechnicalKeyRole: return hit.technicalKey;
            case Roles::MatchedReasonRole: return hit.matchedReason;
            case Roles::ScoreRole: return hit.score;
        }
        return {};
    }

    QHash<int, QByteArray> SettingsSearchModel::roleNames() const {
        return {
            {static_cast<int>(Roles::PageIndexRole), "pageIndex"},         {static_cast<int>(Roles::PageLabelRole), "pageLabel"},
            {static_cast<int>(Roles::GroupLabelRole), "groupLabel"},       {static_cast<int>(Roles::PageIconRole), "pageIcon"},
            {static_cast<int>(Roles::CardTitleRole), "cardTitle"},         {static_cast<int>(Roles::CardKeyRole), "cardKey"},
            {static_cast<int>(Roles::OptionLabelRole), "optionLabel"},     {static_cast<int>(Roles::OptionKeyRole), "optionKey"},
            {static_cast<int>(Roles::DescriptionRole), "description"},     {static_cast<int>(Roles::TechnicalKeyRole), "technicalKey"},
            {static_cast<int>(Roles::MatchedReasonRole), "matchedReason"}, {static_cast<int>(Roles::ScoreRole), "score"},
        };
    }

    QString SettingsSearchModel::query() const {
        return mQuery;
    }

    void SettingsSearchModel::setQuery(const QString& query) {
        if (mQuery == query)
            return;
        mQuery = query;
        Q_EMIT queryChanged();
        runQuery();
    }

    int SettingsSearchModel::maxResults() const {
        return mMaxResults;
    }

    void SettingsSearchModel::setMaxResults(int maxResults) {
        const int clamped = std::max(1, maxResults);
        if (mMaxResults == clamped)
            return;
        mMaxResults = clamped;
        Q_EMIT maxResultsChanged();
        runQuery();
    }

    bool SettingsSearchModel::indexing() const {
        return mIndexing;
    }

    int SettingsSearchModel::indexedCount() const {
        return mIndex.entryCount();
    }

    int SettingsSearchModel::count() const {
        return static_cast<int>(mHits.size());
    }

    void SettingsSearchModel::indexSettings(const QString& settingsDir, const QVariantList& pageDescriptors, const QVariantList& dynamicEntries) {
        const int                           generation = mGeneration->fetchAndAddRelaxed(1) + 1;
        std::vector<SettingsPageDescriptor> pages      = parsePageDescriptors(pageDescriptors);
        std::vector<SettingsRawEntry>       dynamics   = parseDynamicEntries(dynamicEntries);

        if (!mIndexing) {
            mIndexing = true;
            Q_EMIT indexingChanged();
        }

        const QPointer<SettingsSearchModel> guard(this);
        const std::shared_ptr<QAtomicInt>   genCounter = mGeneration;

        vast::JobExecutor::instance().post([guard, genCounter, generation, settingsDir, pages = std::move(pages), dynamics = std::move(dynamics)]() mutable {
            if (genCounter->loadRelaxed() != generation)
                return;

            std::vector<SettingsRawEntry> scanned = SettingsQmlScanner::scanPages(settingsDir, pages);
            scanned.reserve(scanned.size() + dynamics.size());
            for (auto& dyn : dynamics)
                scanned.push_back(std::move(dyn));

            if (genCounter->loadRelaxed() != generation)
                return;

            // Wrap in shared_ptr so QMetaObject::invokeMethod copies a
            // lightweight handle instead of moving the whole vector twice.
            auto* app = QCoreApplication::instance();
            if (!app)
                return;
            auto payload = std::make_shared<std::vector<SettingsRawEntry>>(std::move(scanned));
            QMetaObject::invokeMethod(
                app,
                [guard, genCounter, generation, payload = std::move(payload)]() {
                    if (!guard || genCounter->loadRelaxed() != generation)
                        return;
                    guard->applyIndexedEntries(std::move(*payload));
                },
                Qt::QueuedConnection);
        });
    }

    void SettingsSearchModel::applyIndexedEntries(std::vector<SettingsRawEntry> entries) {
        mIndex.setEntries(std::move(entries));
        if (mIndexing) {
            mIndexing = false;
            Q_EMIT indexingChanged();
        }
        Q_EMIT indexedCountChanged();
        runQuery();
    }

    void SettingsSearchModel::retranslate() {
        mIndex.retranslate();
        runQuery();
    }

    void SettingsSearchModel::clear() {
        setQuery({});
    }

    QVariantMap SettingsSearchModel::entryAt(int row) const {
        if (row < 0 || static_cast<size_t>(row) >= mHits.size())
            return {};

        const SettingsSearchHit& hit = mHits.at(static_cast<size_t>(row));
        return {
            {QStringLiteral("pageIndex"), hit.pageIndex},       {QStringLiteral("pageLabel"), hit.pageLabel},         {QStringLiteral("groupLabel"), hit.groupLabel},
            {QStringLiteral("pageIcon"), hit.pageIcon},         {QStringLiteral("cardTitle"), hit.cardTitle},         {QStringLiteral("cardKey"), hit.cardKey},
            {QStringLiteral("optionLabel"), hit.optionLabel},   {QStringLiteral("optionKey"), hit.optionKey},         {QStringLiteral("description"), hit.description},
            {QStringLiteral("technicalKey"), hit.technicalKey}, {QStringLiteral("matchedReason"), hit.matchedReason}, {QStringLiteral("score"), hit.score},
        };
    }

    QString SettingsSearchModel::highlight(const QString& text, const QString& color) const {
        return SettingsSearchIndex::highlightHtml(text, mQuery, color);
    }

    void SettingsSearchModel::runQuery() {
        const QString                  trimmed = mQuery.trimmed();

        std::vector<SettingsSearchHit> nextHits;
        if (!trimmed.isEmpty())
            nextHits = mIndex.search(trimmed, mMaxResults);

        const bool countDiff = (nextHits.size() != mHits.size());
        beginResetModel();
        mHits = std::move(nextHits);
        endResetModel();

        if (countDiff)
            Q_EMIT countChanged();
    }

}
