pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    readonly property bool  hovered: toolbarHover.hovered
    readonly property bool  isVertical: orientation === Qt.Vertical
    readonly property color resolvedContainerColor: {
        if (customContainerColor.a > 0)
            return customContainerColor;
        if (colorStyle === "vibrant")
            return ColorsService.m3Colors.m3PrimaryContainer;
        return Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.96);
    }

    property string         colorStyle: "standard"
    property bool           compact: false
    default property alias  content: contentLayout.data
    property color          customBorderColor: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.75)
    property color          customContainerColor: "transparent"
    property int            elevationLevel: 3
    property int            orientation: Qt.Horizontal
    property int            paddingHorizontal: compact ? Appearance.padding.normal : Appearance.padding.large
    property int            paddingVertical: compact ? Appearance.padding.small : Appearance.padding.normal
    property bool           shown: true
    property int            spacing: Appearance.spacing.small

    implicitHeight: isVertical ? (contentLayout.implicitHeight + paddingHorizontal * 2) : (contentLayout.implicitHeight + paddingVertical * 2)
    implicitWidth: isVertical ? (contentLayout.implicitWidth + paddingVertical * 2) : (contentLayout.implicitWidth + paddingHorizontal * 2)
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.92
    visible: opacity > 0.01
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    Behavior on scale {
        SpatialAnim {
            speed: SpatialAnim.Default
        }
    }

    Elevation {
        anchors.fill: surfaceRect
        level: root.elevationLevel
        radius: surfaceRect.radius
        visible: root.elevationLevel > 0
    }

    Rectangle {
        id: surfaceRect

        anchors.fill: parent
        border.color: root.colorStyle === "vibrant" ? "transparent" : root.customBorderColor
        border.width: root.colorStyle === "vibrant" ? 0 : 1
        color: root.resolvedContainerColor
        radius: Appearance.rounding.full
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
    }

    // Swallow pointer events so clicks on the floating toolbar never pass through underneath.
    MouseArea {
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        anchors.fill: parent
    }

    HoverHandler {
        id: toolbarHover
    }

    GridLayout {
        id: contentLayout

        anchors.centerIn: parent
        columnSpacing: root.spacing
        columns: root.isVertical ? 1 : 100
        rowSpacing: root.spacing
    }
}
