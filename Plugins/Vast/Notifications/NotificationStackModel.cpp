#include "NotificationStackModel.hpp"

#include <algorithm>
#include <utility>

namespace vast {

    namespace {

        [[nodiscard]] bool isNewerThan(qint64 lhsTs, quint64 lhsSeq, qint64 rhsTs, quint64 rhsSeq) noexcept {
            if (lhsTs != rhsTs)
                return lhsTs > rhsTs;
            return lhsSeq > rhsSeq;
        }

    } // namespace

    NotificationStackModel::NotificationStackModel(QObject* parent) : QAbstractListModel(parent) {}

    NotificationStackModel::~NotificationStackModel() {
        disconnectAll();
    }

    int NotificationStackModel::rowCount(const QModelIndex& parent) const {
        if (parent.isValid())
            return 0;
        return static_cast<int>(mGroups.size());
    }

    QVariant NotificationStackModel::data(const QModelIndex& index, int role) const {
        if (!index.isValid() || index.row() < 0 || index.row() >= mGroups.size())
            return {};

        const SGroup& group = mGroups.at(index.row());

        switch (static_cast<Roles>(role)) {
            case Roles::GroupKeyRole: return group.groupKey;
            case Roles::AppNameRole: return group.appName;
            case Roles::AppIconRole: return group.appIcon;
            case Roles::GroupTitleRole: return group.groupTitle;
            case Roles::IsConversationRole: return group.isConversation;
            case Roles::CountRole: return static_cast<int>(group.entries.size());
            case Roles::UrgencyRole: return group.maxUrgency;
            case Roles::LatestTimestampRole: return group.latestTimestamp;
            case Roles::LatestNotificationRole: return group.entries.isEmpty() ? QVariant{} : QVariant::fromValue<QObject*>(group.entries.first().item.data());
            case Roles::ItemsRole: {
                QVariantList list;
                list.reserve(group.entries.size());
                for (const SEntry& entry : group.entries) {
                    if (entry.item)
                        list.append(QVariant::fromValue<QObject*>(entry.item.data()));
                }
                return list;
            }
            case Roles::ExpandedRole: return group.expanded;
            case Roles::RevisionRole: return group.revision;
        }
        return {};
    }

    QHash<int, QByteArray> NotificationStackModel::roleNames() const {
        return {
            {static_cast<int>(Roles::GroupKeyRole), "groupKey"},
            {static_cast<int>(Roles::AppNameRole), "appName"},
            {static_cast<int>(Roles::AppIconRole), "appIcon"},
            {static_cast<int>(Roles::GroupTitleRole), "groupTitle"},
            {static_cast<int>(Roles::IsConversationRole), "isConversation"},
            {static_cast<int>(Roles::CountRole), "stackCount"},
            {static_cast<int>(Roles::UrgencyRole), "urgency"},
            {static_cast<int>(Roles::LatestTimestampRole), "latestTimestamp"},
            {static_cast<int>(Roles::LatestNotificationRole), "latestNotification"},
            {static_cast<int>(Roles::ItemsRole), "items"},
            {static_cast<int>(Roles::ExpandedRole), "expanded"},
            {static_cast<int>(Roles::RevisionRole), "revision"},
        };
    }

