pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.Core.States
import qs.Core.Utils
import qs.Services.Theme

Scope {
    id: root

    property real   endX: 0
    property real   endY: 0
    property string frozenImageUrl: ""
    property string mode: "single"
    property real   pendingEndX: 0
    property real   pendingEndY: 0
    property bool   selecting: false
    property real   startX: 0
    property real   startY: 0
    property var    virtualScreens: []

    signal          cancelled
    signal          geometrySelected(string geometry)

    function        close() {
        mode                         = "single";
        frozenImageUrl               = "";
        selecting                    = false;
        GlobalStates.isSelectionOpen = false;
    }

    function        open() {
        startX                       = 0;
        startY                       = 0;
        endX                         = 0;
        endY                         = 0;
        pendingEndX                  = 0;
        pendingEndY                  = 0;
        selecting                    = false;
        GlobalStates.isSelectionOpen = true;
    }

    function        openCrossMonitor(frozenUrl) {
        mode           = "cross-monitor";
        frozenImageUrl = frozenUrl;
        open();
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
        model: GlobalStates.isSelectionOpen ? Quickshell.screens : []
        delegate: PanelWindow {
            id: window

            required property ShellScreen modelData

            readonly property bool        hasSelectionOnScreen: root.selecting && localRight > localLeft && localBottom > localTop
            readonly property real        localBottom: Math.min(height, Math.max(root.startY, root.endY) - offsetY)
            readonly property real        localLeft: Math.max(0, Math.min(root.startX, root.endX) - offsetX)
            readonly property real        localRight: Math.min(width, Math.max(root.startX, root.endX) - offsetX)
            readonly property real        localTop: Math.max(0, Math.min(root.startY, root.endY) - offsetY)
            readonly property real        offsetX: modelData.x
            readonly property real        offsetY: modelData.y

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: LayerNamespaces.screenshotOverlay
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            screen: modelData

            anchors {
                bottom: true
                left: true
                right: true
                top: true
            }

            Image {
                anchors.fill: parent
                cache: false
                fillMode: Image.PreserveAspectCrop
                source: root.mode === "cross-monitor" ? root.frozenImageUrl : ""
                visible: root.mode === "cross-monitor" && root.frozenImageUrl !== ""
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.5)
            }

            Rectangle {
                border.color: ColorsService.m3Colors.m3OnSurface
                border.width: 2
                color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.2)
                height: window.hasSelectionOnScreen ? window.localBottom - window.localTop : 0
                visible: window.hasSelectionOnScreen
                width: window.hasSelectionOnScreen ? window.localRight - window.localLeft : 0
                x: window.hasSelectionOnScreen ? window.localLeft : 0
                y: window.hasSelectionOnScreen ? window.localTop : 0
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPositionChanged: e => {
                    if (root.selecting) {
                        root.pendingEndX = Math.round(e.x + window.offsetX);
                        root.pendingEndY = Math.round(e.y + window.offsetY);
                    }
                }
                onPressed: e => {
                    const pressX     = Math.round(e.x + window.offsetX);
                    const pressY     = Math.round(e.y + window.offsetY);
                    root.startX      = pressX;
                    root.startY      = pressY;
                    root.endX        = pressX;
                    root.endY        = pressY;
                    root.pendingEndX = pressX;
                    root.pendingEndY = pressY;
                    root.selecting   = true;
                }
                onReleased: e => {
                    if (!root.selecting)
                        return;
                    root.selecting = false;
                    const releaseX = Math.round(e.x + window.offsetX);
                    const releaseY = Math.round(e.y + window.offsetY);
                    root.endX      = releaseX;
                    root.endY      = releaseY;
                    root.close();

                    const x = Math.min(root.startX, releaseX);
                    const y = Math.min(root.startY, releaseY);
                    const w = Math.abs(releaseX - root.startX);
                    const h = Math.abs(releaseY - root.startY);

                    if (w < 5 || h < 5) {
                        root.cancelled();
                        return;
                    }
                    root.geometrySelected(`${Math.round(w)}x${Math.round(h)}+${Math.round(x)}+${Math.round(y)}`);
                }
            }

            Item {
                id: focusCatcher

                anchors.fill: parent
                focus: GlobalStates.isSelectionOpen
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: {
                    root.close();
                    root.cancelled();
                }
            }
        }
    }
}
