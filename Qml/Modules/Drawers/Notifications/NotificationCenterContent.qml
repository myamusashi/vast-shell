pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Modules.Drawers.Notifications.Components
import qs.Services.Notifications
import qs.Services.Theme

StyledRect {
    id: centerRoot

    property alias loader: loader

    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainer, 0.4)
    radius: Appearance.rounding.normal

    RowLayout {
        id: headerBar

        height: 44
        spacing: Appearance.spacing.small

        anchors {
            left: parent.left
            leftMargin: Appearance.margin.normal
            right: parent.right
            rightMargin: Appearance.margin.normal
            top: parent.top
            topMargin: 8
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.DemiBold
            text: NotificationsService.centerStackModel.totalNotificationCount > 0 ? qsTr("Notifications (%1)").arg(NotificationsService.centerStackModel.totalNotificationCount) : qsTr("Notifications")
        }

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: 30
            implicitWidth: Math.ceil(clearMetrics.advanceWidth(textClear.text)) + 28
            opacity: NotificationsService.centerStackModel.totalNotificationCount > 0 ? 1.0 : 0.45

            FontMetrics {
                id: clearMetrics

                font: textClear.font
            }

            StyledText {
                id: textClear

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.medium
                font.weight: Font.Medium
                text: qsTr("Clear all")
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: NotificationsService.centerStackModel.totalNotificationCount > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                enabled: NotificationsService.centerStackModel.totalNotificationCount > 0
                hoverEnabled: true
                onClicked: NotificationsService.clearAll()
            }
        }

        FloatingButton {
            id: dndButton

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: 30
            Layout.preferredWidth: 30
            backgroundRadius: Appearance.rounding.normal
            color: NotificationsService.dnd ? ColorsService.m3Colors.m3TertiaryContainer : ColorsService.m3Colors.m3SurfaceContainer
            elevated: false
            icon.color: NotificationsService.dnd ? ColorsService.m3Colors.m3OnTertiaryContainer : ColorsService.m3Colors.m3OnSurface
            icon.size: Appearance.fonts.size.large
            icon.themedIcon: NotificationsService.dnd ? IconMap.notificationsOff : IconMap.notificationsActive
            size: "compact"
            tooltipText: NotificationsService.dnd ? qsTr("Disable Do Not Disturb") : qsTr("Enable Do Not Disturb")
            onClicked: NotificationsService.dnd = !NotificationsService.dnd
        }
    }

    Loader {
        id: loader

        active: true
        asynchronous: true
        sourceComponent: StyledRect {
            anchors.fill: parent
            clip: true
            color: "transparent"

            ListView {
                id: notifListView

                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: 240
                model: NotificationsService.centerStackModel
                spacing: Appearance.spacing.small
                delegate: Item {
                    id: delegateRoot

                    required property string appIcon
                    required property string appName
                    required property bool   expanded
                    required property string groupKey
                    required property string groupTitle
                    required property int    index
                    required property bool   isConversation
                    required property var    items
                    required property var    latestNotification
                    required property real   latestTimestamp
                    required property int    revision
                    required property int    stackCount
                    required property int    urgency

                    implicitHeight: stackCard.implicitHeight
                    width: notifListView.width

                    NotificationStackCard {
                        id: stackCard

                        appIcon: delegateRoot.appIcon
                        appName: delegateRoot.appName
                        expanded: delegateRoot.expanded
                        groupKey: delegateRoot.groupKey
                        groupTitle: delegateRoot.groupTitle
                        isConversation: delegateRoot.isConversation
                        items: delegateRoot.items
                        latestNotification: delegateRoot.latestNotification
                        latestTimestamp: delegateRoot.latestTimestamp
                        showDismissButton: true
                        showTimer: false
                        stackCount: delegateRoot.stackCount
                        swipeEnabled: true
                        urgency: delegateRoot.urgency
                        width: delegateRoot.width
                        onDismissGroupRequested: NotificationsService.closeGroup(delegateRoot.groupKey)
                        onDismissItemRequested: item => {
                            if (item)
                                item.close();
                        }
                        onSwipedOut: NotificationsService.closeGroup(delegateRoot.groupKey)
                        onToggleExpandRequested: NotificationsService.centerStackModel.toggleExpanded(delegateRoot.groupKey)
                    }
                }
                displaced: Transition {

                    NAnim {
                        duration: Appearance.animations.durations.small
                        easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                        properties: "y"
                    }
                }
                move: Transition {

                    NAnim {
                        duration: Appearance.animations.durations.small
                        easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                        properties: "y"
                    }
                }

                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 10
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Appearance.spacing.small
                visible: NotificationsService.centerStackModel.totalNotificationCount === 0

                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.extraLarge * 1.2
                    opacity: 0.6
                    themedIcon: NotificationsService.dnd ? IconMap.notificationsOff : IconMap.notificationsNone
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.medium
                    opacity: 0.6
                    text: NotificationsService.dnd ? qsTr("Do Not Disturb is on") : qsTr("No notifications")
                }
            }
        }

        anchors {
            bottom: parent.bottom
            bottomMargin: 10
            left: parent.left
            right: parent.right
            top: headerBar.bottom
            topMargin: Appearance.margin.small
        }
    }
}