    void NotificationStackModel::upsertNotification(QObject* item, const QString& uid, const QString& groupKey, const QString& appName, const QString& appIcon,
                                                    const QString& groupTitle, bool isConversation, int urgency, qint64 timestamp) {
        if (!item || uid.isEmpty())
            return;

        const QString effectiveKey = groupKey.isEmpty() ? QStringLiteral("unknown") : groupKey;

        // If this uid already exists in a different group, migrate it cleanly.
        int existingEntryIdx = -1;
        int existingGroupIdx = findGroupByUid(uid, existingEntryIdx);
        if (existingGroupIdx >= 0 && mGroups.at(existingGroupIdx).groupKey != effectiveKey) {
            removeEntryAt(existingGroupIdx, existingEntryIdx);
            existingGroupIdx = -1;
            existingEntryIdx = -1;
        }

        if (existingGroupIdx >= 0) {
            SGroup& group = mGroups[existingGroupIdx];
            SEntry& entry = group.entries[existingEntryIdx];
            if (entry.item != item) {
                QObject::disconnect(entry.destroyedConn);
                entry.item          = item;
                entry.destroyedConn = QObject::connect(item, &QObject::destroyed, this, [this, uid]() { removeNotification(uid); });
            }
            entry.appName        = appName;
            entry.appIcon        = appIcon;
            entry.groupTitle     = groupTitle;
            entry.isConversation = isConversation;
            entry.urgency        = urgency;
            entry.timestamp      = timestamp;
            entry.seq            = mNextSeq++;

            std::ranges::sort(group.entries, [](const SEntry& a, const SEntry& b) { return isNewerThan(a.timestamp, a.seq, b.timestamp, b.seq); });
            recomputeGroupMetadata(group);
            group.revision++;

            const QModelIndex idx = index(existingGroupIdx, 0);
            Q_EMIT dataChanged(idx, idx);
            moveGroupIfNeeded(existingGroupIdx);
            return;
        }

        SEntry newEntry;
        newEntry.uid            = uid;
        newEntry.item           = item;
        newEntry.appName        = appName;
        newEntry.appIcon        = appIcon;
        newEntry.groupTitle     = groupTitle;
        newEntry.isConversation = isConversation;
        newEntry.urgency        = urgency;
        newEntry.timestamp      = timestamp;
        newEntry.seq            = mNextSeq++;
        newEntry.destroyedConn  = QObject::connect(item, &QObject::destroyed, this, [this, uid]() { removeNotification(uid); });

        const int groupIdx = findGroupIndex(effectiveKey);
        if (groupIdx >= 0) {
            SGroup& group = mGroups[groupIdx];
            group.entries.append(std::move(newEntry));
            std::ranges::sort(group.entries, [](const SEntry& a, const SEntry& b) { return isNewerThan(a.timestamp, a.seq, b.timestamp, b.seq); });
            recomputeGroupMetadata(group);
            group.revision++;

            mTotalCount++;
            const QModelIndex idx = index(groupIdx, 0);
            Q_EMIT dataChanged(idx, idx);
            moveGroupIfNeeded(groupIdx);
            Q_EMIT totalNotificationCountChanged();
            return;
        }

        SGroup newGroup;
        newGroup.groupKey = effectiveKey;
        newGroup.revision = 1;
        newGroup.entries.append(std::move(newEntry));
        recomputeGroupMetadata(newGroup);

        const int insertRow = targetRowForGroup(newGroup.latestTimestamp, newGroup.latestSeq, -1);
        beginInsertRows({}, insertRow, insertRow);
        mGroups.insert(insertRow, std::move(newGroup));
        endInsertRows();

        mTotalCount++;
        Q_EMIT countChanged();
        Q_EMIT totalNotificationCountChanged();
    }

    void NotificationStackModel::removeNotification(const QString& uid) {
        if (uid.isEmpty())
            return;

        int       entryIdx = -1;
        const int groupIdx = findGroupByUid(uid, entryIdx);
        if (groupIdx < 0)
            return;

        removeEntryAt(groupIdx, entryIdx);
    }

    void NotificationStackModel::setExpanded(const QString& groupKey, bool expanded) {
        const int groupIdx = findGroupIndex(groupKey);
        if (groupIdx < 0)
            return;

        SGroup& group = mGroups[groupIdx];
        if (group.expanded == expanded)
            return;

        group.expanded        = expanded;
        const QModelIndex idx = index(groupIdx, 0);
        Q_EMIT dataChanged(idx, idx, {static_cast<int>(Roles::ExpandedRole)});
    }

    void NotificationStackModel::toggleExpanded(const QString& groupKey) {
        const int groupIdx = findGroupIndex(groupKey);
        if (groupIdx < 0)
            return;

        setExpanded(groupKey, !mGroups.at(groupIdx).expanded);
    }

    void NotificationStackModel::collapseAll() {
        for (int i = 0; i < mGroups.size(); ++i) {
            if (!mGroups.at(i).expanded)
                continue;
            mGroups[i].expanded   = false;
            const QModelIndex idx = index(i, 0);
            Q_EMIT dataChanged(idx, idx, {static_cast<int>(Roles::ExpandedRole)});
        }
    }

    QVariantList NotificationStackModel::itemsForGroup(const QString& groupKey) const {
        const int groupIdx = findGroupIndex(groupKey);
        if (groupIdx < 0)
            return {};

        QVariantList  list;
        const SGroup& group = mGroups.at(groupIdx);
        list.reserve(group.entries.size());
        for (const SEntry& entry : group.entries) {
            if (entry.item)
                list.append(QVariant::fromValue<QObject*>(entry.item.data()));
        }
        return list;
    }

