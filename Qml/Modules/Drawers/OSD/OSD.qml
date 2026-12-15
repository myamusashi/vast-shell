pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

Item {
    id: root

    readonly property real       parentHoleHeight: parent?.holeHeight ?? (parent ? parent.height : 0) // qmllint disable missing-property
    readonly property real       parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real       parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property real       parentTopInset: parent?.topInset ?? 0 // qmllint disable missing-property
    readonly property list<Item> visibleMaskItems: [root, elevation.shadowItem]

    function                     calculateHeight() {
        var totalHeight = 0;
        var spacing     = Appearance.spacing.normal;
        var padding     = 15;

        if (GlobalStates.isOSDVisible("capslock"))
            totalHeight += 50;
        if (GlobalStates.isOSDVisible("numlock"))
            totalHeight += 50;

        var activeCount = 0;
        if (GlobalStates.isOSDVisible("capslock"))
            activeCount++;
        if (GlobalStates.isOSDVisible("numlock"))
            activeCount++;

        if (activeCount > 1)
            totalHeight += (activeCount - 1) * spacing;

        return totalHeight > 0 ? Math.ceil(totalHeight + (padding * 2)) : 0;
    }

    implicitHeight: calculateHeight()
    implicitWidth: Math.round(Math.min(320, Math.max(220, parentHoleWidth * 0.16)))
    visible: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && implicitHeight > 0 // qmllint disable
    x: Math.round(parentLeftInset + (parentHoleWidth - width) / 2)
    y: Math.round(parentTopInset + (parentHoleHeight - height) / 2)
    Behavior on implicitHeight {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Elevation {
        id: elevation

        level: 3
        radius: Appearance.rounding.large
    }

    StyledRect {
        anchors.fill: parent
        clip: true
        color: GlobalStates.drawerColors
        radius: Appearance.rounding.large

        Loader {
            active: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && (GlobalStates.isOSDVisible("numlock") || GlobalStates.isOSDVisible("capslock")) // qmllint disable
            anchors.fill: parent
            asynchronous: true
            sourceComponent: Column {
                spacing: Appearance.spacing.normal

                anchors {
                    fill: parent
                    margins: 15
                }

                Repeater {
                    model: [
                        {
                            osdVisible: "capslock",
                            lock: KeylockState.capsLock,
                            label: qsTr("Caps lock"),
                            icon: KeylockState.capsLock ? "lock" : "lock_open_right"
                        },
                        {
                            osdVisible: "numlock",
                            lock: KeylockState.numLock,
                            label: qsTr("Num Lock"),
                            icon: KeylockState.numLock ? "lock" : "lock_open_right"
                        }
                    ]
                    delegate: LockIndicator {
                        required property var modelData

                        icon: modelData.icon
                        indicator: modelData.lock
                        label: modelData.label
                        osdVisible: modelData.osdVisible
                    }
                }
            }
        }
    }
}
