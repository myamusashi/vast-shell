pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base

Transition {
    id: root

    required property bool opening

    ParallelAnimation {

        EffectsAnim {
            from: root.opening ? 0.0 : 1.0
            property: "opacity"
            speed: EffectsAnim.Fast
            to: root.opening ? 1.0 : 0.0
        }

        SpatialAnim {
            from: root.opening ? 0.86 : 1.0
            property: "scale"
            speed: root.opening ? SpatialAnim.Default : SpatialAnim.Fast
            to: root.opening ? 1.0 : 0.92
        }
    }
}
