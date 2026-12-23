#include "OcrLanguageManager.hpp"

#include <algorithm>
#include <utility>

#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qnetworkaccessmanager.h>
#include <qnetworkreply.h>
#include <qnetworkrequest.h>
#include <qregularexpression.h>
#include <qset.h>
#include <qstandardpaths.h>
#include <qurl.h>

namespace vast::capture {

    namespace {
        constexpr int    K_TRANSFER_TIMEOUT_MS = 60000;
        constexpr qint64 K_MAX_MODEL_BYTES     = 64LL * 1024LL * 1024LL;

        // Pinned tessdata_fast 4.1.0 release for deterministic, compact (~1-4 MB) LSTM models.
        QString defaultDownloadBaseUrl() {
            return QStringLiteral("https://github.com/tesseract-ocr/tessdata_fast/raw/4.1.0");
        }

        [[nodiscard]] QString trainedDataFileName(const QString& code) {
            return code + QStringLiteral(".traineddata");
        }

        [[nodiscard]] bool hasUsableTrainedData(const QString& dirPath, const QString& code) {
            if (dirPath.isEmpty())
                return false;
            const QFileInfo info(QDir(dirPath).filePath(trainedDataFileName(code)));
            return info.exists() && info.isFile() && info.size() > 0;
        }

        [[nodiscard]] QString findInDirs(const QStringList& dirs, const QString& code) {
            for (const QString& dir : dirs) {
                if (hasUsableTrainedData(dir, code))
                    return dir;
            }
            return {};
        }

        [[nodiscard]] QStringList scanTrainedDataCodes(const QString& dirPath, bool skipSymlinks) {
            QStringList codes;
            if (dirPath.isEmpty())
                return codes;

            const QDir dir(dirPath);
            if (!dir.exists())
                return codes;

            const QFileInfoList entries = dir.entryInfoList({QStringLiteral("*.traineddata")}, QDir::Files | QDir::Readable);
            for (const QFileInfo& info : entries) {
                if (skipSymlinks && info.isSymLink())
                    continue;
                if (info.size() <= 0)
                    continue;
                const QString code = info.completeBaseName();
                if (code == QLatin1String("osd") || !COcrLanguageManager::isValidLanguageCode(code))
                    continue;
                codes.push_back(code);
            }
            return codes;
        }
    } // namespace

    COcrLanguageManager::COcrLanguageManager(QObject* parent) :
        QObject(parent), mNetwork(new QNetworkAccessManager(this)), mUserTessdataDir(defaultUserTessdataDir()), mSystemTessdataDirs(defaultSystemTessdataDirs()),
        mDownloadBaseUrl(defaultDownloadBaseUrl()) {
        refresh();
    }

    COcrLanguageManager::~COcrLanguageManager() {
        const QStringList activeCodes = mActiveDownloads.keys();
        for (const QString& code : activeCodes)
            cleanupDownload(code, true);
    }

    QString COcrLanguageManager::defaultUserTessdataDir() {
        QString dataDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
        if (dataDir.isEmpty())
            dataDir = QDir::homePath() + QStringLiteral("/.local/share");
        return QDir::cleanPath(dataDir + QStringLiteral("/vast-shell/tessdata"));
    }

    QStringList COcrLanguageManager::defaultSystemTessdataDirs() {
        QStringList dirs;
        auto        appendUnique = [&dirs](const QString& candidate) {
            if (candidate.isEmpty())
                return;
            const QString cleaned = QDir::cleanPath(candidate);
            if (!dirs.contains(cleaned))
                dirs.push_back(cleaned);
        };

        const QString envPrefix = qEnvironmentVariable("TESSDATA_PREFIX");
        if (!envPrefix.isEmpty()) {
            appendUnique(envPrefix);
            appendUnique(envPrefix + QStringLiteral("/tessdata"));
        }

        appendUnique(QStringLiteral("/usr/share/tessdata"));
        appendUnique(QStringLiteral("/usr/share/tesseract-ocr/5/tessdata"));
        appendUnique(QStringLiteral("/usr/share/tesseract-ocr/4.00/tessdata"));
        return dirs;
    }

