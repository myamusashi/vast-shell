pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Notifications
import qs.Services.Theme

ColumnLayout {
    id: root

    property var  expandedGroups: ({})
    property bool hideBody: Configs.lockscreen.hideNotificationBody

    signal        interactionCompleted

    function      isGroupExpanded(groupKey: string): bool {
        return Boolean(root.expandedGroups[groupKey]);
    }

    function      toggleGroupExpanded(groupKey: string): void {
        const next          = Object.assign({}, root.expandedGroups);
        next[groupKey]      = !next[groupKey];
        root.expandedGroups = next;
    }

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
            text: NotificationsService.centerStackModel.totalNotificationCount > 0 ? qsTr("Notifications (%1)").arg(NotificationsService.centerStackModel.totalNotificationCount) : qsTr("Notifications")
        }

        FloatingButton {
            color: root.hideBody ? ColorsService.m3Colors.m3SecondaryContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
            icon.color: root.hideBody ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
            icon.themedIcon: root.hideBody ? IconMap.visibilityOff : IconMap.visibility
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
            icon.themedIcon: NotificationsService.dnd ? IconMap.notificationsOff : IconMap.notificationsActive
            size: "small"
            tooltipText: NotificationsService.dnd ? qsTr("Disable Do Not Disturb") : qsTr("Enable Do Not Disturb")
            onClicked: {
                NotificationsService.dnd = !NotificationsService.dnd;
                root.interactionCompleted();
            }
        }

        FloatingButton {
            color: ColorsService.m3Colors.m3SurfaceContainerHighest
            enabled: NotificationsService.centerStackModel.totalNotificationCount > 0
            icon.color: ColorsService.m3Colors.m3OnSurface
            icon.themedIcon: IconMap.clearAll
            size: "small"
            tooltipText: qsTr("Clear all")
            onClicked: {
                NotificationsService.clearAll();
                root.expandedGroups = ({});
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
        visible: NotificationsService.centerStackModel.totalNotificationCount === 0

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

    // Stacked notification list
    ListView {
        id: notifList

        Layout.fillHeight: true
        Layout.fillWidth: true
        Layout.maximumHeight: 280
        Layout.minimumHeight: 160
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: NotificationsService.centerStackModel
        spacing: Appearance.spacing.small
        visible: NotificationsService.centerStackModel.totalNotificationCount > 0
        delegate: StyledRect {
            id: notifCard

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

            readonly property bool   critical: notifCard.urgency === NotificationUrgency.Critical
            readonly property string headerTitle: {
                if (root.hideBody)
                    return notifCard.appName || qsTr("Notification");
                if (notifCard.isConversation && notifCard.groupTitle !== "") {
                    if (notifCard.appName !== "" && notifCard.groupTitle.toLowerCase() !== notifCard.appName.toLowerCase())
                        return notifCard.groupTitle + " · " + notifCard.appName;
                    return notifCard.groupTitle;
                }
                return notifCard.appName || qsTr("Notification");
            }
            readonly property bool   isMulti: notifCard.stackCount > 1
            readonly property bool   localExpanded: notifCard.isMulti && !root.hideBody && root.isGroupExpanded(notifCard.groupKey)

            border.color: notifCard.critical ? ColorsService.m3Colors.m3Error : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.4)
            border.width: 1
            clip: true
            color: notifCard.critical ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: cardCol.implicitHeight + Appearance.padding.normal * 2
            radius: Appearance.rounding.normal
            width: notifList.width
            Behavior on implicitHeight {
                NAnim {
                    duration: Appearance.animations.durations.small
                    easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                }
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: notifCard.isMulti && !root.hideBody ? Qt.PointingHandCursor : Qt.ArrowCursor
                enabled: notifCard.isMulti && !root.hideBody
                hoverEnabled: true
                onClicked: {
                    root.toggleGroupExpanded(notifCard.groupKey);
                    root.interactionCompleted();
                }
            }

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
                        color: notifCard.critical ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3Primary
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: notifCard.headerTitle
                    }

                    StyledRect {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: 18
                        Layout.preferredWidth: Math.max(20, badgeText.implicitWidth + 10)
                        color: notifCard.critical ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3SecondaryContainer
                        radius: Appearance.rounding.full
                        visible: notifCard.isMulti

                        StyledText {
                            id: badgeText

                            anchors.centerIn: parent
                            color: notifCard.critical ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnSecondaryContainer
                            font.pixelSize: Appearance.fonts.size.small - 1
                            font.weight: Font.DemiBold
                            text: String(notifCard.stackCount)
                        }
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        text: notifCard.latestTimestamp > 0 ? FormatTimeUtils.formatRelativeTime(new Date(notifCard.latestTimestamp)) : ""
                    }

                    FloatingButton {
                        color: "transparent"
                        elevated: false
                        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                        icon.size: 16
                        icon.themedIcon: notifCard.localExpanded ? IconMap.expandLess : IconMap.expandMore
                        implicitHeight: 24
                        implicitWidth: 24
                        size: "compact"
                        tooltipText: notifCard.localExpanded ? qsTr("Collapse") : qsTr("Expand")
                        visible: notifCard.isMulti && !root.hideBody
                        onClicked: {
                            root.toggleGroupExpanded(notifCard.groupKey);
                            root.interactionCompleted();
                        }
                    }

                    FloatingButton {
                        color: "transparent"
                        elevated: false
                        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                        icon.size: 16
                        icon.themedIcon: IconMap.close
                        implicitHeight: 24
                        implicitWidth: 24
                        size: "compact"
                        tooltipText: notifCard.isMulti ? qsTr("Dismiss group") : qsTr("Dismiss")
                        onClicked: {
                            NotificationsService.closeGroup(notifCard.groupKey);
                            root.interactionCompleted();
                        }
                    }
                }

                // Hidden content state
                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.italic: true
                    font.pixelSize: Appearance.fonts.size.small
                    text: notifCard.isMulti ? qsTr("%n hidden notification(s)", "", notifCard.stackCount) : qsTr("Content hidden")
                    visible: root.hideBody
                }

                // Collapsed / single visible content
                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.Medium
                    maximumLineCount: 1
                    text: notifCard.latestNotification?.summary ?? ""
                    visible: !root.hideBody && !notifCard.localExpanded && !(notifCard.isMulti && notifCard.isConversation) && text !== ""
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    maximumLineCount: 2
                    text: notifCard.latestNotification?.displayBody || notifCard.latestNotification?.body || ""
                    visible: !root.hideBody && !notifCard.localExpanded && !(notifCard.isMulti && notifCard.isConversation) && text !== ""
                    wrapMode: Text.WordWrap
                }

                // Collapsed conversation preview lines
                Repeater {
                    model: (!root.hideBody && notifCard.isMulti && !notifCard.localExpanded && notifCard.isConversation) ? (notifCard.items ?? []).slice(0, 3) : []
                    delegate: RowLayout {
                        id: lockMsgRow

                        required property int    index
                        required property var    modelData

                        readonly property string senderText: {
                            const sender = lockMsgRow.modelData?.senderName ?? "";
                            if (sender !== "" && sender.toLowerCase() !== notifCard.groupTitle.toLowerCase())
                                return sender;
                            return "";
                        }

                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            Layout.maximumWidth: notifCard.width * 0.36
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            font.weight: Font.DemiBold
                            text: lockMsgRow.senderText
                            visible: text !== ""
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            maximumLineCount: 1
                            text: lockMsgRow.modelData?.displayBody || lockMsgRow.modelData?.body || lockMsgRow.modelData?.summary || ""
                        }
                    }
                }

                // Expanded stack items
                Repeater {
                    model: notifCard.localExpanded ? (notifCard.items ?? []) : []
                    delegate: StyledRect {
                        id: lockChildCard

                        required property int index
                        required property var modelData

                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3SurfaceContainerHigh
                        implicitHeight: lockChildCol.implicitHeight + Appearance.padding.small * 2
                        radius: Appearance.rounding.small

                        ColumnLayout {
                            id: lockChildCol

                            spacing: 2

                            anchors {
                                left: parent.left
                                margins: Appearance.padding.small
                                right: parent.right
                                top: parent.top
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                StyledText {
                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurface
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.small
                                    font.weight: Font.DemiBold
                                    text: (notifCard.isConversation && (lockChildCard.modelData?.senderName ?? "") !== "") ? lockChildCard.modelData.senderName : (lockChildCard.modelData?.summary ?? "")
                                }

                                StyledText {
                                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    font.pixelSize: Appearance.fonts.size.small - 1
                                    text: lockChildCard.modelData?.time ? FormatTimeUtils.formatRelativeTime(lockChildCard.modelData.time) : ""
                                }

                                FloatingButton {
                                    color: "transparent"
                                    elevated: false
                                    icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    icon.size: 14
                                    icon.themedIcon: IconMap.close
                                    implicitHeight: 20
                                    implicitWidth: 20
                                    size: "compact"
                                    tooltipText: qsTr("Dismiss")
                                    onClicked: {
                                        if (lockChildCard.modelData)
                                            lockChildCard.modelData.close();
                                        root.interactionCompleted();
                                    }
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.small
                                maximumLineCount: 2
                                text: lockChildCard.modelData?.displayBody || lockChildCard.modelData?.body || ""
                                visible: text !== ""
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }
}
