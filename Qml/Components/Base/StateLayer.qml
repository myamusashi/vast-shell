import QtQuick

Rectangle {
    id: root

    required property bool layerEnabled
    required property bool layerHovered
    required property bool layerPressed

    property bool          layerDragged: false
    property bool          layerFocused: false

    color: "transparent"
    opacity: {
        if (!layerEnabled)
            return 0.0;
        if (layerDragged)
            return 0.16;
        if (layerPressed || layerFocused)
            return 0.10;
        if (layerHovered)
            return 0.08;
        return 0.0;
    }
    radius: 0
    visible: opacity > 0.001
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
}