    QList<SOcrLanguageSpec> COcrLanguageManager::builtinCatalog() {
        return {
            {.code = QStringLiteral("eng"), .displayName = QStringLiteral("English")},
            {.code = QStringLiteral("ind"), .displayName = QStringLiteral("Indonesian")},
            {.code = QStringLiteral("jpn"), .displayName = QStringLiteral("Japanese")},
            {.code = QStringLiteral("kor"), .displayName = QStringLiteral("Korean")},
            {.code = QStringLiteral("chi_sim"), .displayName = QStringLiteral("Chinese (Simplified)")},
            {.code = QStringLiteral("chi_tra"), .displayName = QStringLiteral("Chinese (Traditional)")},
            {.code = QStringLiteral("deu"), .displayName = QStringLiteral("German")},
            {.code = QStringLiteral("fra"), .displayName = QStringLiteral("French")},
            {.code = QStringLiteral("spa"), .displayName = QStringLiteral("Spanish")},
            {.code = QStringLiteral("por"), .displayName = QStringLiteral("Portuguese")},
            {.code = QStringLiteral("ita"), .displayName = QStringLiteral("Italian")},
            {.code = QStringLiteral("nld"), .displayName = QStringLiteral("Dutch")},
            {.code = QStringLiteral("rus"), .displayName = QStringLiteral("Russian")},
            {.code = QStringLiteral("ukr"), .displayName = QStringLiteral("Ukrainian")},
            {.code = QStringLiteral("ara"), .displayName = QStringLiteral("Arabic")},
            {.code = QStringLiteral("hin"), .displayName = QStringLiteral("Hindi")},
            {.code = QStringLiteral("tha"), .displayName = QStringLiteral("Thai")},
            {.code = QStringLiteral("vie"), .displayName = QStringLiteral("Vietnamese")},
            {.code = QStringLiteral("pol"), .displayName = QStringLiteral("Polish")},
            {.code = QStringLiteral("tur"), .displayName = QStringLiteral("Turkish")},
        };
    }

    bool COcrLanguageManager::isValidLanguageCode(const QString& code) {
        static const QRegularExpression kPattern(QStringLiteral("^[a-z]{2,4}(_[a-z]{2,8})?$"));
        return kPattern.match(code).hasMatch();
    }

    void COcrLanguageManager::pruneDanglingSymlinks(const QString& userDir) {
        if (userDir.isEmpty())
            return;

        const QDir dir(userDir);
        if (!dir.exists())
            return;

        const QFileInfoList entries = dir.entryInfoList({QStringLiteral("*.traineddata")}, QDir::Files | QDir::System | QDir::Hidden);
        for (const QFileInfo& info : entries) {
            if (!info.isSymLink())
                continue;
            const QFileInfo target(info.symLinkTarget());
            if (!target.exists())
                QFile::remove(info.absoluteFilePath());
        }
    }

    QString COcrLanguageManager::resolveTessdataDir(const QStringList& codes, const QString& userDir, const QStringList& systemDirs, QString* errorMessage) {
        QStringList cleanCodes;
        cleanCodes.reserve(codes.size());
        for (const QString& raw : codes) {
            const QString trimmed = raw.trimmed();
            if (isValidLanguageCode(trimmed) && !cleanCodes.contains(trimmed))
                cleanCodes.push_back(trimmed);
        }
        if (cleanCodes.isEmpty())
            cleanCodes.push_back(QStringLiteral("eng"));

        pruneDanglingSymlinks(userDir);

        // Fast path 1: all requested languages live together in one system directory (zero writes).
        for (const QString& sysDir : systemDirs) {
            const bool allPresent = std::ranges::all_of(cleanCodes, [&sysDir](const QString& code) { return hasUsableTrainedData(sysDir, code); });
            if (allPresent)
                return sysDir;
        }

        // Fast path 2: all requested languages are already present in the user directory.
        const bool allInUser = std::ranges::all_of(cleanCodes, [&userDir](const QString& code) { return hasUsableTrainedData(userDir, code); });
        if (allInUser)
            return userDir;

        // Mixed path: combine system-bundled and user-downloaded languages via symlinks in userDir.
        QStringList                        missing;
        QList<std::pair<QString, QString>> neededLinks;
        for (const QString& code : cleanCodes) {
            if (hasUsableTrainedData(userDir, code))
                continue;
            const QString sysDir = findInDirs(systemDirs, code);
            if (sysDir.isEmpty()) {
                missing.push_back(code);
                continue;
            }
            neededLinks.push_back({QDir(sysDir).filePath(trainedDataFileName(code)), QDir(userDir).filePath(trainedDataFileName(code))});
        }

        if (!missing.isEmpty()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Missing OCR language pack(s): %1. Download them in Settings → Capture.").arg(missing.join(QStringLiteral(", ")));
            return {};
        }

        const QDir dir(userDir);
        if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to create OCR data directory: %1").arg(userDir);
            return {};
        }