    void NotificationStackModel::clear() {
        if (mGroups.isEmpty() && mTotalCount == 0)
            return;

        beginResetModel();
        disconnectAll();
        mGroups.clear();
        mTotalCount = 0;
        endResetModel();

        Q_EMIT countChanged();
        Q_EMIT totalNotificationCountChanged();
    }

    int NotificationStackModel::findGroupIndex(const QString& groupKey) const {
        for (int i = 0; i < mGroups.size(); ++i) {
            if (mGroups.at(i).groupKey == groupKey)
                return i;
        }
        return -1;
    }

    int NotificationStackModel::findGroupByUid(const QString& uid, int& entryIdx) const {
        for (int g = 0; g < mGroups.size(); ++g) {
            const auto& entries = mGroups.at(g).entries;
            for (int e = 0; e < entries.size(); ++e) {
                if (entries.at(e).uid == uid) {
                    entryIdx = e;
                    return g;
                }
            }
        }
        entryIdx = -1;
        return -1;
    }

    int NotificationStackModel::targetRowForGroup(qint64 timestamp, quint64 seq, int excludeRow) const {
        int target = 0;
        for (int i = 0; i < mGroups.size(); ++i) {
            if (i == excludeRow)
                continue;
            const SGroup& other = mGroups.at(i);
            if (isNewerThan(timestamp, seq, other.latestTimestamp, other.latestSeq))
                break;
            target++;
        }
        return target;
    }

    void NotificationStackModel::recomputeGroupMetadata(SGroup& group) {
        if (group.entries.isEmpty())
            return;

        const SEntry& latest  = group.entries.first();
        group.appName         = latest.appName;
        group.groupTitle      = latest.groupTitle;
        group.isConversation  = latest.isConversation;
        group.latestTimestamp = latest.timestamp;
        group.latestSeq       = latest.seq;

        QString bestIcon   = latest.appIcon;
        int     maxUrgency = latest.urgency;
        for (const SEntry& entry : group.entries) {
            if (entry.urgency > maxUrgency)
                maxUrgency = entry.urgency;
            if (bestIcon.isEmpty() && !entry.appIcon.isEmpty())
                bestIcon = entry.appIcon;
        }
        group.appIcon    = bestIcon;
        group.maxUrgency = maxUrgency;

        if (group.entries.size() <= 1)
            group.expanded = false;
    }

    void NotificationStackModel::moveGroupIfNeeded(int currentRow) {
        if (currentRow < 0 || currentRow >= mGroups.size())
            return;

        const SGroup& group     = mGroups.at(currentRow);
        const int     targetRow = targetRowForGroup(group.latestTimestamp, group.latestSeq, currentRow);
        if (targetRow == currentRow)
            return;

        const int qtDestRow = targetRow > currentRow ? targetRow + 1 : targetRow;
        beginMoveRows({}, currentRow, currentRow, {}, qtDestRow);
        SGroup moved = mGroups.takeAt(currentRow);
        mGroups.insert(targetRow, std::move(moved));
        endMoveRows();
    }

    void NotificationStackModel::removeEntryAt(int groupIdx, int entryIdx) {
        if (groupIdx < 0 || groupIdx >= mGroups.size())
            return;

        SGroup& group = mGroups[groupIdx];
        if (entryIdx < 0 || entryIdx >= group.entries.size())
            return;

        QObject::disconnect(group.entries[entryIdx].destroyedConn);
        group.entries.removeAt(entryIdx);
        mTotalCount = std::max(0, mTotalCount - 1);

        if (group.entries.isEmpty()) {
            beginRemoveRows({}, groupIdx, groupIdx);
            mGroups.removeAt(groupIdx);
            endRemoveRows();
            Q_EMIT countChanged();
            Q_EMIT totalNotificationCountChanged();
            return;
        }

        recomputeGroupMetadata(group);
        const QModelIndex idx = index(groupIdx, 0);
        Q_EMIT dataChanged(idx, idx);
        moveGroupIfNeeded(groupIdx);
        Q_EMIT totalNotificationCountChanged();
    }

    void NotificationStackModel::disconnectAll() {
        for (SGroup& group : mGroups) {
            for (SEntry& entry : group.entries)
                QObject::disconnect(entry.destroyedConn);
        }
    }

} // namespace vast
