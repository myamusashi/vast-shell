pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

StyledRect {
    id: root

    required property bool active
    required property Item frozenSource
    required property int  localCursorX
    required property int  localCursorY
    required property var  loupeGeometry
    required property int  outputHeight
    required property int  outputWidth
    required property bool showDimensions
    required property int  virtualCursorX
    required property int  virtualCursorY

    readonly property int  framePadding: 4
    readonly property int  totalHeight: viewportSize + footerLabel.implicitHeight + framePadding * 3
    readonly property int  totalWidth: viewportSize + framePadding * 2

    property int           viewportSize: 128
    property int           zoomFactor: 4

    function               refreshLoupe(): void {
        if (root.active && root.frozenSource !== null)
            magnifiedSource.scheduleUpdate();
    }

    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.85)
    border.width: 1
    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.96)
    height: totalHeight
    radius: Appearance.rounding.normal
    visible: active
    width: totalWidth
    x: root.loupeGeometry.x ?? 8
    y: root.loupeGeometry.y ?? 8
    onActiveChanged: refreshLoupe()
    onFrozenSourceChanged: refreshLoupe()
    onLoupeGeometryChanged: refreshLoupe()

    Rectangle {
        id: viewportClip

        border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.5)
        border.width: 1
        clip: true
        color: ColorsService.m3Colors.m3SurfaceContainerLowest
        height: root.viewportSize
        radius: Appearance.rounding.small
        width: root.viewportSize
        x: root.framePadding
        y: root.framePadding

        ShaderEffectSource {
            id: magnifiedSource

            height: root.loupeGeometry.innerH ?? 0
            hideSource: false
            live: false
            smooth: false
            sourceItem: root.active ? root.frozenSource : null
            sourceRect: Qt.rect(root.loupeGeometry.srcX ?? 0, root.loupeGeometry.srcY ?? 0, root.loupeGeometry.srcW ?? 0, root.loupeGeometry.srcH ?? 0)
            width: root.loupeGeometry.innerW ?? 0
            x: root.loupeGeometry.innerX ?? 0
            y: root.loupeGeometry.innerY ?? 0
        }

        // Horizontal crosshair
        Rectangle {
            color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.72)
            height: 1
            width: parent.width
            x: 0
            y: Math.floor(parent.height / 2)
        }

        // Vertical crosshair
        Rectangle {
            color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.72)
            height: parent.height
            width: 1
            x: Math.floor(parent.width / 2)
            y: 0
        }

        // Exact cursor pixel highlight box centered in the loupe
        Rectangle {
            anchors.centerIn: parent
            border.color: ColorsService.m3Colors.m3OnSurface
            border.width: 1
            color: "transparent"
            height: root.zoomFactor + 2
            width: root.zoomFactor + 2
        }
    }

    StyledText {
        id: footerLabel

        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.framePadding
        anchors.horizontalCenter: parent.horizontalCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.family: Fonts.mono
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.Medium
        text: root.showDimensions ? `${root.virtualCursorX},${root.virtualCursorY} • ${root.outputWidth}×${root.outputHeight}` : `${root.virtualCursorX}, ${root.virtualCursorY}`
    }
}