        for (const auto& [srcPath, dstPath] : neededLinks) {
            const QFileInfo dstInfo(dstPath);
            if (dstInfo.isSymLink())
                QFile::remove(dstPath);
            if (!QFile::link(srcPath, dstPath) && !QFile::copy(srcPath, dstPath)) {
                if (errorMessage != nullptr)
                    *errorMessage = QStringLiteral("Failed to link OCR language data into %1").arg(userDir);
                return {};
            }
        }

        return userDir;
    }

    void COcrLanguageManager::setDirectoriesForTesting(const QString& userDir, const QStringList& systemDirs) {
        mUserTessdataDir    = QDir::cleanPath(userDir);
        mSystemTessdataDirs = systemDirs;
        Q_EMIT directoriesChanged();
        refresh();
    }

    void COcrLanguageManager::setDownloadBaseUrlForTesting(const QString& baseUrl) {
        mDownloadBaseUrl   = baseUrl;
        mBaseUrlOverridden = !baseUrl.isEmpty();
        if (!mBaseUrlOverridden)
            mDownloadBaseUrl = defaultDownloadBaseUrl();
    }

    void COcrLanguageManager::refresh() {
        pruneDanglingSymlinks(mUserTessdataDir);
        rebuildLanguageList();
    }

    void COcrLanguageManager::downloadLanguage(const QString& code) {
        const QString trimmed = code.trimmed();
        if (!isValidLanguageCode(trimmed)) {
            Q_EMIT downloadFailed(code, QStringLiteral("Invalid OCR language code."));
            return;
        }

        if (mActiveDownloads.contains(trimmed))
            return;

        const QDir userDir(mUserTessdataDir);
        if (!userDir.exists() && !userDir.mkpath(QStringLiteral("."))) {
            Q_EMIT downloadFailed(trimmed, QStringLiteral("Failed to create directory: %1").arg(mUserTessdataDir));
            return;
        }

        const QString   targetPath = userDir.filePath(trainedDataFileName(trimmed));
        const QFileInfo existing(targetPath);
        if (existing.isSymLink())
            QFile::remove(targetPath);

        auto file = std::make_unique<QSaveFile>(targetPath);
        if (!file->open(QIODevice::WriteOnly)) {
            Q_EMIT downloadFailed(trimmed, QStringLiteral("Failed to open file for writing: %1").arg(file->errorString()));
            return;
        }

        const QUrl url(mDownloadBaseUrl + QLatin1Char('/') + trainedDataFileName(trimmed));
        if (!url.isValid() || (!mBaseUrlOverridden && url.scheme() != QLatin1String("https"))) {
            file->cancelWriting();
            Q_EMIT downloadFailed(trimmed, QStringLiteral("Invalid OCR language download URL."));
            return;
        }

        QNetworkRequest request(url);
        request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
        request.setTransferTimeout(K_TRANSFER_TIMEOUT_MS);
        request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("vast-shell-ocr/1.0"));

        QNetworkReply* reply = mNetwork->get(request);
        if (reply == nullptr) {
            file->cancelWriting();
            Q_EMIT downloadFailed(trimmed, QStringLiteral("Failed to start network download."));
            return;
        }

        auto state   = std::make_shared<SActiveDownload>();
        state->reply = reply;
        state->file  = std::move(file);
        mActiveDownloads.insert(trimmed, state);

        connect(reply, &QNetworkReply::readyRead, this, [this, trimmed]() { handleDownloadReadyRead(trimmed); });
        connect(reply, &QNetworkReply::downloadProgress, this, [this, trimmed](qint64 received, qint64 total) { handleDownloadProgress(trimmed, received, total); });
        connect(reply, &QNetworkReply::finished, this, [this, trimmed]() { handleDownloadFinished(trimmed); });

        rebuildLanguageList();
        Q_EMIT downloadStarted(trimmed);
    }

    void COcrLanguageManager::cancelDownload(const QString& code) {
        const QString trimmed = code.trimmed();
        if (!mActiveDownloads.contains(trimmed))
            return;
        cleanupDownload(trimmed, true);
        rebuildLanguageList();
    }

    bool COcrLanguageManager::removeLanguage(const QString& code) {
        const QString trimmed = code.trimmed();
        if (!isValidLanguageCode(trimmed))
            return false;

        if (mActiveDownloads.contains(trimmed))
            cleanupDownload(trimmed, true);

        const QString   targetPath = QDir(mUserTessdataDir).filePath(trainedDataFileName(trimmed));
        const QFileInfo info(targetPath);
        if (!info.exists() || info.isSymLink() || !info.isFile())
            return false;

        const bool removed = QFile::remove(targetPath);
        if (removed)
            rebuildLanguageList();
        return removed;
    }

    QString COcrLanguageManager::resolveTessdataDirFor(const QStringList& codes) const {
        return resolveTessdataDir(codes, mUserTessdataDir, mSystemTessdataDirs);
    }

    void COcrLanguageManager::rebuildLanguageList() {
        QSet<QString> bundledSet;
        for (const QString& sysDir : std::as_const(mSystemTessdataDirs)) {
            const QStringList sysCodes = scanTrainedDataCodes(sysDir, false);
            for (const QString& code : sysCodes)
                bundledSet.insert(code);
        }

        QSet<QString>     userOwnedSet;
        const QStringList userCodes = scanTrainedDataCodes(mUserTessdataDir, true);
        for (const QString& code : userCodes)
            userOwnedSet.insert(code);

        QList<SOcrLanguageSpec> ordered = builtinCatalog();
        QSet<QString>           knownCodes;
        for (const SOcrLanguageSpec& spec : std::as_const(ordered))
            knownCodes.insert(spec.code);

        QStringList extras;
        for (const QString& code : bundledSet) {
            if (!knownCodes.contains(code))
                extras.push_back(code);
        }
        for (const QString& code : userOwnedSet) {
            if (!knownCodes.contains(code) && !extras.contains(code))
                extras.push_back(code);
        }
        std::ranges::sort(extras);
        ordered.reserve(ordered.size() + extras.size());
        for (const QString& extra : extras)
            ordered.push_back(SOcrLanguageSpec{.code = extra, .displayName = extra.toUpper()});

        QVariantList nextLanguages;
        nextLanguages.reserve(ordered.size());
        QStringList nextInstalled;
        nextInstalled.reserve(ordered.size());

        for (const SOcrLanguageSpec& spec : std::as_const(ordered)) {
            const bool   bundled     = bundledSet.contains(spec.code);
            const bool   userOwned   = userOwnedSet.contains(spec.code);
            const bool   installed   = bundled || userOwned;
            const auto   dlIt        = mActiveDownloads.constFind(spec.code);
            const bool   downloading = dlIt != mActiveDownloads.constEnd();
            const double progress    = downloading ? dlIt.value()->progress : 0.0;

            if (installed)
                nextInstalled.push_back(spec.code);

            nextLanguages.push_back(QVariantMap{
                {QStringLiteral("code"), spec.code},
                {QStringLiteral("name"), spec.displayName},
                {QStringLiteral("installed"), installed},
                {QStringLiteral("bundled"), bundled},
                {QStringLiteral("removable"), userOwned && !bundled},
                {QStringLiteral("downloading"), downloading},
                {QStringLiteral("progress"), progress},
            });
        }

        mLanguages          = std::move(nextLanguages);
        mInstalledLanguages = std::move(nextInstalled);
        Q_EMIT languagesChanged();
    }

    void COcrLanguageManager::handleDownloadReadyRead(const QString& code) {
        const auto it = mActiveDownloads.constFind(code);
        if (it == mActiveDownloads.constEnd())
            return;

        const std::shared_ptr<SActiveDownload>& state = it.value();
        if (!state || state->aborted || state->reply == nullptr || !state->file)
            return;

        const QByteArray chunk = state->reply->readAll();
        if (chunk.isEmpty())
            return;

        if (state->bytesWritten + chunk.size() > K_MAX_MODEL_BYTES) {
            state->aborted = true;
            state->reply->abort();
            return;
        }

        if (state->file->write(chunk) != chunk.size()) {
            state->aborted = true;
            state->reply->abort();
            return;
        }

        state->bytesWritten += chunk.size();
    }

    void COcrLanguageManager::handleDownloadProgress(const QString& code, qint64 received, qint64 total) {
        const auto it = mActiveDownloads.constFind(code);
        if (it == mActiveDownloads.constEnd())
            return;

        const std::shared_ptr<SActiveDownload>& state = it.value();
        if (!state || total <= 0)
            return;

        const double ratio = std::clamp(static_cast<double>(received) / static_cast<double>(total), 0.0, 1.0);
        if (ratio - state->progress >= 0.02 || ratio >= 1.0) {
            state->progress = ratio;
            rebuildLanguageList();
        }
    }

    void COcrLanguageManager::handleDownloadFinished(const QString& code) {
        const std::shared_ptr<SActiveDownload> state = mActiveDownloads.take(code);
        if (!state)
            return;

        if (state->reply == nullptr) {
            rebuildLanguageList();
            return;
        }

        QNetworkReply* reply = state->reply;
        state->reply         = nullptr;

        // Flush any remaining unread bytes before checking completion.
        if (!state->aborted && state->file) {
            const QByteArray remaining = reply->readAll();
            if (!remaining.isEmpty()) {
                if (state->bytesWritten + remaining.size() > K_MAX_MODEL_BYTES || state->file->write(remaining) != remaining.size())
                    state->aborted = true;
                else
                    state->bytesWritten += remaining.size();
            }
        }

        const QVariant httpStatus = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute);
        const bool     httpOk     = !httpStatus.isValid() || (httpStatus.toInt() >= 200 && httpStatus.toInt() < 300);
        const auto     netError   = reply->error();
        const QString  errStr     = reply->errorString();
        reply->deleteLater();

        if (state->aborted || netError != QNetworkReply::NoError || !httpOk || state->bytesWritten <= 0) {
            if (state->file)
                state->file->cancelWriting();
            rebuildLanguageList();

            if (netError != QNetworkReply::OperationCanceledError || state->bytesWritten > K_MAX_MODEL_BYTES) {
                const QString reason = !httpOk ? QStringLiteral("HTTP %1 while downloading %2").arg(httpStatus.toInt()).arg(code) :
                                                 (state->bytesWritten > K_MAX_MODEL_BYTES ? QStringLiteral("Language model exceeded maximum allowed size.") :
                                                                                            (errStr.isEmpty() ? QStringLiteral("Download failed.") : errStr));
                Q_EMIT downloadFailed(code, reason);
            }
            return;
        }

        if (!state->file || !state->file->commit()) {
            const QString commitErr = state->file ? state->file->errorString() : QStringLiteral("Missing output file.");
            rebuildLanguageList();
            Q_EMIT downloadFailed(code, QStringLiteral("Failed to save %1: %2").arg(code, commitErr));
            return;
        }

        rebuildLanguageList();
        Q_EMIT downloadFinished(code);
    }

    void COcrLanguageManager::cleanupDownload(const QString& code, bool abortReply) {
        const std::shared_ptr<SActiveDownload> state = mActiveDownloads.take(code);
        if (!state)
            return;

        state->aborted = true;
        if (state->file)
            state->file->cancelWriting();
        if (state->reply != nullptr) {
            QNetworkReply* reply = state->reply;
            state->reply         = nullptr;
            reply->disconnect(this);
            if (abortReply)
                reply->abort();
            reply->deleteLater();
        }
    }

} // namespace vast::capture
