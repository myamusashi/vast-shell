#pragma once

#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qtmetamacros.h>
#include <qvariant.h>

namespace vast {

    struct SNotificationGroupInfo {
        Q_GADGET
        QML_VALUE_TYPE(notificationGroupInfo)

        Q_PROPERTY(QString groupKey MEMBER groupKey CONSTANT)
        Q_PROPERTY(QString appKey MEMBER appKey CONSTANT)
        Q_PROPERTY(QString appDisplayName MEMBER appDisplayName CONSTANT)
        Q_PROPERTY(QString groupTitle MEMBER groupTitle CONSTANT)
        Q_PROPERTY(QString senderName MEMBER senderName CONSTANT)
        Q_PROPERTY(QString displayBody MEMBER displayBody CONSTANT)
        Q_PROPERTY(bool isConversation MEMBER isConversation CONSTANT)
        Q_PROPERTY(QString category MEMBER category CONSTANT)

      public:
        QString groupKey;
        QString appKey;
        QString appDisplayName;
        QString groupTitle;
        QString senderName;
        QString displayBody;
        bool    isConversation = false;
        QString category;
    };

    class NotificationClassifier : public QObject {
        Q_OBJECT
        QML_ELEMENT
        QML_SINGLETON

      public:
        explicit NotificationClassifier(QObject* parent = nullptr);
        ~NotificationClassifier() override                                                   = default;
        NotificationClassifier(const NotificationClassifier&)                                = delete;
        NotificationClassifier(NotificationClassifier&&)                                     = delete;
        NotificationClassifier&                     operator=(const NotificationClassifier&) = delete;
        NotificationClassifier&                     operator=(NotificationClassifier&&)      = delete;

        [[nodiscard]] static SNotificationGroupInfo classifyNotification(const QString& appName, const QString& desktopEntry, const QString& summary, const QString& body,
                                                                         const QVariantMap& hints, bool hasInlineReply);

        [[nodiscard]] Q_INVOKABLE static SNotificationGroupInfo classify(const QString& appName, const QString& desktopEntry, const QString& summary, const QString& body,
                                                                         const QVariantMap& hints, bool hasInlineReply);
    };

} // namespace vast
