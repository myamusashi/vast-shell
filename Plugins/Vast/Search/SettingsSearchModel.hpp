#pragma once

#include "SettingsSearchIndex.hpp"

#include <qabstractitemmodel.h>
#include <qatomic.h>
#include <qbytearray.h>
#include <qcontainerfwd.h>
#include <qhash.h>
#include <qnamespace.h>
#include <qobject.h>
#include <qstring.h>
#include <qtclasshelpermacros.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <qvariant.h>
#include <QtQmlIntegration/qqmlintegration.h>

#include <memory>
#include <vector>

namespace vast {

    // QML-exposed list model backing Settings search. Scans QML pages off the
    // UI thread via JobExecutor, merges dynamic Hyprland schema entries, and
    // executes instant multi-field ranked queries against SettingsSearchIndex.
    // Ownership: QML-owned when instantiated declaratively in QML.
    class SettingsSearchModel : public QAbstractListModel {
        Q_OBJECT
        QML_ELEMENT
        Q_DISABLE_COPY(SettingsSearchModel)

        Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
        Q_PROPERTY(int maxResults READ maxResults WRITE setMaxResults NOTIFY maxResultsChanged)
        Q_PROPERTY(bool indexing READ indexing NOTIFY indexingChanged)
        Q_PROPERTY(int indexedCount READ indexedCount NOTIFY indexedCountChanged)
        Q_PROPERTY(int count READ count NOTIFY countChanged)

      public:
        enum class Roles : uint16_t {
            PageIndexRole = Qt::UserRole,
            PageLabelRole,
            GroupLabelRole,
            PageIconRole,
            CardTitleRole,
            CardKeyRole,
            OptionLabelRole,
            OptionKeyRole,
            DescriptionRole,
            TechnicalKeyRole,
            MatchedReasonRole,
            ScoreRole,
        };
        Q_ENUM(Roles)

        explicit SettingsSearchModel(QObject* parent = nullptr);
        ~SettingsSearchModel() override;
        SettingsSearchModel(SettingsSearchModel&&)                             = delete;
        SettingsSearchModel&                  operator=(SettingsSearchModel&&) = delete;

        [[nodiscard]] int                     rowCount(const QModelIndex& parent = {}) const override;
        [[nodiscard]] QVariant                data(const QModelIndex& index, int role = Qt::DisplayRole) const override;
        [[nodiscard]] QHash<int, QByteArray>  roleNames() const override;

        [[nodiscard]] QString                 query() const;
        void                                  setQuery(const QString& query);

        [[nodiscard]] int                     maxResults() const;
        void                                  setMaxResults(int maxResults);

        [[nodiscard]] bool                    indexing() const;
        [[nodiscard]] int                     indexedCount() const;
        [[nodiscard]] int                     count() const;

        Q_INVOKABLE void                      indexSettings(const QString& settingsDir, const QVariantList& pageDescriptors, const QVariantList& dynamicEntries = {});
        Q_INVOKABLE void                      retranslate();
        Q_INVOKABLE void                      clear();
        [[nodiscard]] Q_INVOKABLE QVariantMap entryAt(int row) const;
        [[nodiscard]] Q_INVOKABLE QString     highlight(const QString& text, const QString& color) const;

      Q_SIGNALS:
        void queryChanged();
        void maxResultsChanged();
        void indexingChanged();
        void indexedCountChanged();
        void countChanged();

      private:
        void                           runQuery();
        void                           applyIndexedEntries(std::vector<SettingsRawEntry> entries);

        SettingsSearchIndex            mIndex;
        std::vector<SettingsSearchHit> mHits;
        QString                        mQuery;
        int                            mMaxResults = 10;
        bool                           mIndexing   = false;
        std::shared_ptr<QAtomicInt>    mGeneration;
    };

}
