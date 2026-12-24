pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Services.Theme

Scope {
    id: root

    required property bool  running

    readonly property color color: root.animatedColor
    readonly property int   stepDuration: Appearance.animations.durations.large

    property color          animatedColor: ColorsService.m3Colors.m3Red

    SequentialAnimation {
        loops: Animation.Infinite
        running: root.running

        ColorAnimation {
            duration: root.stepDuration
            easing.type: Easing.InOutSine
            from: ColorsService.m3Colors.m3Red
            property: "animatedColor"
            target: root
            to: ColorsService.m3Colors.m3Orange
        }

        ColorAnimation {
            duration: root.stepDuration
            easing.type: Easing.InOutSine
            from: ColorsService.m3Colors.m3Orange
            property: "animatedColor"
            target: root
            to: ColorsService.m3Colors.m3Red
        }
    }
}
