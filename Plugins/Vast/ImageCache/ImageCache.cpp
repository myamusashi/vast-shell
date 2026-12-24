#include "ImageCache.hpp"
#include "../Jobs/JobExecutor.hpp"

#include <qassert.h>
#include <qbuffer.h>
#include <qbytearray.h>
#include <qcoreapplication.h>
#include <qcryptographichash.h>
#include <qdatetime.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qimagereader.h>
#include <qjsengine.h>
#include <qlogging.h>
#include <qnamespace.h>
#include <qnetworkaccessmanager.h>
#include <qnetworkreply.h>
#include <qnetworkrequest.h>
#include <qobject.h>
#include <qpair.h>
#include <qpointer.h>
#include <qqmlengine.h>
#include <qquickimageprovider.h>
#include <qsavefile.h>
#include <qstandardpaths.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <qurl.h>

#include <algorithm>
#include <expected>

using namespace Qt::StringLiterals;

namespace {

    constexpr qsizetype   K_MAX_IMAGE_BYTES  = 20 * 1024 * 1024;
    constexpr qsizetype   K_MAX_ART_FILES    = 200;
    constexpr int         K_FETCH_TIMEOUT_MS = 15000;

    [[nodiscard]] QString sha256Hex(const QByteArray& bytes) {
        return QString::fromLatin1(QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex());
    }

    [[nodiscard]] QString urlIndexKey(const QString& source) {
        return u"u:"_s + sha256Hex(source.toUtf8());
    }

    [[nodiscard]] QString fallbackIndexKey(const QString& fallbackKey) {
        return u"k:"_s + sha256Hex(fallbackKey.toUtf8());
    }

    [[nodiscard]] QString fileSignatureKey(const QString& localPath, qint64 mtimeMs, qint64 sizeBytes) {
        const QString sig = u"%1|%2|%3"_s.arg(localPath, QString::number(mtimeMs), QString::number(sizeBytes));
        return u"f:"_s + sha256Hex(sig.toUtf8());
    }

    [[nodiscard]] QString localPathFromUrl(const QString& urlOrPath) {
        if (urlOrPath.startsWith(u"file://"_s)) {
            const QUrl parsed(urlOrPath);
            if (parsed.isLocalFile()) {
                const QString decoded = parsed.toLocalFile();
                if (!decoded.isEmpty())
                    return decoded;
            }
            return ImageCacheIndex::fromFileUrl(urlOrPath);
        }
        return urlOrPath;
    }

    [[nodiscard]] bool isInsideDir(const QString& filePath, const QString& dirPath) {
        const QString cleanFile = QDir::cleanPath(filePath);
        const QString cleanDir  = QDir::cleanPath(dirPath);
        return cleanFile.startsWith(cleanDir + u'/');
    }

