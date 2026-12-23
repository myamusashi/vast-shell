#pragma once

#include <memory>

#include <qhash.h>
#include <qlist.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qsavefile.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qvariant.h>

#include "CaptureTypes.hpp"

class QNetworkAccessManager;
class QNetworkReply;

namespace vast::capture {

    // Ownership: QML_SINGLETON owned by the QQmlEngine. Owns mNetwork via Qt parent-child
    // hierarchy and never exposes raw child QObject pointers to QML. Active download replies
    // are tracked in mActiveDownloads and aborted/deleted on cancel or destruction.
    class COcrLanguageManager : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(OcrLanguageManager)
        QML_SINGLETON

        Q_PROPERTY(QVariantList languages READ languages NOTIFY languagesChanged)
        Q_PROPERTY(QStringList installedLanguages READ installedLanguages NOTIFY languagesChanged)
        Q_PROPERTY(QString userTessdataDir READ userTessdataDir NOTIFY directoriesChanged)

      public:
        explicit COcrLanguageManager(QObject* parent = nullptr);
        ~COcrLanguageManager() override;
        Q_DISABLE_COPY_MOVE(COcrLanguageManager)

        [[nodiscard]] QVariantList languages() const {
            return mLanguages;
        }
        [[nodiscard]] QStringList installedLanguages() const {
            return mInstalledLanguages;
        }
        [[nodiscard]] QString userTessdataDir() const {
            return mUserTessdataDir;
        }

        // Thread-safe static resolution helpers used by both this singleton and background OCR workers.
        [[nodiscard]] static QString                 defaultUserTessdataDir();
        [[nodiscard]] static QStringList             defaultSystemTessdataDirs();
        [[nodiscard]] static QList<SOcrLanguageSpec> builtinCatalog();
        [[nodiscard]] static bool                    isValidLanguageCode(const QString& code);
        [[nodiscard]] static QString resolveTessdataDir(const QStringList& codes, const QString& userDir, const QStringList& systemDirs, QString* errorMessage = nullptr);
        static void                  pruneDanglingSymlinks(const QString& userDir);

        // C++ test helpers (not exposed to QML).
        void                              setDirectoriesForTesting(const QString& userDir, const QStringList& systemDirs);
        void                              setDownloadBaseUrlForTesting(const QString& baseUrl);

        Q_INVOKABLE void                  refresh();
        Q_INVOKABLE void                  downloadLanguage(const QString& code);
        Q_INVOKABLE void                  cancelDownload(const QString& code);
        Q_INVOKABLE bool                  removeLanguage(const QString& code);
        [[nodiscard]] Q_INVOKABLE QString resolveTessdataDirFor(const QStringList& codes) const;

      Q_SIGNALS:
        void languagesChanged();
        void directoriesChanged();
        void downloadStarted(const QString& code);
        void downloadFinished(const QString& code);
        void downloadFailed(const QString& code, const QString& reason);

      private:
        struct SActiveDownload {
            QNetworkReply*             reply = nullptr;
            std::unique_ptr<QSaveFile> file;
            qint64                     bytesWritten = 0;
            double                     progress     = 0.0;
            bool                       aborted      = false;
        };

        void                                             rebuildLanguageList();
        void                                             handleDownloadReadyRead(const QString& code);
        void                                             handleDownloadProgress(const QString& code, qint64 received, qint64 total);
        void                                             handleDownloadFinished(const QString& code);
        void                                             cleanupDownload(const QString& code, bool abortReply);

        QNetworkAccessManager*                           mNetwork = nullptr;
        QString                                          mUserTessdataDir;
        QStringList                                      mSystemTessdataDirs;
        QString                                          mDownloadBaseUrl;
        bool                                             mBaseUrlOverridden = false;

        QVariantList                                     mLanguages;
        QStringList                                      mInstalledLanguages;
        QHash<QString, std::shared_ptr<SActiveDownload>> mActiveDownloads;
    };

} // namespace vast::capture
