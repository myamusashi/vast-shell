import QtQuick

import qs.Core.Configs

ColorAnimation {
    id: root

    property int speed: CAnim.Default

    enum Speed {
        Fast,
        Default,
        Slow
    }
    duration: {
        if (speed === CAnim.Fast)
            return Appearance.animations.durations.expressiveFastEffects;
        if (speed === CAnim.Slow)
            return Appearance.animations.durations.expressiveSlowEffects;
        return Appearance.animations.durations.expressiveDefaultEffects;
    }
    easing.bezierCurve: {
        if (speed === CAnim.Fast)
            return Appearance.animations.curves.expressiveFastEffects;
        if (speed === CAnim.Slow)
            return Appearance.animations.curves.expressiveSlowEffects;
        return Appearance.animations.curves.expressiveDefaultEffects;
    }
    easing.type: Easing.BezierSpline
}
