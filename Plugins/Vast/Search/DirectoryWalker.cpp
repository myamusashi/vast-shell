#include "DirectoryWalker.hpp"
#include "../Core/FuzzyMatcher.hpp"
#include "../Jobs/JobExecutor.hpp"

#include <qcoreapplication.h>
#include <qdir.h>
#include <qfileinfo.h>
#include <qnamespace.h>
#include <qobjectdefs.h>
#include <qpointer.h>
#include <qset.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtmetamacros.h>
#include <qcontainerfwd.h>
#include <qvariant.h>
#include <algorithm>

namespace vast {

    namespace {
        constexpr int K_MAX_ENTRIES = 5000;

        struct WalkConfig {
            bool          showHidden;
            QStringList   nameFilters;
            QSet<QString> excludedDirs;
        };

        bool fileAccepted(const QString& fileName, const WalkConfig& cfg) {
            if (cfg.nameFilters.isEmpty())
                return true;
            return std::ranges::any_of(cfg.nameFilters, [&](const QString& pattern) { return QDir::match(pattern, fileName); });
        }

        void walkDir(const QString& absolutePath, const QString& relativePrefix, int remainingDepth, const WalkConfig& cfg, QSet<QString>& visited, int& budget,
                     QVariantList& out) {
            if (remainingDepth < 0 || budget <= 0)
                return;

            const QDir    dir(absolutePath);
            QDir::Filters filters = QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Readable;
            if (cfg.showHidden)
                filters |= QDir::Hidden;

            const auto infos = dir.entryInfoList(filters, QDir::DirsFirst | QDir::Name);

            for (const QFileInfo& info : infos) {
                if (budget <= 0)
                    return;

                const bool     isDir    = info.isDir();
                const QString& fileName = info.fileName();

                if (isDir && cfg.excludedDirs.contains(fileName))
                    continue;

                // FolderListModel parity: name filters gate files only.
                if (!isDir && !fileAccepted(fileName, cfg))
                    continue;

                const QString rel = relativePrefix.isEmpty() ? fileName : relativePrefix + QLatin1Char('/') + fileName;

                // The walked list is query-independent and stable across
                // keystrokes, so bake the scoring-ready forms of the path in
                // here once instead of re-encoding per search pass.
                const QString normRel = FuzzyMatcher::normalizeText(rel);

                QVariantMap   entry;
                entry.insert(QStringLiteral("fileName"), fileName);
                entry.insert(QStringLiteral("filePath"), info.absoluteFilePath());
                entry.insert(QStringLiteral("relativePath"), rel);
                entry.insert(QStringLiteral("relativePathNorm"), normRel);
                entry.insert(QStringLiteral("relativePathUtf8"), normRel.toUtf8());
                entry.insert(QStringLiteral("fileSize"), isDir ? 0 : info.size());
                entry.insert(QStringLiteral("fileModified"), info.lastModified());
                entry.insert(QStringLiteral("fileIsDir"), isDir);
                out.append(entry);
                --budget;

                if (isDir) {
                    const QString canonical = info.canonicalFilePath();
                    if (!canonical.isEmpty() && !visited.contains(canonical)) {
                        visited.insert(canonical);
                        walkDir(info.absoluteFilePath(), rel, remainingDepth - 1, cfg, visited, budget, out);
                    }
                }
            }
        }
    }

    DirectoryWalker::DirectoryWalker(QObject* parent) : QObject(parent) {}

    void DirectoryWalker::setWalking(bool v) {
        if (mWalking == v)
            return;
        mWalking = v;
        Q_EMIT walkingChanged();
    }

    void DirectoryWalker::requestWalk() {
        if (mRoots.isEmpty())
            return;

        const int generation = mGeneration.fetchAndAddRelaxed(1) + 1;
        setWalking(true);

        const WalkConfig                cfg{.showHidden = mShowHidden, .nameFilters = mNameFilters, .excludedDirs = QSet<QString>(mExcludedDirs.cbegin(), mExcludedDirs.cend())};
        const int                       maxDepth = mMaxDepth;
        const QStringList               roots    = mRoots;
        const QPointer<DirectoryWalker> self(this);
        vast::JobExecutor::instance().post([self, generation, cfg, maxDepth, roots]() {
            QVariantList  entries;
            int           budget = K_MAX_ENTRIES;
            QSet<QString> visited;

            for (const QString& root : roots) {
                const QDir dir(root);
                if (!dir.exists())
                    continue;

                const QString canonical = dir.canonicalPath();
                if (visited.contains(canonical))
                    continue;
                visited.insert(canonical);

                walkDir(dir.absolutePath(), QString(), maxDepth, cfg, visited, budget, entries);
                if (budget <= 0)
                    break;
            }

            auto* app = QCoreApplication::instance();
            if (!app)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, generation, entries = std::move(entries)]() mutable {
                    if (self.isNull() || self->mGeneration.loadRelaxed() != generation)
                        return;
                    self->setWalking(false);
                    Q_EMIT self->walkFinished(std::move(entries));
                },
                Qt::QueuedConnection);
        });
    }
}
