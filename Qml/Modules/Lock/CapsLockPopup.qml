import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    property bool capsLockOn: false

    activeFocusOnTab: false
    focus: false
    implicitHeight: popupContent.implicitHeight + Appearance.margin.large * 2
    implicitWidth: popupContent.implicitWidth + Appearance.margin.large * 2
    opacity: 0
    scale: 0.92
    visible: opacity > 0
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.normal
            easing.bezierCurve: Appearance.animations.curves.emphasized
        }
    }
    Behavior on scale {
        NAnim {
            duration: Appearance.animations.durations.normal
            easing.bezierCurve: Appearance.animations.curves.emphasized
        }
    }

    StyledRect {
        anchors.fill: parent
        border.color: ColorsService.m3Colors.m3OutlineVariant
        border.width: 1
        color: ColorsService.m3Colors.m3SurfaceContainer
        radius: Appearance.rounding.large

        Elevation {
            anchors.fill: parent
            level: 3
            radius: parent.radius
        }

        Row {
            id: popupContent

            anchors.centerIn: parent
            spacing: Appearance.spacing.normal

            StyledText {
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.extraLarge
                font.weight: Font.Medium
                text: qsTr("Caps Lock")
            }

            Icon {
                color: root.capsLockOn ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3Tertiary
                font.pixelSize: Appearance.fonts.size.extraLarge
                themedIcon: root.capsLockOn ? IconMap.lock : IconMap.lockOpenRight
            }
        }
    }

    Timer {
        id: capslockPopupTimer

        interval: 2000
        repeat: false
        onTriggered: {
            root.opacity = 0;
            root.scale   = 0.92;
        }
    }

    Connections {

        function onCapsLockChanged() {
            root.capsLockOn = KeylockService.capsLock;
            root.opacity    = 1;
            root.scale      = 1;
            capslockPopupTimer.restart();
        }

        target: KeylockService
    }
}