    [[nodiscard]] QString sanitizeFormatExtension(const QByteArray& rawFormat) {
        QString ext;
        for (const char ch : rawFormat.toLower()) {
            if ((ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9'))
                ext.append(QLatin1Char(ch));
            if (ext.size() >= 8)
                break;
        }
        if (ext == u"jpeg"_s)
            return u"jpg"_s;
        return ext.isEmpty() ? u"img"_s : ext;
    }

    // Worker-thread helper: validates image bytes and atomically writes them
    // under a content-addressed filename inside cacheDir.
    [[nodiscard]] QString writeValidatedImageBytes(QByteArray data, const QString& cacheDir) {
        if (data.isEmpty() || data.size() > K_MAX_IMAGE_BYTES)
            return {};

        QBuffer buffer(&data);
        if (!buffer.open(QIODevice::ReadOnly))
            return {};

        QImageReader     reader(&buffer);
        const QByteArray format = reader.format();
        if (!reader.canRead())
            return {};
        if (!reader.size().isValid() && reader.read().isNull())
            return {};

        const QString   hash       = sha256Hex(data);
        const QString   ext        = sanitizeFormatExtension(format);
        const QString   targetPath = u"%1/%2.%3"_s.arg(cacheDir, hash, ext);

        const QFileInfo existing(targetPath);
        if (existing.exists() && existing.isFile() && existing.size() > 0)
            return targetPath;

        QDir{}.mkpath(cacheDir);
        QSaveFile out(targetPath);
        if (!out.open(QIODevice::WriteOnly))
            return {};
        if (out.write(data) != data.size() || !out.commit())
            return {};

        return targetPath;
    }

    void appendUnique(QStringList& list, const QString& value) {
        if (!value.isEmpty() && !list.contains(value))
            list.append(value);
    }

} // namespace

ImageCache* ImageCache::sInstance = nullptr;

ImageCache::ImageCache(QObject* parent) : QObject(parent), mNam(new QNetworkAccessManager(this)), mArtIndex(artCacheDir()) {
    Q_ASSERT_X(sInstance == nullptr, "ImageCache::ImageCache", "ImageCache constructed more than once");
    sInstance = this;

    const auto allIndexPaths = mIndex.allPaths();
    for (const auto& path : allIndexPaths)
        mDone.insert(path);
}

ImageCache::~ImageCache() {
    if (sInstance == this)
        sInstance = nullptr;
}

ImageCache* ImageCache::create(QQmlEngine* engine, QJSEngine* /*unused*/) {
    if (!sInstance) {
        // Intentionally parentless: QML singleton ownership manages this
        // instance after it is returned from the factory.
        new ImageCache();
    }
    sInstance->mEngine = engine;
    return sInstance;
}

ImageCache* ImageCache::instance() {
    return sInstance;
}

QString ImageCache::copyAndPreload(const QString& path, QSize targetSize) {
    QImage const img(path);
    if (img.isNull()) {
        qWarning() << "[ImageCache] copyAndPreload: could not read" << path;
        return {};
    }

    const QString stablePath = u"%1/%2.png"_s.arg(artCacheDir(), sha256Hex(path.toUtf8()).left(16));
    QDir{}.mkpath(artCacheDir());

    QSaveFile out(stablePath);
    if (!out.open(QIODevice::WriteOnly) || !img.save(&out, "PNG") || !out.commit())
        return {};

    preload(stablePath, targetSize);
    return ImageCacheIndex::toFileUrl(stablePath);
}

void ImageCache::preload(const QString& path, QSize targetSize) {
    // Main-thread bookkeeping only; every mutation of mDone/mLoading happens
    // here or in queued completions back on this thread.
    if (mDone.contains(path) || mLoading.contains(path))
        return;
    mLoading.insert(path);

    const QPointer<ImageCache> self(this);
    vast::JobExecutor::instance().post([self, path, targetSize]() {
        QImageReader reader(path);
        reader.setAutoTransform(true);
        if (targetSize.isValid())
            reader.setScaledSize(reader.size().scaled(targetSize, Qt::KeepAspectRatioByExpanding));

        if (reader.read().isNull())
            qWarning() << "[ImageCache] Failed to preload:" << path;

        auto* app = QCoreApplication::instance();
        if (!app)
            return;

        QMetaObject::invokeMethod(
            app,
            [self, path] {
                ImageCache* const target = self.data();
                if (!target)
                    return;
                target->store(path);
                Q_EMIT target->imageReady(path);
            },
            Qt::QueuedConnection);
    });
}

std::expected<QImage, ImageCacheError> ImageCache::readProviderImage(const QString& qsUrl) const {
    if (!mEngine)
        return std::unexpected(ImageCacheError::NoEngine);
    if (!qsUrl.startsWith(u"image://"_s))
        return std::unexpected(ImageCacheError::InvalidUrl);

    // Parse "image://qsimage/7/1"
    //   host  = "qsimage"
    //   id    = "7/1"
    const qsizetype hostStart  = 8;
    const qsizetype slashAfter = qsUrl.indexOf(u'/', hostStart);
    if (slashAfter < 0)
        return std::unexpected(ImageCacheError::InvalidUrl);

    const QString providerName = qsUrl.mid(hostStart, slashAfter - hostStart);
    const QString imageId      = qsUrl.mid(slashAfter + 1);

    auto*         base     = mEngine->imageProvider(providerName);
    auto*         provider = qobject_cast<QQuickImageProvider*>(base);
    if (!provider)
        return std::unexpected(ImageCacheError::NoProvider);
    if (provider->imageType() != QQmlImageProviderBase::Image)
        return std::unexpected(ImageCacheError::ProviderTypeMismatch);

    QSize        size;
    const QImage img = provider->requestImage(imageId, &size, {});
    if (img.isNull())
        return std::unexpected(ImageCacheError::NullImage);

    return img;
}

QString ImageCache::saveProviderImageQml(const QString& url, const QString& key) {
    auto result = saveProviderImage(url, key);
    if (!result) {
        const std::string_view name = vast::meta::enumToName(result.error());
        qWarning() << "[ImageCache] saveProviderImage failed:" << QByteArrayView(name.data(), static_cast<qsizetype>(name.size()));
        return {};
    }
    return *result;
}

std::expected<QString, ImageCacheError> ImageCache::saveProviderImage(const QString& qsUrl, const QString& cacheKey) {
    {
        QString existing = mIndex.lookup(cacheKey);
        if (!existing.isEmpty()) {
            const QFileInfo info(localPathFromUrl(existing));
            if (info.exists() && info.isFile() && info.size() > 0)
                return existing;
            mIndex.remove(cacheKey);
        }
    }

    auto imgResult = readProviderImage(qsUrl);
    if (!imgResult)
        return std::unexpected(imgResult.error());

    if (cacheKey.isEmpty() || cacheKey.contains(u'/') || cacheKey.contains(u'\\') || cacheKey.contains(u".."))
        return std::unexpected(ImageCacheError::SaveFailed);

    const QString dir  = ImageCacheIndex::directory();
    const QString path = u"%1/%2.png"_s.arg(dir, cacheKey);
    QDir{}.mkpath(dir);

    QSaveFile out(path);
    if (!out.open(QIODevice::WriteOnly) || !imgResult->save(&out, "PNG") || !out.commit())
        return std::unexpected(ImageCacheError::SaveFailed);

    QString fileUrl = ImageCacheIndex::toFileUrl(path);
    mIndex.insert(cacheKey, fileUrl);
    return fileUrl;
}

QString ImageCache::lookupValidArt(const QString& indexKey) {
    if (indexKey.isEmpty())
        return {};

    const QString stored = mArtIndex.lookup(indexKey);
    if (stored.isEmpty())
        return {};

    const QFileInfo info(localPathFromUrl(stored));
    if (info.exists() && info.isFile() && info.size() > 0)
        return stored;

    mArtIndex.remove(indexKey);
    return {};
}

QString ImageCache::resolvePersistentSource(const QString& source, const QString& fallbackKey) {
    const QString trimmed = source.trimmed();
    const QString fbKey   = fallbackKey.isEmpty() ? QString{} : fallbackIndexKey(fallbackKey);

    if (trimmed.isEmpty())
        return lookupValidArt(fbKey);

    // Theme icon URLs are deterministic across shell restarts.
    if (trimmed.startsWith(u"image://icon/"_s) && !trimmed.startsWith(u"image://icon//"_s))
        return trimmed;

    // Ephemeral provider image (e.g. image://qsimage/...): snapshot directly into artCacheDir().
    if (trimmed.startsWith(u"image://"_s) && !trimmed.startsWith(u"image://icon//"_s)) {
        const QString uKey = urlIndexKey(trimmed);
        if (const QString cached = lookupValidArt(uKey); !cached.isEmpty()) {
            if (!fbKey.isEmpty())
                mArtIndex.insertBatch({{fbKey, cached}});
            return cached;
        }

        auto imgResult = readProviderImage(trimmed);
        if (!imgResult)
            return lookupValidArt(fbKey);

        QByteArray pngBytes;
        QBuffer    buf(&pngBytes);
        if (!buf.open(QIODevice::WriteOnly) || !imgResult->save(&buf, "PNG"))
            return lookupValidArt(fbKey);

        const QString targetPath = writeValidatedImageBytes(std::move(pngBytes), artCacheDir());
        if (targetPath.isEmpty())
            return lookupValidArt(fbKey);

        const QString                  fileUrl = QUrl::fromLocalFile(targetPath).toString();
        QList<QPair<QString, QString>> entries{{uKey, fileUrl}};
        if (!fbKey.isEmpty())
            entries.emplace_back(fbKey, fileUrl);
        mArtIndex.insertBatch(entries);
        pruneArtCache();
        return fileUrl;
    }

    // Remote HTTP/HTTPS artwork: return cached copy immediately, or fetch in background.
    if (trimmed.startsWith(u"http://"_s) || trimmed.startsWith(u"https://"_s)) {
        const QString uKey = urlIndexKey(trimmed);
        if (const QString cached = lookupValidArt(uKey); !cached.isEmpty()) {
            if (!fbKey.isEmpty())
                mArtIndex.insertBatch({{fbKey, cached}});
            return cached;
        }

        const QString fallbackHit = lookupValidArt(fbKey);
        fetchRemoteArt(trimmed, fallbackKey);
        return fallbackHit;
    }

    // Inline data:image/...;base64,... URI (used by Chromium/Electron MPRIS players).
    if (trimmed.startsWith(u"data:image/"_s)) {
        const QString uKey = urlIndexKey(trimmed);
        if (const QString cached = lookupValidArt(uKey); !cached.isEmpty()) {
            if (!fbKey.isEmpty())
                mArtIndex.insertBatch({{fbKey, cached}});
            return cached;
        }

        const QString fallbackHit = lookupValidArt(fbKey);
        persistDataUriArt(trimmed, fallbackKey);
        return fallbackHit;
    }

    // Local file (file://..., /..., or image://icon//...).
    QString localPath;
    if (trimmed.startsWith(u"image://icon//"_s))
        localPath = u"/"_s + trimmed.mid(14);
    else if (trimmed.startsWith(u"file://"_s))
        localPath = localPathFromUrl(trimmed);
    else if (trimmed.startsWith(u'/'))
        localPath = trimmed;

    if (localPath.isEmpty())
        return lookupValidArt(fbKey);

    const QFileInfo info(localPath);
    if (info.exists() && info.isFile() && info.size() > 0) {
        // Already inside our persistent cache directories: no copy needed.
        if (isInsideDir(localPath, artCacheDir()) || isInsideDir(localPath, ImageCacheIndex::directory())) {
            const QString fileUrl = QUrl::fromLocalFile(localPath).toString();
            if (!fbKey.isEmpty())
                mArtIndex.insertBatch({{fbKey, fileUrl}});
            return fileUrl;
        }

        const QString sigKey = fileSignatureKey(localPath, info.lastModified().toMSecsSinceEpoch(), info.size());
        if (const QString cached = lookupValidArt(sigKey); !cached.isEmpty()) {
            QList<QPair<QString, QString>> entries{{urlIndexKey(trimmed), cached}};
            if (!fbKey.isEmpty())
                entries.emplace_back(fbKey, cached);
            mArtIndex.insertBatch(entries);
            return cached;
        }

        snapshotLocalArt(trimmed, localPath, sigKey, fallbackKey);
        return QUrl::fromLocalFile(localPath).toString();
    }

    // Source local file disappeared (e.g. player cleaned up /tmp art before/during restart).
    if (const QString cachedByUrl = lookupValidArt(urlIndexKey(trimmed)); !cachedByUrl.isEmpty())
        return cachedByUrl;

    return lookupValidArt(fbKey);
}

void ImageCache::fetchRemoteArt(const QString& url, const QString& fallbackKey) {
    auto it = mInFlightRemote.find(url);
    if (it != mInFlightRemote.end()) {
        appendUnique(it.value(), fallbackKey);
        return;
    }

    QStringList initialFallbacks;
    appendUnique(initialFallbacks, fallbackKey);
    mInFlightRemote.insert(url, initialFallbacks);

    QNetworkRequest request{QUrl(url)};
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    request.setTransferTimeout(K_FETCH_TIMEOUT_MS);
    request.setHeader(QNetworkRequest::UserAgentHeader, u"Vast Shell/1.0"_s);

    auto* reply = mNam->get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, url] {
        reply->deleteLater();
        const QStringList fallbacks = mInFlightRemote.take(url);

        if (reply->error() != QNetworkReply::NoError) {
            qWarning() << "[ImageCache] Failed to fetch remote image:" << url << reply->errorString();
            return;
        }

        QByteArray data = reply->readAll();
        if (data.isEmpty() || data.size() > K_MAX_IMAGE_BYTES)
            return;

        const QPointer<ImageCache> self(this);
        const QString              cacheDir = artCacheDir();
        vast::JobExecutor::instance().post([self, url, fallbacks, cacheDir, data = std::move(data)]() mutable {
            const QString targetPath = writeValidatedImageBytes(std::move(data), cacheDir);
            if (targetPath.isEmpty())
                return;

            auto* app = QCoreApplication::instance();
            if (!app)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, url, fallbacks, targetPath] {
                    ImageCache* const target = self.data();
                    if (!target)
                        return;
                    target->recordPersistedArt(url, {}, fallbacks, targetPath);
                },
                Qt::QueuedConnection);
        });
    });
}

