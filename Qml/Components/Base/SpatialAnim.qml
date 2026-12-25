import QtQuick

import qs.Core.Configs

NumberAnimation {
    id: root

    readonly property bool isStandard: Appearance.animations.scheme === "standard"

    property int           speed: SpatialAnim.Default

    enum Speed {
        Fast,
        Default,
        Slow
    }
    duration: {
        if (speed === SpatialAnim.Fast)
            return isStandard ? Appearance.animations.durations.standardFastSpatial : Appearance.animations.durations.expressiveFastSpatial;
        if (speed === SpatialAnim.Slow)
            return isStandard ? Appearance.animations.durations.standardSlowSpatial : Appearance.animations.durations.expressiveSlowSpatial;
        return isStandard ? Appearance.animations.durations.standardDefaultSpatial : Appearance.animations.durations.expressiveDefaultSpatial;
    }
    easing.bezierCurve: {
        if (speed === SpatialAnim.Fast)
            return isStandard ? Appearance.animations.curves.standardFastSpatial : Appearance.animations.curves.expressiveFastSpatial;
        if (speed === SpatialAnim.Slow)
            return isStandard ? Appearance.animations.curves.standardSlowSpatial : Appearance.animations.curves.expressiveSlowSpatial;
        return isStandard ? Appearance.animations.curves.standardDefaultSpatial : Appearance.animations.curves.expressiveDefaultSpatial;
    }
    easing.type: Easing.BezierSpline
}
