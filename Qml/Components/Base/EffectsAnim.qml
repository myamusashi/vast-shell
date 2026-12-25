import QtQuick

import qs.Core.Configs

NumberAnimation {
    id: root

    property int speed: EffectsAnim.Default

    enum Speed {
        Fast,
        Default,
        Slow
    }
    duration: {
        if (speed === EffectsAnim.Fast)
            return Appearance.animations.durations.expressiveFastEffects;
        if (speed === EffectsAnim.Slow)
            return Appearance.animations.durations.expressiveSlowEffects;
        return Appearance.animations.durations.expressiveDefaultEffects;
    }
    easing.bezierCurve: {
        if (speed === EffectsAnim.Fast)
            return Appearance.animations.curves.expressiveFastEffects;
        if (speed === EffectsAnim.Slow)
            return Appearance.animations.curves.expressiveSlowEffects;
        return Appearance.animations.curves.expressiveDefaultEffects;
    }
    easing.type: Easing.BezierSpline
}
