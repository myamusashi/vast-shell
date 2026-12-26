#pragma once

#include "ImageCacheIndex.hpp"

#include <qhash.h>
#include <qimage.h>
#include <qlogging.h>
#include <qobject.h>
#include <qpointer.h>
#include <qqmlintegration.h>
#include <qset.h>
#include <qsize.h>
#include <qstringlist.h>
#include <QtQml/qqml.h>
#include <expected>
#include <cstdint>
#include <qtmetamacros.h>

enum class ImageCacheError : uint8_t {
    NoEngine,
    InvalidUrl,
    NoProvider,
    ProviderTypeMismatch,
    NullImage,
    SaveFailed,
};

class QNetworkAccessManager;
class QQmlEngine;

class ImageCache : public QObject {
    Q_OBJECT
    QML_SINGLETON
    QML_NAMED_ELEMENT(ImageCache)

  public:
    static ImageCache* create(QQmlEngine* /*engine*/, QJSEngine* /*unused*/);
    static ImageCache* instance();
    ~ImageCache() override;
    ImageCache(const ImageCache&)                                                      = delete;
    ImageCache(ImageCache&&)                                                           = delete;
    ImageCache&                                           operator=(const ImageCache&) = delete;
    ImageCache&                                           operator=(ImageCache&&)      = delete;

    Q_INVOKABLE QString                                   copyAndPreload(const QString& path, QSize targetSize = {});
    Q_INVOKABLE void                                      preload(const QString& path, QSize targetSize = {});
    Q_INVOKABLE void                                      evict(const QString& path);

    Q_INVOKABLE QString                                   saveProviderImageQml(const QString& url, const QString& key);
    [[nodiscard]] std::expected<QString, ImageCacheError> saveProviderImage(const QString& qsUrl, const QString& cacheKey);
    [[nodiscard]] Q_INVOKABLE QString                     cachedPath(const QString& cacheKey) const;

    // Resolves an image source (http/https, file://, local path, data:, or
    // image://) into a persistent local file:// URL backed by artCacheDir().
    // Returns a cached URL immediately on hit, or schedules background fetch /
    // snapshotting and emits persistentSourceReady() when ready.
    Q_INVOKABLE QString          resolvePersistentSource(const QString& source, const QString& fallbackKey = {});

    Q_INVOKABLE void             evictKey(const QString& cacheKey);

    [[nodiscard]] static QString artCacheDir();

  Q_SIGNALS:
    void imageReady(const QString& path);
    void persistentSourceReady(const QString& source, const QString& fallbackKey, const QString& fileUrl);

  private:
    explicit ImageCache(QObject* parent = nullptr);
    static ImageCache*                                   sInstance;

    [[nodiscard]] std::expected<QImage, ImageCacheError> readProviderImage(const QString& qsUrl) const;
    [[nodiscard]] QString                                lookupValidArt(const QString& indexKey);
    void                                                 fetchRemoteArt(const QString& url, const QString& fallbackKey);
    void                                                 snapshotLocalArt(const QString& source, const QString& localPath, const QString& sigKey, const QString& fallbackKey);
    void                                                 persistDataUriArt(const QString& dataUri, const QString& fallbackKey);
    void                                                 recordPersistedArt(const QString& source, const QString& sigKey, const QStringList& fallbacks, const QString& targetPath);
    void                                                 pruneArtCache();

    QPointer<QQmlEngine>                                 mEngine;
    QNetworkAccessManager*                               mNam = nullptr;

    // Main-thread-only state: mutated in QML-invoked entry points and in
    // completions queued back onto the creating thread; decode jobs on the
    // shared executor touch captured locals only.
    QSet<QString>               mLoading;
    QSet<QString>               mDone;
    QHash<QString, QStringList> mInFlightRemote;
    QHash<QString, QStringList> mInFlightLocal;
    ImageCacheIndex             mIndex;
    ImageCacheIndex             mArtIndex;

    void                        store(const QString& path);
};
