#include "ImageCacheIndex.hpp"

#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsondocument.h>
#include <qjsonobject.h>
#include <qiodevice.h>
#include <qlist.h>
#include <qpair.h>
#include <qsavefile.h>
#include <qstandardpaths.h>
#include <qstring.h>
#include <qstringview.h>
#include <qurl.h>

#include <mutex>
#include <shared_mutex>

namespace {
    const QLatin1StringView K_FILE_URL_PREFIX("file://");

    [[nodiscard]] QString   localPathForStoredUrl(const QString& stored) {
        if (stored.startsWith(K_FILE_URL_PREFIX)) {
            const QUrl url(stored);
            if (url.isLocalFile()) {
                const QString decoded = url.toLocalFile();
                if (!decoded.isEmpty())
                    return decoded;
            }
            return stored.mid(K_FILE_URL_PREFIX.size());
        }
        return stored;
    }
}

ImageCacheIndex::ImageCacheIndex(const QString& directory) {
    // Qualified: the parameter shadows the static directory() otherwise.
    mDirectory = directory.isEmpty() ? ImageCacheIndex::directory() : directory;
    load();
}

QString ImageCacheIndex::directory() {
    QString base = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation);
    if (base.isEmpty())
        base = QDir::tempPath();
    return QDir::cleanPath(base + QStringLiteral("/vast-shell/notif-images"));
}

QString ImageCacheIndex::path() const {
    return QStringLiteral("%1/.index.json").arg(mDirectory);
}

QString ImageCacheIndex::toFileUrl(const QString& path) {
    return K_FILE_URL_PREFIX + path;
}

QString ImageCacheIndex::fromFileUrl(const QString& url) {
    return url.startsWith(K_FILE_URL_PREFIX) ? url.mid(K_FILE_URL_PREFIX.size()) : url;
}

QString ImageCacheIndex::lookup(const QString& cacheKey) const {
    std::shared_lock const lock(mRwMutex);
    return mKeyToPath.value(cacheKey);
}

void ImageCacheIndex::insert(const QString& cacheKey, const QString& fileUrl) {
    {
        std::unique_lock const lock(mRwMutex);
        mKeyToPath.insert(cacheKey, fileUrl);
    }
    save();
}

void ImageCacheIndex::insertBatch(const QList<QPair<QString, QString>>& entries) {
    if (entries.isEmpty())
        return;

    bool changed = false;
    {
        std::unique_lock const lock(mRwMutex);
        for (const auto& [key, value] : entries) {
            if (key.isEmpty())
                continue;
            if (mKeyToPath.value(key) != value) {
                mKeyToPath.insert(key, value);
                changed = true;
            }
        }
    }
    if (changed)
        save();
}

QString ImageCacheIndex::remove(const QString& cacheKey) {
    QString removed;
    {
        std::unique_lock const lock(mRwMutex);
        removed = mKeyToPath.take(cacheKey);
    }
    if (!removed.isEmpty())
        save();
    return removed;
}

void ImageCacheIndex::removeByValue(const QString& fileUrl) {
    bool changed = false;
    {
        std::unique_lock const lock(mRwMutex);
        for (auto it = mKeyToPath.begin(); it != mKeyToPath.end();) {
            if (it.value() == fileUrl) {
                it      = mKeyToPath.erase(it);
                changed = true;
            } else {
                ++it;
            }
        }
    }
    if (changed)
        save();
}

QList<QString> ImageCacheIndex::allPaths() const {
    std::shared_lock const lock(mRwMutex);
    return mKeyToPath.values();
}

QList<QPair<QString, QString>> ImageCacheIndex::allEntries() const {
    std::shared_lock const         lock(mRwMutex);
    QList<QPair<QString, QString>> result;
    result.reserve(mKeyToPath.size());
    for (auto it = mKeyToPath.constBegin(); it != mKeyToPath.constEnd(); ++it)
        result.emplace_back(it.key(), it.value());
    return result;
}

void ImageCacheIndex::load() {
    QFile file(path());
    if (!file.open(QIODevice::ReadOnly))
        return;

    const auto document = QJsonDocument::fromJson(file.readAll());
    if (!document.isObject())
        return;

    std::unique_lock const lock(mRwMutex);
    const auto             object = document.object();
    for (auto it = object.begin(); it != object.end(); ++it) {
        const QString   stored = it.value().toString();
        const QFileInfo info(localPathForStoredUrl(stored));
        // Values are stored as file:// URLs but QFileInfo needs a bare path.
        // Drop entries whose backing file is missing or truncated to 0 bytes.
        if (info.exists() && info.isFile() && info.size() > 0)
            mKeyToPath.insert(it.key(), stored);
    }
}

void ImageCacheIndex::save() const {
    QJsonObject object;
    {
        std::shared_lock const lock(mRwMutex);
        for (auto it = mKeyToPath.constBegin(); it != mKeyToPath.constEnd(); ++it)
            object.insert(it.key(), it.value());
    }

    QDir{}.mkpath(mDirectory);
    QSaveFile file(path());
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(object).toJson(QJsonDocument::Compact));
        file.commit();
    }
}
