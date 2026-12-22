pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Vast.Capture

import qs.Core.Configs
import qs.Core.States

import "../../../../Services/Capture/captureUtils.js" as Utils

Scope {
    id: root

    required property string screenshotDir

    readonly property bool   capturing: internal.capturing
    readonly property RegionSelectionController controller: selectionController
    readonly property bool   freezeReady: internal.freezeReady
    readonly property bool   isInteracting: selectionController.interactionMode !== RegionSelectionController.EInteractionMode.Idle
    readonly property bool   isOpen: internal.isOpen
    readonly property bool   ocrActive: ocrController.active
    readonly property OcrTextSelectionController ocrController: ocrTextController
    readonly property bool   ocrScanning: internal.ocrScanning
    readonly property string pendingAction: internal.pendingAction

    signal                   exported(string outputPath, string action)
    signal                   failed(string reason)
    signal                   ocrNoTextDetected
    signal                   ocrTextCopied(string text)

    function                 buildScreenDescriptors(): var {
        const list = [];
        for (let i = 0; i < Quickshell.screens.length; i++) {
            const screen = Quickshell.screens[i];
            list.push({
                name: screen.name,
                x: Math.round(screen.x),
                y: Math.round(screen.y),
                width: Math.round(screen.width),
                height: Math.round(screen.height),
                scale: Hyprland.monitorFor(screen)?.scale ?? 1.0
            });
        }
        return list;
    }

    function                 cancel(): void {
        close();
    }

    function                 checkAllFrozen(): void {
        if (!internal.isOpen || internal.freezeReady || Quickshell.screens.length === 0)
            return;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (!internal.frozenScreenMap[Quickshell.screens[i].name])
                return;
        }
        freezeWatchdog.stop();
        internal.freezeReady = true;
    }

    function                 clearSelection(): void {
        selectionController.clearSelection();
    }

    function                 close(): void {
        freezeWatchdog.stop();
        grabWatchdog.stop();
        if (internal.capturing)
            exporter.cancelBatch();
        ocrTextController.clear();
        internal.reset();
    }

    function                 confirmCapture(actionOverride: string): void {
        if (!internal.isOpen || !internal.freezeReady || internal.capturing || internal.ocrScanning || !selectionController.hasSelection)
            return;

        const resolvedAction = actionOverride && actionOverride.length > 0 ? actionOverride : (internal.pendingAction || "save+copy");
        const screenNames    = selectionController.intersectingScreenNames();
        if (screenNames.length === 0) {
            root.failed(qsTr("No screen intersects the selected region."));
            root.close();
            return;
        }

        const targets = [];
        for (let i = 0; i < screenNames.length; i++) {
            const entry = internal.screenViews[screenNames[i]];
            if (entry && entry.view && entry.view.hasContent)
                targets.push(entry);
        }

        if (targets.length === 0) {
            root.failed(qsTr("Frozen screen buffer is unavailable, please try again."));
            root.close();
            return;
        }

        selectionController.commitAndPersist();

        const isOcr = resolvedAction === "ocr";
        if (isOcr) {
            const configured            = Configs.captureScreenVideo.ocrLanguages;
            const languages             = configured && configured.length > 0 ? Array.from(configured) : ["eng"];
            internal.ocrSelectionX      = selectionController.selectionX;
            internal.ocrSelectionY      = selectionController.selectionY;
            internal.ocrSelectionWidth  = selectionController.selectionWidth;
            internal.ocrSelectionHeight = selectionController.selectionHeight;
            internal.ocrScanning        = true;
            ocrTextController.clear();
            exporter.beginOcrBatch(selectionController.selectionX, selectionController.selectionY, selectionController.selectionWidth, selectionController.selectionHeight, languages);
        } else {
            const outPath = resolvedAction === "copy" ? Utils.tempCapturePath("png") : Utils.screenshotPath(root.screenshotDir);
            exporter.beginBatch(selectionController.selectionX, selectionController.selectionY, selectionController.selectionWidth, selectionController.selectionHeight, outPath, resolvedAction);
        }

        internal.capturing        = true;
        internal.pendingGrabCount = targets.length;
        grabWatchdog.restart();

        for (let i = 0; i < targets.length; i++) {
            const entry      = targets[i];
            const view       = entry.view;
            const scr        = entry.screen;
            const targetSize = view.sourceSize.width > 0 && view.sourceSize.height > 0 ? view.sourceSize : Qt.size(Math.max(1, Math.round(scr.width)), Math.max(1, Math.round(scr.height)));

            view.grabToImage(result => {
                if (!internal.capturing)
                    return;
                if (result)
                    exporter.addGrabResult(result, Math.round(scr.x), Math.round(scr.y), Math.round(scr.width), Math.round(scr.height));
                internal.pendingGrabCount = Math.max(0, internal.pendingGrabCount - 1);
                if (internal.pendingGrabCount === 0) {
                    grabWatchdog.stop();
                    internal.capturing = false;
                    if (!isOcr)
                        root.close();
                    exporter.finalizeBatch();
                }
            }, targetSize);
        }
    }

    function                 copyOcrSelection(): void {
        if (!ocrTextController.active)
            return;
        const text = ocrTextController.hasSelection ? ocrTextController.selectedText : ocrTextController.allText;
        root.close();
        if (text && text.trim().length > 0)
            root.ocrTextCopied(text);
    }

    function                 exitOcrMode(): void {
        internal.ocrScanning = false;
        ocrTextController.clear();
    }

    function                 handleDoubleClick(button: int, localX: real, localY: real, offsetX: int, offsetY: int): void {
        if (button !== Qt.LeftButton || !selectionController.hasSelection || ocrTextController.active || internal.ocrScanning)
            return;
        const vx = Math.round(localX) + offsetX;
        const vy = Math.round(localY) + offsetY;
        if (selectionController.hitTest(vx, vy) === RegionSelectionController.EResizeHandle.Move)
            root.confirmCapture(internal.pendingAction);
    }

    function                 handleOcrDoubleClick(localX: real, localY: real, offsetX: int, offsetY: int): void {
        ocrTextController.doubleClick(Math.round(localX) + offsetX, Math.round(localY) + offsetY);
    }

    function                 handleOcrPointerLeave(): void {
        ocrTextController.pointerLeave();
    }

    function                 handleOcrPointerMove(localX: real, localY: real, offsetX: int, offsetY: int): bool {
        const vx = Math.round(localX) + offsetX;
        const vy = Math.round(localY) + offsetY;
        ocrTextController.pointerMove(vx, vy);
        return ocrTextController.isPointOverWord(vx, vy);
    }

    function                 handleOcrPointerPress(button: int, localX: real, localY: real, offsetX: int, offsetY: int): void {
        if (button !== Qt.LeftButton)
            return;
        ocrTextController.pointerPress(Math.round(localX) + offsetX, Math.round(localY) + offsetY);
    }

    function                 handleOcrPointerRelease(button: int, localX: real, localY: real, offsetX: int, offsetY: int): void {
        if (button !== Qt.LeftButton)
            return;
        ocrTextController.pointerRelease(Math.round(localX) + offsetX, Math.round(localY) + offsetY);
    }

    function                 handlePointerLeave(): void {
        selectionController.pointerLeave();
    }

    function                 handlePointerMove(localX: real, localY: real, offsetX: int, offsetY: int): void {
        const vx = Math.round(localX) + offsetX;
        const vy = Math.round(localY) + offsetY;
        if (root.isInteracting) {
            internal.pendingMoveX     = vx;
            internal.pendingMoveY     = vy;
            internal.pendingMoveDirty = true;
        } else {
            selectionController.pointerMove(vx, vy);
        }
    }

    function                 handlePointerPress(button: int, localX: real, localY: real, offsetX: int, offsetY: int): void {
        if (button === Qt.RightButton) {
            root.cancel();
            return;
        }
        selectionController.pointerPress(Math.round(localX) + offsetX, Math.round(localY) + offsetY);
    }

    function                 handlePointerRelease(button: int, localX: real, localY: real, offsetX: int, offsetY: int): void {
        if (button !== Qt.LeftButton)
            return;
        internal.pendingMoveDirty = false;
        selectionController.pointerRelease(Math.round(localX) + offsetX, Math.round(localY) + offsetY);
    }

    function                 localSelectionRectFor(offsetX: int, offsetY: int, screenWidth: real, screenHeight: real): rect {
        // Touch reactive selection properties so QML bindings re-evaluate on any change
        void selectionController.hasSelection;
        void selectionController.selectionX;
        void selectionController.selectionY;
        void selectionController.selectionWidth;
        void selectionController.selectionHeight;
        return selectionController.screenLocalRect(offsetX, offsetY, Math.round(screenWidth), Math.round(screenHeight));
    }

    function                 nudge(dx: int, dy: int): void {
        selectionController.nudge(dx, dy);
    }

    function                 ocrWordsFor(offsetX: int, offsetY: int, screenWidth: real, screenHeight: real): var {
        void ocrTextController.active;
        void ocrTextController.revision;
        return ocrTextController.wordsForScreen(offsetX, offsetY, Math.round(screenWidth), Math.round(screenHeight));
    }

    function                 open(action: string): void {
        if (internal.isOpen)
            return;
        if (Quickshell.screens.length === 0) {
            root.failed(qsTr("No screen found."));
            return;
        }

        internal.reset();
        internal.pendingAction = action || "save+copy";
        selectionController.open(root.buildScreenDescriptors());
        internal.isOpen = true;
        freezeWatchdog.restart();
    }

    function                 registerScreenView(screenName: string, screenObj: ShellScreen, viewObj: ScreencopyView): void {
        const map            = internal.screenViews;
        map[screenName]      = {
            screen: screenObj,
            view: viewObj
        };
        internal.screenViews = map;
    }

    function                 reportScreenFrame(screenName: string, sourceSize: size, logicalWidth: real, logicalHeight: real, markFrozen: bool): void {
        if (!internal.isOpen)
            return;
        if (sourceSize.width > 0 && sourceSize.height > 0 && logicalWidth > 0 && logicalHeight > 0)
            selectionController.updateScreenMetrics(screenName, sourceSize.width, sourceSize.height, Math.round(logicalWidth), Math.round(logicalHeight));
        if (markFrozen) {
            const map                = internal.frozenScreenMap;
            map[screenName]          = true;
            internal.frozenScreenMap = map;
            root.checkAllFrozen();
        }
    }

    function                 selectAllOcrText(): void {
        ocrTextController.selectAll();
    }

    function                 unregisterScreenView(screenName: string): void {
        if (!internal.screenViews[screenName])
            return;
        const map = internal.screenViews;
        delete map[screenName];
        internal.screenViews = map;
    }

    QtObject {
        id: internal

        property bool   capturing: false
        property bool   freezeReady: false
        property var    frozenScreenMap: ({})
        property bool   isOpen: false
        property bool   ocrScanning: false
        property int    ocrSelectionHeight: 0
        property int    ocrSelectionWidth: 0
        property int    ocrSelectionX: 0
        property int    ocrSelectionY: 0
        property string pendingAction: "save+copy"
        property int    pendingGrabCount: 0
        property bool   pendingMoveDirty: false
        property int    pendingMoveX: 0
        property int    pendingMoveY: 0
        property var    screenViews: ({})

        function        reset(): void {
            capturing          = false;
            freezeReady        = false;
            frozenScreenMap    = ({});
            isOpen             = false;
            ocrScanning        = false;
            ocrSelectionHeight = 0;
            ocrSelectionWidth  = 0;
            ocrSelectionX      = 0;
            ocrSelectionY      = 0;
            pendingGrabCount   = 0;
            pendingMoveDirty   = false;
            screenViews        = ({});
        }
    }

    RegionSelectionController {
        id: selectionController
    }

    OcrTextSelectionController {
        id: ocrTextController
    }

    RegionCaptureExporter {
        id: exporter

        onExported: (outputPath, action) => root.exported(outputPath, action)
        onFailed: reason => {
            internal.ocrScanning = false;
            root.failed(reason);
        }
        onOcrCompleted: (text, words) => {
            if (!internal.isOpen || !internal.ocrScanning)
                return;
            internal.ocrScanning = false;
            if ((!words || words.length === 0) && (!text || text.trim().length === 0)) {
                root.ocrNoTextDetected();
                return;
            }
            ocrTextController.loadWords(words, internal.ocrSelectionX, internal.ocrSelectionY, internal.ocrSelectionWidth, internal.ocrSelectionHeight, text);
        }
    }

    Binding {
        property: "isScreenshotSelectionOpen"
        target: GlobalStates
        value: internal.isOpen
    }

    Connections {

        function onScreensChanged(): void {
            if (!internal.isOpen)
                return;
            selectionController.setScreens(root.buildScreenDescriptors());
            root.checkAllFrozen();
        }

        target: Quickshell
    }

    // Releases the Phase 1 freeze barrier even if a sleeping/DPMS-off output fails to deliver a frame
    Timer {
        id: freezeWatchdog

        interval: 1000
        repeat: false
        onTriggered: {
            if (internal.isOpen && !internal.freezeReady)
                internal.freezeReady = true;
        }
    }

    Timer {
        id: grabWatchdog

        interval: 4000
        repeat: false
        onTriggered: {
            if (!internal.capturing)
                return;
            root.close();
            root.failed(qsTr("Capture timed out, please try again."));
        }
    }

    FrameAnimation {
        id: dragSync

        running: internal.isOpen && root.isInteracting
        onTriggered: {
            if (!internal.pendingMoveDirty)
                return;
            internal.pendingMoveDirty = false;
            selectionController.pointerMove(internal.pendingMoveX, internal.pendingMoveY);
        }
    }
}