void ImageCache::snapshotLocalArt(const QString& source, const QString& localPath, const QString& sigKey, const QString& fallbackKey) {
    auto it = mInFlightLocal.find(sigKey);
    if (it != mInFlightLocal.end()) {
        appendUnique(it.value(), fallbackKey);
        return;
    }

    QStringList initialFallbacks;
    appendUnique(initialFallbacks, fallbackKey);
    mInFlightLocal.insert(sigKey, initialFallbacks);

    const QPointer<ImageCache> self(this);
    const QString              cacheDir = artCacheDir();
    vast::JobExecutor::instance().post([self, source, localPath, sigKey, cacheDir]() {
        QFile file(localPath);
        if (!file.open(QIODevice::ReadOnly) || file.size() <= 0 || file.size() > K_MAX_IMAGE_BYTES) {
            auto* app = QCoreApplication::instance();
            if (!app)
                return;
            QMetaObject::invokeMethod(
                app,
                [self, sigKey] {
                    ImageCache* const target = self.data();
                    if (target)
                        target->mInFlightLocal.remove(sigKey);
                },
                Qt::QueuedConnection);
            return;
        }

        const QString targetPath = writeValidatedImageBytes(file.readAll(), cacheDir);
        auto*         app        = QCoreApplication::instance();
        if (!app)
            return;

        QMetaObject::invokeMethod(
            app,
            [self, source, sigKey, targetPath] {
                ImageCache* const target = self.data();
                if (!target)
                    return;
                const QStringList fallbacks = target->mInFlightLocal.take(sigKey);
                if (targetPath.isEmpty())
                    return;
                target->recordPersistedArt(source, sigKey, fallbacks, targetPath);
            },
            Qt::QueuedConnection);
    });
}

