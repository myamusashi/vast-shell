pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Vast.Color

import qs.Core.Configs

Scope {
    id: root

    property bool  blending: false
    property real  blendProgress: 1.0
    property int   duration: Appearance.animations.durations.small
    property color fromColor: target
    property color target: "transparent"
    property color toColor: target
    property color value: target

    onBlendProgressChanged: {
        if (!blending)
            return;
        if (blendProgress >= 1) {
            value    = toColor;
            blending = false;
        } else if (blendProgress > 0) {
            value = ColorUtils.blendColors(fromColor, toColor, blendProgress);
        }
    }
    onTargetChanged: {
        blendAnim.stop();
        fromColor     = value;
        toColor       = target;
        blending      = true;
        blendProgress = 0.0;
        blendAnim.start();
    }

    NAnim {
        id: blendAnim

        duration: root.duration
        from: 0.0
        property: "blendProgress"
        target: root
        to: 1.0
    }
}
