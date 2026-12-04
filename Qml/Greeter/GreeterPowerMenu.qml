pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services

Item {
    id: root

    required property GreeterColors greeterColors

    property string                 pendingAction: ""

    function                        triggerPowerAction(actionName, commandArgs) {
        if (actionName === "suspend") {
            pendingAction = "";
            confirmResetTimer.stop();
            Quickshell.execDetached({
                command: commandArgs
            });
            return;
        }

        if (pendingAction === actionName) {
            pendingAction = "";
            confirmResetTimer.stop();
            Quickshell.execDetached({
                command: commandArgs
            });
            return;
        }

        pendingAction = actionName;
        confirmResetTimer.restart();
    }

    implicitHeight: pillSurface.implicitHeight
    implicitWidth: pillSurface.implicitWidth
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Timer {
        id: confirmResetTimer

        interval: 3000
        onTriggered: root.pendingAction = ""
    }

    StyledRect {
        id: pillSurface

        border.color: root.greeterColors.pillBorder
        border.width: 1
        color: root.greeterColors.pillBackground
        implicitHeight: powerRow.implicitHeight + Appearance.padding.small * 2
        implicitWidth: powerRow.implicitWidth + Appearance.padding.normal * 2
        radius: Appearance.rounding.full

        Elevation {
            anchors.fill: parent
            level: 2
            radius: parent.radius
        }

        RowLayout {
            id: powerRow

            anchors.centerIn: parent
            spacing: Appearance.spacing.small

            StyledText {
                color: Colours.m3Colors.m3Error
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: root.pendingAction === "reboot" ? qsTr("Click again to reboot") : qsTr("Click again to shut down")
                visible: root.pendingAction !== ""
            }

            FloatingButton {
                color: Qt.alpha(Colours.m3Colors.m3SurfaceContainerHighest, 0.9)
                icon.color: Colours.m3Colors.m3OnSurface
                icon.name: "bedtime"
                size: "regular"
                tooltipPosition: Edges.Top
                tooltipText: qsTr("Suspend")
                onClicked: root.triggerPowerAction("suspend", ["systemctl", "suspend"])
            }

            FloatingButton {
                color: root.pendingAction === "reboot" ? Colours.m3Colors.m3ErrorContainer : Qt.alpha(Colours.m3Colors.m3SurfaceContainerHighest, 0.9)
                icon.color: root.pendingAction === "reboot" ? Colours.m3Colors.m3OnErrorContainer : Colours.m3Colors.m3OnSurface
                icon.name: "restart_alt"
                size: "regular"
                tooltipPosition: Edges.Top
                tooltipText: root.pendingAction === "reboot" ? qsTr("Confirm reboot") : qsTr("Reboot")
                onClicked: root.triggerPowerAction("reboot", ["systemctl", "reboot"])
            }

            FloatingButton {
                color: root.pendingAction === "poweroff" ? Colours.m3Colors.m3ErrorContainer : Qt.alpha(Colours.m3Colors.m3SurfaceContainerHighest, 0.9)
                icon.color: root.pendingAction === "poweroff" ? Colours.m3Colors.m3OnErrorContainer : Colours.m3Colors.m3OnSurface
                icon.name: "power_settings_new"
                size: "regular"
                tooltipPosition: Edges.Top
                tooltipText: root.pendingAction === "poweroff" ? qsTr("Confirm power off") : qsTr("Power off")
                onClicked: root.triggerPowerAction("poweroff", ["systemctl", "poweroff"])
            }
        }
    }
}
