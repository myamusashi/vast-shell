pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Vast.Capture

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Scope {
    id: root

    required property string screenshotDir

    readonly property bool   isOpen: session.isOpen

    signal                   exported(string outputPath, string action)
    signal                   failed(string reason)

    function                 open(action: string): void {
        session.open(action);
    }

    RegionSelectionSession {
        id: session

        screenshotDir: root.screenshotDir
        onExported: (outputPath, action) => root.exported(outputPath, action)
        onFailed: reason => root.failed(reason)
    }

    Variants {
        id: overlayVariants

        model: session.isOpen ? Quickshell.screens : []
        delegate: PanelWindow {
            id: selectionWindow

            required property ShellScreen modelData

            readonly property point       badgePosition: hasSelectionOnScreen ? ctrl.computeBadgePosition(localSelectionRect, Qt.size(width, height), Qt.size(dimensionBadge.implicitWidth, dimensionBadge.implicitHeight)) : Qt.point(0, 0)
            readonly property RegionSelectionController ctrl: session.controller
            readonly property bool        cursorOnThisScreen: ctrl.hasCursor && localCursorX >= 0 && localCursorX < width && localCursorY >= 0 && localCursorY < height
            readonly property bool        hasSelectionOnScreen: localSelectionRect.width > 0 && localSelectionRect.height > 0
            readonly property bool        isAnchorScreen: ctrl.toolbarAnchorScreen === modelData.name
            readonly property int         localCursorX: ctrl.cursorX - offsetX
            readonly property int         localCursorY: ctrl.cursorY - offsetY
            readonly property rect        localSelectionRect: session.localSelectionRectFor(offsetX, offsetY, width, height)
            readonly property var         loupeGeometry: ctrl.computeLoupeGeometry(localCursorX, localCursorY, Math.round(width), Math.round(height), cursorLoupe.totalWidth, cursorLoupe.viewportSize, cursorLoupe.totalHeight, cursorLoupe.zoomFactor)
            readonly property int         offsetX: Math.round(modelData.x)
            readonly property int         offsetY: Math.round(modelData.y)
            readonly property bool        showLoupe: session.freezeReady && !session.capturing && cursorOnThisScreen && !actionToolbar.hovered && frozenView.hasContent && ctrl.interactionMode !== RegionSelectionController.EInteractionMode.Moving
            readonly property point       toolbarPosition: hasSelectionOnScreen ? ctrl.computeToolbarPosition(localSelectionRect, Qt.size(width, height), Qt.size(actionToolbar.implicitWidth, actionToolbar.implicitHeight), Qt.rect(badgePosition.x, badgePosition.y, dimensionBadge.implicitWidth, dimensionBadge.implicitHeight)) : Qt.point(0, 0)

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: LayerNamespaces.screenshotOverlay
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            screen: modelData
            visible: true
            Component.onCompleted: session.registerScreenView(modelData.name, modelData, frozenView)
            Component.onDestruction: session.unregisterScreenView(modelData.name)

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
                captureSource: selectionWindow.modelData
                live: false
                paintCursor: false
                onHasContentChanged: {
                    if (hasContent)
                        session.reportScreenFrame(selectionWindow.modelData.name, sourceSize, selectionWindow.width, selectionWindow.height, true);
                }
                onSourceSizeChanged: {
                    if (hasContent)
                        session.reportScreenFrame(selectionWindow.modelData.name, sourceSize, selectionWindow.width, selectionWindow.height, false);
                }
            }

            // Phase 2: All overlay UI sits in a sibling above frozenView and stays hidden until freezeReady
            Item {
                id: overlayUiLayer

                anchors.fill: parent
                visible: session.freezeReady

                SelectionDimMask {
                    anchors.fill: parent
                    hasSelection: selectionWindow.hasSelectionOnScreen
                    localRect: selectionWindow.localSelectionRect
                }

                SelectionBoxChrome {
                    activeHandle: selectionWindow.ctrl.activeHandle
                    clipBottom: selectionWindow.ctrl.selectionY + selectionWindow.ctrl.selectionHeight > selectionWindow.offsetY + selectionWindow.height
                    clipLeft: selectionWindow.ctrl.selectionX < selectionWindow.offsetX
                    clipRight: selectionWindow.ctrl.selectionX + selectionWindow.ctrl.selectionWidth > selectionWindow.offsetX + selectionWindow.width
                    clipTop: selectionWindow.ctrl.selectionY < selectionWindow.offsetY
                    hoveredHandle: selectionWindow.ctrl.hoveredHandle
                    isActiveDrag: session.isInteracting
                    localRect: selectionWindow.localSelectionRect
                    visible: selectionWindow.hasSelectionOnScreen
                }

                MouseArea {
                    id: canvasMouse

                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    anchors.fill: parent
                    cursorShape: selectionWindow.ctrl.cursorShape
                    hoverEnabled: true
                    onDoubleClicked: event => session.handleDoubleClick(event.button, event.x, event.y, selectionWindow.offsetX, selectionWindow.offsetY)
                    onExited: session.handlePointerLeave()
                    onPositionChanged: event => session.handlePointerMove(event.x, event.y, selectionWindow.offsetX, selectionWindow.offsetY)
                    onPressed: event => session.handlePointerPress(event.button, event.x, event.y, selectionWindow.offsetX, selectionWindow.offsetY)
                    onReleased: event => session.handlePointerRelease(event.button, event.x, event.y, selectionWindow.offsetX, selectionWindow.offsetY)
                }

                StyledRect {
                    id: emptyHintPill

                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: parent.top
                        topMargin: Appearance.margin.large
                    }

                    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.65)
                    border.width: 1
                    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.92)
                    implicitHeight: emptyHintText.implicitHeight + Appearance.padding.small * 2
                    implicitWidth: emptyHintText.implicitWidth + Appearance.padding.large * 2
                    radius: Appearance.rounding.full
                    visible: !selectionWindow.ctrl.hasSelection && !session.isInteracting

                    StyledText {
                        id: emptyHintText

                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.Medium
                        text: qsTr("Drag to select a region • Esc or Right-click to cancel")
                    }
                }

                SelectionDimensionBadge {
                    id: dimensionBadge

                    outputHeight: selectionWindow.ctrl.outputPixelHeight
                    outputWidth: selectionWindow.ctrl.outputPixelWidth
                    visible: selectionWindow.hasSelectionOnScreen && selectionWindow.isAnchorScreen
                    x: selectionWindow.badgePosition.x
                    y: selectionWindow.badgePosition.y
                }

                SelectionActionToolbar {
                    id: actionToolbar

                    pendingAction: session.pendingAction
                    visible: selectionWindow.hasSelectionOnScreen && selectionWindow.isAnchorScreen && !session.isInteracting && !session.capturing
                    x: selectionWindow.toolbarPosition.x
                    y: selectionWindow.toolbarPosition.y
                    onCancelled: session.cancel()
                    onConfirmed: chosenAction => session.confirmCapture(chosenAction)
                    onResetRequested: session.clearSelection()
                }

                CursorMagnifierLoupe {
                    id: cursorLoupe

                    active: selectionWindow.showLoupe
                    frozenSource: frozenView
                    localCursorX: selectionWindow.localCursorX
                    localCursorY: selectionWindow.localCursorY
                    loupeGeometry: selectionWindow.loupeGeometry
                    outputHeight: selectionWindow.ctrl.outputPixelHeight
                    outputWidth: selectionWindow.ctrl.outputPixelWidth
                    showDimensions: selectionWindow.ctrl.hasSelection && session.isInteracting
                    virtualCursorX: selectionWindow.ctrl.cursorX
                    virtualCursorY: selectionWindow.ctrl.cursorY
                }

                Item {
                    id: focusCatcher

                    anchors.fill: parent
                    focus: session.isOpen
                    Component.onCompleted: forceActiveFocus()
                    Keys.onDownPressed: event => session.nudge(0, (event.modifiers & Qt.ShiftModifier) ? 10 : 1)
                    Keys.onEnterPressed: session.confirmCapture(session.pendingAction)
                    Keys.onEscapePressed: session.cancel()
                    Keys.onLeftPressed: event => session.nudge((event.modifiers & Qt.ShiftModifier) ? -10 : -1, 0)
                    Keys.onReturnPressed: session.confirmCapture(session.pendingAction)
                    Keys.onRightPressed: event => session.nudge((event.modifiers & Qt.ShiftModifier) ? 10 : 1, 0)
                    Keys.onSpacePressed: session.confirmCapture(session.pendingAction)
                    Keys.onUpPressed: event => session.nudge(0, (event.modifiers & Qt.ShiftModifier) ? -10 : -1)
                }
            }
        }
    }
}
