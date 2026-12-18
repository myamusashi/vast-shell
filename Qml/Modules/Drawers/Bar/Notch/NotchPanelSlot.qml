pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs

Item {
    id: root

    required property bool      isCurrent
    required property real      slotHeight
    required property real      slotWidth
    required property Component sourceComponent

    readonly property var       loaderItem: slotLoader.item

    property bool               asynchronous: false
    property real               latchedHeight: 0
    property real               latchedWidth: 0

    enabled: root.isCurrent
    height: root.isCurrent ? root.slotHeight : root.latchedHeight
    opacity: root.isCurrent ? 1 : 0
    scale: root.isCurrent ? 1.0 : 0.96
    visible: opacity > 0
    width: root.isCurrent ? root.slotWidth : root.latchedWidth
    x: Math.round((parent.width - width) / 2)
    y: 0
    z: root.isCurrent ? 1 : 0
    onIsCurrentChanged: {
        if (root.isCurrent) {
            root.latchedWidth  = root.slotWidth;
            root.latchedHeight = root.slotHeight;
        }
    }
    onSlotHeightChanged: {
        if (root.isCurrent)
            root.latchedHeight = root.slotHeight;
    }
    onSlotWidthChanged: {
        if (root.isCurrent)
            root.latchedWidth = root.slotWidth;
    }
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.small
        }
    }
    Behavior on scale {
        NAnim {
            duration: Appearance.animations.durations.normal
            easing.bezierCurve: Appearance.animations.curves.emphasized
        }
    }

    Loader {
        id: slotLoader

        active: root.isCurrent || root.opacity > 0
        anchors.fill: parent
        asynchronous: root.asynchronous
        sourceComponent: root.sourceComponent
    }
}
