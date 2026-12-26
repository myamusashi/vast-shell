pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Vast.Capture

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Capture
import qs.Services.Theme

Scope {
    id: root

    required property ColorPickerController controller

    readonly property bool                  isOpen: session.isOpen

    signal                                  cancelled
    signal                                  failed(string reason)

    function                                close(): void {
        session.close();
    }

    function                                open(formatOverride: string): void {
        session.open(formatOverride);
    }

    ColorPickerSession {
        id: session

        controller: root.controller
        onCancelled: root.cancelled()
        onFailed: reason => root.failed(reason)
    }

    Variants {
        id: overlayVariants

        model: session.isOpen ? Quickshell.screens : []
        delegate: PanelWindow {
            id: pickerWindow

            required property ShellScreen modelData

            readonly property bool        cursorOnThisScreen: root.controller.hasSample && root.controller.activeScreenName === modelData.name
            readonly property point       loupePosition: cursorOnThisScreen ? root.controller.computeLoupePosition(root.controller.localCursorX, root.controller.localCursorY, Math.round(width), Math.round(height), Math.round(cursorLoupe.implicitWidth), Math.round(cursorLoupe.implicitHeight)) : Qt.point(12, 12)

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: LayerNamespaces.colorPicker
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

            // Phase 1: Native 1:1 per-monitor frozen frame with zero children so grabToImage is completely clean
            ScreencopyView {
                id: frozenView

                anchors.fill: parent
                captureSource: pickerWindow.modelData
                live: false
                paintCursor: false
                onHasContentChanged: {
                    if (hasContent)
                        session.grabScreenFrame(pickerWindow.modelData, frozenView);
                }
            }

            // Phase 2: Interactive overlay shown once screen buffers are captured
            Item {
                id: overlayLayer

                anchors.fill: parent
                visible: session.ready
                onVisibleChanged: {
                    if (visible && pickerMouse.containsMouse)
                        root.controller.pointerMove(pickerWindow.modelData.name, pickerMouse.mouseX, pickerMouse.mouseY);
                }

                MouseArea {
                    id: pickerMouse

                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    anchors.fill: parent
                    cursorShape: Qt.CrossCursor
                    hoverEnabled: true
                    onEntered: root.controller.pointerMove(pickerWindow.modelData.name, mouseX, mouseY)
                    onExited: root.controller.pointerLeave(pickerWindow.modelData.name)
                    onPositionChanged: event => root.controller.pointerMove(pickerWindow.modelData.name, event.x, event.y)
                    onPressed: event => session.handlePointerPress(pickerWindow.modelData.name, event.button, event.modifiers, event.x, event.y)
                    onWheel: event => {
                        session.handleWheel(event.angleDelta.y);
                        event.accepted = true;
                    }
                }

                StyledRect {
                    id: hintPill

                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: parent.top
                        topMargin: Appearance.margin.large
                    }

                    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.65)
                    border.width: 1
                    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.92)
                    implicitHeight: hintText.implicitHeight + Appearance.padding.small * 2
                    implicitWidth: hintText.implicitWidth + Appearance.padding.large * 2
                    radius: Appearance.rounding.full

                    StyledText {
                        id: hintText

                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.Medium
                        text: qsTr("Click pick • Shift+Click keep open • Scroll zoom • Tab format (%1) • Arrows nudge • Esc cancel").arg(root.controller.formatLabel)
                    }
                }

                ColorPickerLoupe {
                    id: cursorLoupe

                    active: session.ready && pickerWindow.cursorOnThisScreen
                    controller: root.controller
                    loupePosition: pickerWindow.loupePosition
                }

                Item {
                    id: focusCatcher

                    anchors.fill: parent
                    focus: session.isOpen
                    Component.onCompleted: forceActiveFocus()
                    Keys.onPressed: event => {
                        event.accepted = session.handleKeyPress(event.key, event.modifiers);
                    }
                }
            }
        }
    }
}
