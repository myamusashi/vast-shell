#pragma once

#include <qabstractitemmodel.h>
#include <qhash.h>
#include <qlist.h>
#include <qnamespace.h>
#include <qobject.h>
#include <qpointer.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qtclasshelpermacros.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <qvariant.h>

#include <cstdint>

namespace vast {

    // Reactive Android-style grouped notification list model.
    //
    // QObject ownership across the QML/C++ boundary:
    // NotificationItem instances are QML-parented to NotificationsService.
    // NotificationStackModel holds strictly non-owning QPointer<QObject> references
    // and connects QObject::destroyed to automatically prune dead entries.
    class NotificationStackModel : public QAbstractListModel {
        Q_OBJECT
        QML_ELEMENT
        Q_DISABLE_COPY(NotificationStackModel)

        Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
        Q_PROPERTY(int totalNotificationCount READ totalNotificationCount NOTIFY totalNotificationCountChanged)

      public:
        enum class Roles : uint16_t {
            GroupKeyRole = Qt::UserRole,
            AppNameRole,
            AppIconRole,
            GroupTitleRole,
            IsConversationRole,
            CountRole,
            UrgencyRole,
            LatestTimestampRole,
            LatestNotificationRole,
            ItemsRole,
            ExpandedRole,
            RevisionRole,
        };

        explicit NotificationStackModel(QObject* parent = nullptr);
        ~NotificationStackModel() override;
        NotificationStackModel(NotificationStackModel&&)                         = delete;
        NotificationStackModel&              operator=(NotificationStackModel&&) = delete;

        [[nodiscard]] int                    rowCount(const QModelIndex& parent = {}) const override;
        [[nodiscard]] QVariant               data(const QModelIndex& index, int role = Qt::DisplayRole) const override;
        [[nodiscard]] QHash<int, QByteArray> roleNames() const override;

        [[nodiscard]] int                    totalNotificationCount() const noexcept {
            return mTotalCount;
        }

        Q_INVOKABLE void upsertNotification(QObject* item, const QString& uid, const QString& groupKey, const QString& appName, const QString& appIcon, const QString& groupTitle,
                                            bool isConversation, int urgency, qint64 timestamp);
        Q_INVOKABLE void removeNotification(const QString& uid);
        Q_INVOKABLE void setExpanded(const QString& groupKey, bool expanded);
        Q_INVOKABLE void toggleExpanded(const QString& groupKey);
        Q_INVOKABLE void collapseAll();
        [[nodiscard]] Q_INVOKABLE QVariantList itemsForGroup(const QString& groupKey) const;
        Q_INVOKABLE void                       clear();

      Q_SIGNALS:
        void countChanged();
        void totalNotificationCountChanged();

      private:
        struct SEntry {
            QString                 uid;
            QPointer<QObject>       item;
            QString                 appName;
            QString                 appIcon;
            QString                 groupTitle;
            bool                    isConversation = false;
            int                     urgency        = 0;
            qint64                  timestamp      = 0;
            quint64                 seq            = 0;
            QMetaObject::Connection destroyedConn;
        };

        struct SGroup {
            QString       groupKey;
            QString       appName;
            QString       appIcon;
            QString       groupTitle;
            bool          isConversation  = false;
            bool          expanded        = false;
            int           revision        = 0;
            int           maxUrgency      = 0;
            qint64        latestTimestamp = 0;
            quint64       latestSeq       = 0;
            QList<SEntry> entries;
        };

        [[nodiscard]] int findGroupIndex(const QString& groupKey) const;
        [[nodiscard]] int findGroupByUid(const QString& uid, int& entryIdx) const;
        [[nodiscard]] int targetRowForGroup(qint64 timestamp, quint64 seq, int excludeRow) const;
        static void       recomputeGroupMetadata(SGroup& group);
        void              moveGroupIfNeeded(int currentRow);
        void              removeEntryAt(int groupIdx, int entryIdx);
        void              disconnectAll();

        QList<SGroup>     mGroups;
        quint64           mNextSeq    = 1;
        int               mTotalCount = 0;
    };

} // namespace vast
