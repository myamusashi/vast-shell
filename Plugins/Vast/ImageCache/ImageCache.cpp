#include "ImageCache.hpp"
#include "../Jobs/JobExecutor.hpp"

#include <qhashfunctions.h>
#include <qimagereader.h>
#include <qobject.h>
#include <qnamespace.h>
#include <qlogging.h>
#include <qjsengine.h>
#include <qqmlengine.h>
#include <qjsondocument.h>
#include <qdir.h>
#include <qfile.h>
#include <qassert.h>
#include <qcoreapplication.h>
#include <qpointer.h>
#include <qquickimageprovider.h>
#include <expected>
#include <qtmetamacros.h>
#include <qtypes.h>

using namespace Qt::StringLiterals;

ImageCache* ImageCache::sInstance = nullptr;

ImageCache::ImageCache(QObject* parent) : QObject(parent) {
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

    const QString stablePath = u"%1/%2.png"_s.arg(artCacheDir(), QString::number(qHash(path), 16));
    QDir{}.mkpath(artCacheDir());

    if (!img.save(stablePath))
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
                if (self.isNull())
                    return;
                self->store(path);
                Q_EMIT self->imageReady(path);
            },
            Qt::QueuedConnection);
    });
}

std::expected<QString, ImageCacheError> ImageCache::saveProviderImage(const QString& qsUrl, const QString& cacheKey) {
    {
        QString existing = mIndex.lookup(cacheKey);
        if (!existing.isEmpty())
            return existing;
    }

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

    if (cacheKey.isEmpty() || cacheKey.contains(u'/') || cacheKey.contains(u'\\') || cacheKey.contains(u".."))
        return std::unexpected(ImageCacheError::SaveFailed);

    const QString dir  = ImageCacheIndex::directory();
    const QString path = u"%1/%2.png"_s.arg(dir, cacheKey);
    QDir{}.mkpath(dir);

    if (!img.save(path))
        return std::unexpected(ImageCacheError::SaveFailed);

    QString fileUrl = ImageCacheIndex::toFileUrl(path);
    mIndex.insert(cacheKey, fileUrl);
    return fileUrl;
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

    const QString path = ImageCacheIndex::fromFileUrl(url);
    if (!QFile::remove(path))
        qWarning() << "[ImageCache] evictKey: failed to remove" << path << "for key" << cacheKey;
}

QString ImageCache::artCacheDir() {
    return u"/tmp/vast-shell/art-cache"_s;
}
