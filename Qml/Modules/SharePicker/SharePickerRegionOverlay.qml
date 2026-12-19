pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Scope {
    id: root

    required property bool active

    property string        activeOutputName: ""
    property real          endX: 0
    property real          endY: 0
    property real          pendingEndX: 0
    property real          pendingEndY: 0
    property bool          selecting: false
    property real          startX: 0
    property real          startY: 0

    signal                 cancelled
    signal                 regionSelected(string outputName, int regionX, int regionY, int regionWidth, int regionHeight)

    function               resetSelection(): void {
        root.activeOutputName = "";
        root.startX           = 0;
        root.startY           = 0;
        root.endX             = 0;
        root.endY             = 0;
        root.pendingEndX      = 0;
        root.pendingEndY      = 0;
        root.selecting        = false;
    }

    onActiveChanged: {
        if (!active)
            root.resetSelection();
    }

    FrameAnimation {
        id: dragSync

        running: root.selecting
        onTriggered: {
            if (root.endX !== root.pendingEndX)
                root.endX = root.pendingEndX;
            if (root.endY !== root.pendingEndY)
                root.endY = root.pendingEndY;
        }
    }

    Variants {
        model: root.active ? Quickshell.screens : []
        delegate: PanelWindow {
            id: overlayWindow

            required property ShellScreen modelData

            readonly property bool        hasSelection: root.selecting && isActiveOutput && selectionWidth > 0 && selectionHeight > 0
            readonly property bool        isActiveOutput: root.activeOutputName === modelData.name
            readonly property real        selectionBottom: Math.min(height, Math.max(root.startY, root.endY))
            readonly property int         selectionHeight: Math.max(0, Math.round(selectionBottom - selectionTop))
            readonly property real        selectionLeft: Math.max(0, Math.min(root.startX, root.endX))
            readonly property real        selectionRight: Math.min(width, Math.max(root.startX, root.endX))
            readonly property real        selectionTop: Math.max(0, Math.min(root.startY, root.endY))
            readonly property int         selectionWidth: Math.max(0, Math.round(selectionRight - selectionLeft))

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: LayerNamespaces.sharePicker
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            screen: modelData
            visible: true

            anchors {
                bottom: true
                left: true
                right: true
                top: true
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.45)
            }

            Rectangle {
                border.color: ColorsService.m3Colors.m3Primary
                border.width: 2
                color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.16)
                height: overlayWindow.hasSelection ? overlayWindow.selectionHeight : 0
                visible: overlayWindow.hasSelection
                width: overlayWindow.hasSelection ? overlayWindow.selectionWidth : 0
                x: overlayWindow.hasSelection ? overlayWindow.selectionLeft : 0
                y: overlayWindow.hasSelection ? overlayWindow.selectionTop : 0
            }

            StyledRect {
                id: dimensionBadge

                color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.92)
                implicitHeight: badgeText.implicitHeight + Appearance.padding.small * 2
                implicitWidth: badgeText.implicitWidth + Appearance.padding.normal * 2
                radius: Appearance.rounding.full
                visible: overlayWindow.hasSelection
                x: Math.max(8, Math.min(overlayWindow.width - implicitWidth - 8, overlayWindow.selectionLeft))
                y: {
                    if (overlayWindow.selectionTop > implicitHeight + 12)
                        return overlayWindow.selectionTop - implicitHeight - 8;
                    return Math.min(overlayWindow.height - implicitHeight - 8, overlayWindow.selectionBottom + 8);
                }

                StyledText {
                    id: badgeText

                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.DemiBold
                    text: `${overlayWindow.modelData.name} • ${overlayWindow.selectionWidth} × ${overlayWindow.selectionHeight}`
                }
            }

            StyledRect {

                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: Appearance.margin.large
                }

                color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.9)
                implicitHeight: hintText.implicitHeight + Appearance.padding.small * 2
                implicitWidth: hintText.implicitWidth + Appearance.padding.large * 2
                radius: Appearance.rounding.full
                visible: !root.selecting

                StyledText {
                    id: hintText

                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: qsTr("Drag on %1 to select a region • Right-click or Esc to go back").arg(overlayWindow.modelData.name)
                }
            }

            MouseArea {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPositionChanged: event => {
                    if (!root.selecting || !overlayWindow.isActiveOutput)
                        return;
                    root.pendingEndX = Math.max(0, Math.min(overlayWindow.width, Math.round(event.x)));
                    root.pendingEndY = Math.max(0, Math.min(overlayWindow.height, Math.round(event.y)));
                }
                onPressed: event => {
                    if (event.button === Qt.RightButton) {
                        root.resetSelection();
                        root.cancelled();
                        return;
                    }
                    const clampedX        = Math.max(0, Math.min(overlayWindow.width, Math.round(event.x)));
                    const clampedY        = Math.max(0, Math.min(overlayWindow.height, Math.round(event.y)));
                    root.activeOutputName = overlayWindow.modelData.name;
                    root.startX           = clampedX;
                    root.startY           = clampedY;
                    root.endX             = clampedX;
                    root.endY             = clampedY;
                    root.pendingEndX      = clampedX;
                    root.pendingEndY      = clampedY;
                    root.selecting        = true;
                }
                onReleased: event => {
                    if (!root.selecting || !overlayWindow.isActiveOutput)
                        return;
                    const finalX      = Math.max(0, Math.min(overlayWindow.width, Math.round(event.x)));
                    const finalY      = Math.max(0, Math.min(overlayWindow.height, Math.round(event.y)));
                    const regionLeft  = Math.round(Math.max(0, Math.min(root.startX, finalX)));
                    const regionTop   = Math.round(Math.max(0, Math.min(root.startY, finalY)));
                    const regionRight = Math.round(Math.min(overlayWindow.width, Math.max(root.startX, finalX)));
                    const regionBot   = Math.round(Math.min(overlayWindow.height, Math.max(root.startY, finalY)));
                    const regionW     = regionRight - regionLeft;
                    const regionH     = regionBot - regionTop;
                    const outputName  = root.activeOutputName;

                    root.resetSelection();
                    if (regionW < 5 || regionH < 5)
                        return;

                    root.regionSelected(outputName, regionLeft, regionTop, regionW, regionH);
                }
            }

            Item {
                id: focusCatcher

                anchors.fill: parent
                focus: root.active
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: {
                    root.resetSelection();
                    root.cancelled();
                }
            }
        }
    }
}
