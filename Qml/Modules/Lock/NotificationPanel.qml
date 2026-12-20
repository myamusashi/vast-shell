pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Notifications
import qs.Services.Theme

ColumnLayout {
    id: root

    property bool hideBody: Configs.lockscreen.hideNotificationBody

    signal        interactionCompleted

    activeFocusOnTab: false
    focus: false
    spacing: Appearance.spacing.small

    // Header row
    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.DemiBold
            text: NotificationsService.notClosed.length > 0 ? qsTr("Notifications (%1)").arg(NotificationsService.notClosed.length) : qsTr("Notifications")
        }

        FloatingButton {
            color: root.hideBody ? ColorsService.m3Colors.m3SecondaryContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
            icon.color: root.hideBody ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
            icon.name: root.hideBody ? "visibility_off" : "visibility"
            size: "small"
            tooltipText: root.hideBody ? qsTr("Show notification content") : qsTr("Hide notification content")
            onClicked: {
                root.hideBody = !root.hideBody;
                root.interactionCompleted();
            }
        }

        FloatingButton {
            color: NotificationsService.dnd ? ColorsService.m3Colors.m3TertiaryContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
            icon.color: NotificationsService.dnd ? ColorsService.m3Colors.m3OnTertiaryContainer : ColorsService.m3Colors.m3OnSurface
            icon.name: NotificationsService.dnd ? "notifications_off" : "notifications_active"
            size: "small"
            tooltipText: NotificationsService.dnd ? qsTr("Disable Do Not Disturb") : qsTr("Enable Do Not Disturb")
            onClicked: {
                NotificationsService.dnd = !NotificationsService.dnd;
                root.interactionCompleted();
            }
        }

        FloatingButton {
            color: ColorsService.m3Colors.m3SurfaceContainerHighest
            enabled: NotificationsService.notClosed.length > 0
            icon.color: ColorsService.m3Colors.m3OnSurface
            icon.name: "clear_all"
            size: "small"
            tooltipText: qsTr("Clear all")
            onClicked: {
                NotificationsService.clearAll();
                root.interactionCompleted();
            }
        }
    }

    // Empty state
    StyledRect {
        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.minimumHeight: 160
        color: ColorsService.m3Colors.m3SurfaceContainer
        radius: Appearance.rounding.normal
        visible: NotificationsService.notClosed.length === 0

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Appearance.spacing.small

            Icon {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.extraLarge * 1.4
                themedIcon: NotificationsService.dnd ? IconMap.notificationsOff : IconMap.notificationsNone
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.normal
                text: NotificationsService.dnd ? qsTr("Do Not Disturb is on") : qsTr("No notifications")
            }
        }
    }

    // Notification list
    ListView {
        id: notifList

        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.maximumHeight: 280
        Layout.minimumHeight: 160
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: NotificationsService.notClosed
        spacing: Appearance.spacing.small
        visible: NotificationsService.notClosed.length > 0
        delegate: StyledRect {
            id: notifCard

            required property var modelData

            border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.4)
            border.width: 1
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: cardCol.implicitHeight + Appearance.padding.normal * 2
            radius: Appearance.rounding.normal
            width: notifList.width

            ColumnLayout {
                id: cardCol

                spacing: 4

                anchors {
                    left: parent.left
                    margins: Appearance.padding.normal
                    right: parent.right
                    top: parent.top
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.smaller

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Primary
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: notifCard.modelData.appName || qsTr("Notification")
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        text: FormatTimeUtils.formatRelativeTime(notifCard.modelData.time)
                    }

                    FloatingButton {
                        color: "transparent"
                        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                        icon.name: "close"
                        icon.size: 16
                        implicitHeight: 24
                        implicitWidth: 24
                        size: "small"
                        tooltipText: qsTr("Dismiss")
                        onClicked: {
                            notifCard.modelData.close();
                            root.interactionCompleted();
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.Medium
                    maximumLineCount: 1
                    text: notifCard.modelData.summary || ""
                    visible: text !== ""
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.italic: root.hideBody
                    font.pixelSize: Appearance.fonts.size.small
                    maximumLineCount: 2
                    text: root.hideBody ? qsTr("Content hidden") : (notifCard.modelData.body || "")
                    visible: (notifCard.modelData.body || "") !== ""
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