void ImageCache::persistDataUriArt(const QString& dataUri, const QString& fallbackKey) {
    const qsizetype markerPos = dataUri.indexOf(u";base64,"_s);
    if (markerPos < 0)
        return;

    const QString dedupKey = urlIndexKey(dataUri);
    auto          it       = mInFlightLocal.find(dedupKey);
    if (it != mInFlightLocal.end()) {
        appendUnique(it.value(), fallbackKey);
        return;
    }

    QStringList initialFallbacks;
    appendUnique(initialFallbacks, fallbackKey);
    mInFlightLocal.insert(dedupKey, initialFallbacks);

    const QByteArray           encoded = dataUri.mid(markerPos + 8).toLatin1();
    const QPointer<ImageCache> self(this);
    const QString              cacheDir = artCacheDir();
    vast::JobExecutor::instance().post([self, dataUri, dedupKey, cacheDir, encoded]() {
        const QString targetPath = writeValidatedImageBytes(QByteArray::fromBase64(encoded), cacheDir);
        auto*         app        = QCoreApplication::instance();
        if (!app)
            return;

        QMetaObject::invokeMethod(
            app,
            [self, dataUri, dedupKey, targetPath] {
                ImageCache* const target = self.data();
                if (!target)
                    return;
                const QStringList fallbacks = target->mInFlightLocal.take(dedupKey);
                if (targetPath.isEmpty())
                    return;
                target->recordPersistedArt(dataUri, {}, fallbacks, targetPath);
            },
            Qt::QueuedConnection);
    });
}

