pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Vast.Capture

import qs.Core.States

Scope {
    id: root

    required property ColorPickerController controller

    readonly property bool                  isOpen: internal.isOpen
    readonly property bool                  ready: internal.ready

    signal                                  cancelled
    signal                                  failed(string reason)

    function                                cancel(): void {
        if (!internal.isOpen)
            return;
        close();
        root.cancelled();
    }

    function                                checkAllBuffersReady(): void {
        if (!internal.isOpen || internal.ready || Quickshell.screens.length === 0)
            return;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (!internal.readyScreenMap[Quickshell.screens[i].name])
                return;
        }
        freezeWatchdog.stop();
        internal.ready = true;
    }

    function                                close(): void {
        freezeWatchdog.stop();
        root.controller.close();
        internal.reset();
    }

    function                                grabScreenFrame(screenObj: ShellScreen, viewObj: ScreencopyView): void {
        if (!internal.isOpen || !screenObj || !viewObj || !viewObj.hasContent)
            return;

        const name = screenObj.name;
        if (internal.grabStartedMap[name])
            return;

        const started           = internal.grabStartedMap;
        started[name]           = true;
        internal.grabStartedMap = started;

        const sessionToken      = internal.sessionToken;
        const targetSize        = viewObj.sourceSize.width > 0 && viewObj.sourceSize.height > 0 ? viewObj.sourceSize : Qt.size(Math.max(1, Math.round(screenObj.width)), Math.max(1, Math.round(screenObj.height)));

        viewObj.grabToImage(result => {
            if (!internal.isOpen || internal.sessionToken !== sessionToken)
                return;
            if (result)
                root.controller.registerScreenGrab(name, result, Math.round(screenObj.x), Math.round(screenObj.y), Math.round(screenObj.width), Math.round(screenObj.height));
            const readyMap          = internal.readyScreenMap;
            readyMap[name]          = true;
            internal.readyScreenMap = readyMap;
            root.checkAllBuffersReady();
        }, targetSize);
    }

    function                                handleKeyPress(key: int, modifiers: int): bool {
        const step = (modifiers & Qt.ShiftModifier) ? 10 : 1;
        switch (key) {
        case Qt.Key_Escape:
            cancel();
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            pick(false);
            return true;
        case Qt.Key_Tab:
            root.controller.cycleFormat(1);
            return true;
        case Qt.Key_Backtab:
            root.controller.cycleFormat(-1);
            return true;
        case Qt.Key_Left:
            root.controller.nudge(-step, 0);
            return true;
        case Qt.Key_Right:
            root.controller.nudge(step, 0);
            return true;
        case Qt.Key_Up:
            root.controller.nudge(0, -step);
            return true;
        case Qt.Key_Down:
            root.controller.nudge(0, step);
            return true;
        case Qt.Key_1:
            root.controller.setFormat(ColorPickerController.EFormat.Hex);
            return true;
        case Qt.Key_2:
            root.controller.setFormat(ColorPickerController.EFormat.Rgb);
            return true;
        case Qt.Key_3:
            root.controller.setFormat(ColorPickerController.EFormat.Hsl);
            return true;
        case Qt.Key_4:
            root.controller.setFormat(ColorPickerController.EFormat.Hsv);
            return true;
        case Qt.Key_5:
            root.controller.setFormat(ColorPickerController.EFormat.Oklch);
            return true;
        case Qt.Key_Plus:
        case Qt.Key_Equal:
            root.controller.zoomIn();
            return true;
        case Qt.Key_Minus:
            root.controller.zoomOut();
            return true;
        default:
            return false;
        }
    }

    function                                handlePointerPress(screenName: string, button: int, modifiers: int, localX: real, localY: real): void {
        if (button === Qt.RightButton) {
            cancel();
            return;
        }
        if (button === Qt.LeftButton) {
            root.controller.pointerMove(screenName, localX, localY);
            pick((modifiers & Qt.ShiftModifier) !== 0);
        }
    }

    function                                handleWheel(angleDeltaY: int): void {
        if (angleDeltaY > 0)
            root.controller.zoomIn();
        else if (angleDeltaY < 0)
            root.controller.zoomOut();
    }

    function                                open(formatOverride: string): void {
        if (internal.isOpen)
            return;
        if (Quickshell.screens.length === 0) {
            root.failed(qsTr("No screen found."));
            return;
        }

        internal.reset();
        internal.sessionToken += 1;
        root.controller.open(formatOverride || "");
        internal.isOpen = true;
        freezeWatchdog.restart();
    }

    function                                pick(keepOpen: bool): void {
        if (!internal.isOpen || !internal.ready || !root.controller.hasSample)
            return;
        if (!root.controller.pickCurrentColor())
            return;
        if (!keepOpen)
            close();
    }

    QtObject {
        id: internal

        property var  grabStartedMap: ({})
        property bool isOpen: false
        property bool ready: false
        property var  readyScreenMap: ({})
        property int  sessionToken: 0

        function      reset(): void {
            grabStartedMap = ({});
            isOpen         = false;
            ready          = false;
            readyScreenMap = ({});
        }
    }

    Binding {
        property: "isColorPickerOpen"
        target: GlobalStates
        value: internal.isOpen
    }

    Connections {

        function onScreensChanged(): void {
            if (internal.isOpen)
                root.checkAllBuffersReady();
        }

        target: Quickshell
    }

    // Releases the freeze barrier even if a sleeping/DPMS-off output never delivers a frame
    Timer {
        id: freezeWatchdog

        interval: 1000
        repeat: false
        onTriggered: {
            if (internal.isOpen && !internal.ready)
                internal.ready = true;
        }
    }
}
