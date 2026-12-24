#pragma once

#include <qhash.h>
#include <qlist.h>
#include <qpair.h>
#include <qstring.h>

#include <shared_mutex>

class ImageCacheIndex {
  public:
    // An empty directory falls back to directory().
    explicit ImageCacheIndex(const QString& directory = QString());

    [[nodiscard]] QString                        lookup(const QString& cacheKey) const;
    void                                         insert(const QString& cacheKey, const QString& fileUrl);
    void                                         insertBatch(const QList<QPair<QString, QString>>& entries);
    QString                                      remove(const QString& cacheKey);
    void                                         removeByValue(const QString& fileUrl);
    [[nodiscard]] QList<QString>                 allPaths() const;
    [[nodiscard]] QList<QPair<QString, QString>> allEntries() const;

    [[nodiscard]] static QString                 toFileUrl(const QString& path);
    [[nodiscard]] static QString                 fromFileUrl(const QString& url);
    [[nodiscard]] static QString                 directory();

  private:
    void                      load();
    void                      save() const;
    [[nodiscard]] QString     path() const;

    mutable std::shared_mutex mRwMutex;
    QHash<QString, QString>   mKeyToPath;
    QString                   mDirectory;
};