void ImageCache::recordPersistedArt(const QString& source, const QString& sigKey, const QStringList& fallbacks, const QString& targetPath) {
    const QString                  fileUrl = QUrl::fromLocalFile(targetPath).toString();
    QList<QPair<QString, QString>> entries;
    entries.emplace_back(urlIndexKey(source), fileUrl);
    if (!sigKey.isEmpty())
        entries.emplace_back(sigKey, fileUrl);
    for (const QString& fb : fallbacks) {
        if (!fb.isEmpty())
            entries.emplace_back(fallbackIndexKey(fb), fileUrl);
    }

    mArtIndex.insertBatch(entries);
    pruneArtCache();

    if (fallbacks.isEmpty()) {
        Q_EMIT persistentSourceReady(source, {}, fileUrl);
        return;
    }
    for (const QString& fb : fallbacks)
        Q_EMIT persistentSourceReady(source, fb, fileUrl);
}

void ImageCache::pruneArtCache() {
    QDir          dir(artCacheDir());
    QFileInfoList files = dir.entryInfoList(QDir::Files | QDir::NoDotAndDotDot);
    if (files.size() <= K_MAX_ART_FILES)
        return;

    std::ranges::sort(files, [](const QFileInfo& a, const QFileInfo& b) { return a.lastModified() < b.lastModified(); });

    const qsizetype excess = files.size() - K_MAX_ART_FILES;
    for (qsizetype i = 0; i < excess; ++i) {
        const QString filePath = files.at(i).absoluteFilePath();
        const QString fileUrl  = QUrl::fromLocalFile(filePath).toString();
        mArtIndex.removeByValue(fileUrl);
        mArtIndex.removeByValue(ImageCacheIndex::toFileUrl(filePath));
        QFile::remove(filePath);
    }
}

void ImageCache::evict(const QString& path) {
    mDone.remove(path);
    mLoading.remove(path);
}

void ImageCache::store(const QString& path) {
    mLoading.remove(path);
    mDone.insert(path);

    constexpr qsizetype kMaxCacheEntries = 200;
    if (mDone.size() > kMaxCacheEntries) {
        qsizetype toRemove = mDone.size() - kMaxCacheEntries;
        mDone.removeIf([&toRemove](const QString&) {
            if (toRemove <= 0)
                return false;
            --toRemove;
            return true;
        });
    }
}

QString ImageCache::cachedPath(const QString& cacheKey) const {
    return mIndex.lookup(cacheKey);
}

void ImageCache::evictKey(const QString& cacheKey) {
    const QString url = mIndex.remove(cacheKey);
    if (url.isEmpty())
        return;

    const QString path = localPathFromUrl(url);
    if (!QFile::remove(path))
        qWarning() << "[ImageCache] evictKey: failed to remove" << path << "for key" << cacheKey;
}

QString ImageCache::artCacheDir() {
    QString base = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation);
    if (base.isEmpty())
        base = QDir::tempPath();
    return QDir::cleanPath(base + u"/vast-shell/art-cache"_s);
}
