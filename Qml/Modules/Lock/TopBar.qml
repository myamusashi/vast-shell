pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Widgets.Bar
import qs.Services.Notifications
import qs.Services.Theme
import qs.Services.Weather
import qs.Core.Utils

StyledRect {
    id: root

    required property bool expanded

    readonly property bool batteryAvailable: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property int  collapsedHeight: pillHeader.implicitHeight + Appearance.padding.small * 2
    readonly property int  collapsedWidth: pillHeader.implicitWidth + Appearance.padding.large * 2
    readonly property int  expandedHeight: pillHeader.implicitHeight + dashboardBody.implicitHeight + Appearance.padding.normal * 3 + Appearance.spacing.normal
    readonly property int  expandedWidth: 740
    readonly property int  unreadCount: NotificationsService.notClosed.length

    property string        pendingPowerAction: ""

    signal                 expandedRequested(bool value)
    signal                 interactionCompleted

    function               triggerPowerAction(actionName, commandArgs) {
        if (actionName === "suspend") {
            pendingPowerAction = "";
            confirmResetTimer.stop();
            Quickshell.execDetached({
                command: commandArgs
            });
            interactionCompleted();
            return;
        }

        if (pendingPowerAction === actionName) {
            pendingPowerAction = "";
            confirmResetTimer.stop();
            Quickshell.execDetached({
                command: commandArgs
            });
            interactionCompleted();
            return;
        }

        pendingPowerAction = actionName;
        confirmResetTimer.restart();
        interactionCompleted();
    }

    activeFocusOnTab: false
    border.color: expanded ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.55) : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.55)
    border.width: 1
    clip: true
    color: GlobalStates.drawerColors
    focus: false
    implicitHeight: expanded ? expandedHeight : collapsedHeight
    implicitWidth: expanded ? expandedWidth : collapsedWidth
    radius: expanded ? Appearance.rounding.large : Math.round(collapsedHeight / 2)
    onExpandedChanged: {
        if (!expanded) {
            pendingPowerAction = "";
            confirmResetTimer.stop();
        }
    }
    Behavior on implicitHeight {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }
    Behavior on implicitWidth {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }
    Behavior on radius {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Elevation {
        anchors.fill: parent
        level: root.expanded ? 4 : 2
        radius: parent.radius
    }

    Timer {
        id: confirmResetTimer

        interval: 3000
        onTriggered: root.pendingPowerAction = ""
    }

    Timer {
        id: hoverCloseTimer

        interval: 180
        onTriggered: {
            if (!islandHover.hovered)
                root.expandedRequested(false);
        }
    }

    HoverHandler {
        id: islandHover

        onHoveredChanged: {
            if (hovered) {
                hoverCloseTimer.stop();
                root.expandedRequested(true);
            } else {
                hoverCloseTimer.restart();
            }
        }
    }

    // Absorb clicks on non-interactive island background so they do not fall
    // through to the lockscreen backdrop and collapse the island.
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: root.interactionCompleted()
    }

    // Dynamic Island compact header bar (always visible at top of island)
    Item {
        id: headerContainer

        implicitHeight: pillHeader.implicitHeight + Appearance.padding.small * 2

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }

        RowLayout {
            id: pillHeader

            anchors.centerIn: parent
            spacing: Appearance.spacing.normal

            // Weather glance
            RowLayout {
                spacing: Appearance.spacing.smaller
                visible: Configs.lockscreen.showWeatherPill && WeatherService.hasData

                Icon {
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.large
                    icon: WeatherService.weatherIcon
                    type: Icon.Weather
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: `${WeatherService.temperature}°`
                }
            }

            Rectangle {
                Layout.preferredHeight: 14
                Layout.preferredWidth: 1
                color: ColorsService.m3Colors.m3OutlineVariant
                visible: Configs.lockscreen.showWeatherPill && WeatherService.hasData
            }

            // Center Clock & Date
            ClockWidget {
                id: topClock
            }

            Rectangle {
                Layout.preferredHeight: 14
                Layout.preferredWidth: 1
                color: ColorsService.m3Colors.m3OutlineVariant
                visible: Configs.lockscreen.showNotificationsPill || root.batteryAvailable
            }

            // Notification count indicator
            RowLayout {
                spacing: 4
                visible: Configs.lockscreen.showNotificationsPill

                Icon {
                    color: root.unreadCount > 0 && !NotificationsService.dnd ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: NotificationsService.dnd ? IconMap.notificationsOff : (root.unreadCount > 0 ? IconMap.notificationsActive : IconMap.notifications)
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.DemiBold
                    text: String(root.unreadCount)
                    visible: root.unreadCount > 0
                }
            }

            BatteryWidget {
                heightBattery: 18
                showTooltip: false
                widthBattery: 34
            }
        }
    }

    // Expanded Dynamic Island Unified Dashboard Body
    ColumnLayout {
        id: dashboardBody

        opacity: root.expanded ? 1 : 0
        spacing: Appearance.spacing.normal
        visible: opacity > 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.normal
                easing.bezierCurve: Appearance.animations.curves.emphasized
            }
        }

        anchors {
            left: parent.left
            leftMargin: Appearance.padding.normal
            right: parent.right
            rightMargin: Appearance.padding.normal
            top: headerContainer.bottom
            topMargin: Appearance.spacing.smaller
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.5)
        }

        // Two-column unified dashboard: Weather & Controls | Notifications
        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            DashboardPanel {
                Layout.alignment: Qt.AlignTop
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                onInteractionCompleted: root.interactionCompleted()
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.5)
            }

            NotificationPanel {
                Layout.alignment: Qt.AlignTop
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                onInteractionCompleted: root.interactionCompleted()
            }
        }

        // Power controls footer bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.5)
            visible: Configs.lockscreen.showPowerControls
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: Configs.lockscreen.showPowerControls

            StyledText {
                Layout.fillWidth: true
                color: root.pendingPowerAction !== "" ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: root.pendingPowerAction === "reboot" ? qsTr("Click Reboot again to confirm") : root.pendingPowerAction === "poweroff" ? qsTr("Click Power off again to confirm") : qsTr("System Power")
            }

            ExtendedFloatingButton {
                Layout.preferredHeight: 34
                color: ColorsService.m3Colors.m3SurfaceContainerHighest
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.name: "bedtime"
                text: qsTr("Suspend")
                textColor: ColorsService.m3Colors.m3OnSurface
                onClicked: root.triggerPowerAction("suspend", ["systemctl", "suspend"])
            }

            ExtendedFloatingButton {
                Layout.preferredHeight: 34
                color: root.pendingPowerAction === "reboot" ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
                icon.color: root.pendingPowerAction === "reboot" ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurface
                icon.name: "restart_alt"
                text: root.pendingPowerAction === "reboot" ? qsTr("Confirm") : qsTr("Reboot")
                textColor: root.pendingPowerAction === "reboot" ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurface
                onClicked: root.triggerPowerAction("reboot", ["systemctl", "reboot"])
            }

            ExtendedFloatingButton {
                Layout.preferredHeight: 34
                color: root.pendingPowerAction === "poweroff" ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
                icon.color: root.pendingPowerAction === "poweroff" ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurface
                icon.name: "power_settings_new"
                text: root.pendingPowerAction === "poweroff" ? qsTr("Confirm") : qsTr("Power off")
                textColor: root.pendingPowerAction === "poweroff" ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurface
                onClicked: root.triggerPowerAction("poweroff", ["systemctl", "poweroff"])
            }
        }
    }
}
