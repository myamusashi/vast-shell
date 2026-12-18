pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Core.States
import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Base
import qs.Services.Capture
import qs.Services.Hyprland
import qs.Services.Theme

import "../../../Services/Capture/captureUtils.js" as Utils

Scope {
    id: root

    required property string screenshotDir

    property var             captureDoneCallback: null
    property var             capturedSlices: []
    property bool            isMultiCapturing: false
    property string          multiCaptureAction: "save+copy"
    property int             multiCaptureHeight: 0
    property real            multiCaptureScale: 1
    property var             multiCaptureSlices: []
    property int             multiCaptureWidth: 0
    property string          pendingAction: "save+copy"
    property int             pendingCaptureCount: 0
    property string          pendingSelectionAction: "save+copy"
    property real            pendingSelectionEndX: 0
    property real            pendingSelectionEndY: 0
    property string          pendingWindowAction: "save+copy"
    property bool            selectionDragging: false
    property real            selectionEndX: 0
    property real            selectionEndY: 0
    property bool            selectionOpen: false
    property real            selectionStartX: 0
    property real            selectionStartY: 0
    property bool            windowPickerOpen: false

    signal                   notify(string summary, string body, string urgency, string icon, string app, var actions)

    function                 beginMultiCapture(slices, logicalWidth, logicalHeight, action, callback) {
        if (!slices || slices.length === 0 || logicalWidth <= 0 || logicalHeight <= 0) {
            if (callback)
                callback("");
            else
                root.notify("Screenshot Failed", "No screens found.", "critical", "dialog-error", "Screenshot");
            return;
        }

        let maxScale = 1;
        for (let i = 0; i < slices.length; i++) {
            const monitorScale = Hyprland.monitorFor(slices[i].screen)?.scale ?? 1;
            if (monitorScale > maxScale)
                maxScale = monitorScale;
        }

        root.capturedSlices      = [];
        root.captureDoneCallback = callback || null;
        root.multiCaptureAction  = action || "save+copy";
        root.multiCaptureScale   = maxScale;
        root.multiCaptureWidth   = Math.max(1, Math.round(logicalWidth * maxScale));
        root.multiCaptureHeight  = Math.max(1, Math.round(logicalHeight * maxScale));
        root.multiCaptureSlices  = slices;
        root.pendingCaptureCount = slices.length;
        root.isMultiCapturing    = true;
        multiCaptureWatchdog.restart();
    }

    function                 captureSelectedRegion() {
        const selectionRect = {
            x: Math.min(root.selectionStartX, root.selectionEndX),
            y: Math.min(root.selectionStartY, root.selectionEndY),
            width: Math.abs(root.selectionEndX - root.selectionStartX),
            height: Math.abs(root.selectionEndY - root.selectionStartY)
        };
        const slices        = Utils.buildSelectionSlices(Quickshell.screens, selectionRect);
        const action        = root.pendingSelectionAction || "save+copy";
        root.selectionOpen  = false;

        if (slices.length === 0) {
            root.notify("Screenshot Failed", "No screen found.", "critical", "dialog-error", "Screenshot");
            return;
        }

        delayTimer.interval  = 100;
        delayTimer.pendingFn = () => {
            if (slices.length === 1) {
                const slice                  = slices[0];
                root.pendingAction           = action;
                captureLoader.targetToplevel = null;
                captureLoader.targetScreen   = slice.screen;
                captureLoader.targetX        = 0;
                captureLoader.targetY        = 0;
                captureLoader.targetWidth    = slice.screen.width;
                captureLoader.targetHeight   = slice.screen.height;
                captureLoader.cropRect       = Qt.rect(slice.localX, slice.localY, slice.localWidth, slice.localHeight);
                captureLoader.active         = true;
                return;
            }
            root.beginMultiCapture(slices, selectionRect.width, selectionRect.height, action, null);
        };
        delayTimer.running   = true;
    }

    function                 copyToClipboard(img) {
        saver.copyFile(img);
    }

    function                 finishMultiCapture() {
        multiCaptureWatchdog.stop();
        const slices             = root.capturedSlices;
        const width              = root.multiCaptureWidth;
        const height             = root.multiCaptureHeight;
        const action             = root.multiCaptureAction;
        const callback           = root.captureDoneCallback;

        root.capturedSlices      = [];
        root.multiCaptureSlices  = [];
        root.captureDoneCallback = null;
        root.isMultiCapturing    = false;

        if (slices.length === 0) {
            if (callback)
                callback("");
            else
                root.notify("Screenshot Failed", "No screens captured.", "critical", "dialog-error", "Screenshot");
            return;
        }

        const customPath = callback ? Utils.tempCapturePath("png") : "";
        saver.compositeAndSave(slices, width, height, action, customPath, callback);
    }

    function                 freezeAllScreens(callback) {
        const result = Utils.buildAllOutputSlices(Quickshell.screens);
        root.beginMultiCapture(result.slices, result.bounds.width, result.bounds.height, "", callback);
    }

    function                 getMonitors(callback) {
        const names = Quickshell.screens.map(s => s.name);
        callback(names);
    }

    function                 notifySaved(path): void {
        notify("Screenshot Saved", path, "normal", path, "Screenshot", [
            {
                "id": "open",
                "label": qsTr("Open Image")
            },
            {
                "id": "folder",
                "label": qsTr("Show in Folder")
            }
        ]);
    }

    function                 screenshotAllOutputs(action) {
        delayTimer.running   = false;
        delayTimer.pendingFn = null;
        const resolvedAction = action || "save+copy";

        if (Quickshell.screens.length === 0) {
            root.notify("Screenshot Failed", "No screen found.", "critical", "dialog-error", "Screenshot");
            return;
        }

        if (Quickshell.screens.length === 1) {
            root.screenshotOutput(Quickshell.screens[0].name, resolvedAction);
            return;
        }

        delayTimer.interval  = 500;
        delayTimer.pendingFn = () => {
            const result = Utils.buildAllOutputSlices(Quickshell.screens);
            root.beginMultiCapture(result.slices, result.bounds.width, result.bounds.height, resolvedAction, null);
        };
        delayTimer.running   = true;
    }

    function                 screenshotOutput(target, action) {
        delayTimer.running   = false;
        delayTimer.pendingFn = null;
        root.pendingAction   = action || "save+copy";
        const screen         = Quickshell.screens.find(s => s.name === target) ?? Quickshell.screens[0];
        if (!screen) {
            root.notify("Screenshot Failed", "No screen found.", "critical", "dialog-error", "Screenshot");
            return;
        }
        captureLoader.targetToplevel = null;
        captureLoader.targetScreen   = screen;
        captureLoader.targetX        = 0;
        captureLoader.targetY        = 0;
        captureLoader.targetWidth    = screen.width;
        captureLoader.targetHeight   = screen.height;
        captureLoader.cropRect       = Qt.rect(0, 0, 0, 0);
        delayTimer.interval          = 500;
        delayTimer.pendingFn         = () => {
            captureLoader.active = true;
        };
        delayTimer.running           = true;
    }

    function                 screenshotSelection(action) {
        if (GlobalStates.isSelectionOpen || root.selectionOpen)
            return;
        delayTimer.running   = false;
        delayTimer.pendingFn = null;

        if (Quickshell.screens.length === 0) {
            root.notify("Screenshot Failed", "No screen found.", "critical", "dialog-error", "Screenshot");
            return;
        }

        root.pendingSelectionAction = action || "save+copy";
        root.selectionStartX        = 0;
        root.selectionStartY        = 0;
        root.selectionEndX          = 0;
        root.selectionEndY          = 0;
        root.pendingSelectionEndX   = 0;
        root.pendingSelectionEndY   = 0;
        root.selectionDragging      = false;
        root.selectionOpen          = true;
    }

    function                 screenshotWindow(action) {
        root.pendingWindowAction = action || "save+copy";
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        Hyprland.refreshMonitors();
        root.windowPickerOpen = true;
    }

    CaptureSaver {
        id: saver

        screenshotDir: root.screenshotDir
        onFailed: reason => root.notify("Screenshot Failed", reason, "critical", "dialog-error", "Screenshot")
        onSaved: path => root.notifySaved(path)
    }

    LazyLoader {
        id: captureLoader

        property rect        cropRect: Qt.rect(0, 0, 0, 0)
        property int         targetHeight: 1
        property ShellScreen targetScreen: null
        property Toplevel    targetToplevel: null
        property int         targetWidth: 1
        property int         targetX: 0
        property int         targetY: 0

        activeAsync: false
        component: PanelWindow {
            id: captureWindow

            property bool done: false
            property int  grabRetries: 0

            function      doGrab() {
                if (captureWindow.width <= 0 || captureWindow.height <= 0 || cropViewport.width <= 0 || cropViewport.height <= 0) {
                    if (captureWindow.grabRetries < 20) {
                        captureWindow.grabRetries++;
                        grabRetryTimer.restart();
                    } else {
                        captureWatchdog.stop();
                        root.notify("Screenshot Failed", "Capture timed out, please try again.", "critical", "dialog-error", "Screenshot");
                        captureLoader.active = false;
                    }
                    return;
                }

                const scaleX   = screencopyView.sourceSize.width > 0 ? screencopyView.sourceSize.width / captureWindow.width : 1;
                const scaleY   = screencopyView.sourceSize.height > 0 ? screencopyView.sourceSize.height / captureWindow.height : 1;
                const grabSize = Qt.size(Math.max(1, Math.round(cropViewport.width * scaleX)), Math.max(1, Math.round(cropViewport.height * scaleY)));

                cropViewport.grabToImage(result => {
                    captureWatchdog.stop();
                    if (!captureLoader.active)
                        return;
                    const action         = root.pendingAction || "save+copy";
                    captureLoader.active = false;
                    saver.saveResult(result, action);
                }, grabSize);
            }

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: LayerNamespaces.screenshotOverlay
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            implicitHeight: captureLoader.targetHeight
            implicitWidth: captureLoader.targetWidth
            mask: Region {}
            screen: captureLoader.targetScreen
            visible: true

            anchors {
                bottom: captureLoader.targetToplevel === null
                left: true
                right: captureLoader.targetToplevel === null
                top: true
            }

            margins { // qmllint disable
                left: captureLoader.targetToplevel !== null ? Math.max(0, captureLoader.targetX) : 0
                top: captureLoader.targetToplevel !== null ? Math.max(0, captureLoader.targetY) : 0
            }

            Timer {
                id: grabRetryTimer

                interval: 50
                repeat: false
                onTriggered: captureWindow.doGrab()
            }

            Timer {
                id: captureWatchdog

                interval: 4000
                repeat: false
                running: true
                onTriggered: {
                    if (!captureLoader.active)
                        return;
                    captureWindow.done   = true;
                    captureLoader.active = false;
                    root.notify("Screenshot Failed", "Capture timed out, please try again.", "critical", "dialog-error", "Screenshot");
                }
            }

            Item {
                id: cropViewport

                readonly property bool hasCrop: captureLoader.cropRect.width > 0 && captureLoader.cropRect.height > 0

                clip: true
                height: hasCrop ? captureLoader.cropRect.height : captureWindow.height
                width: hasCrop ? captureLoader.cropRect.width : captureWindow.width
                x: hasCrop ? captureLoader.cropRect.x : 0
                y: hasCrop ? captureLoader.cropRect.y : 0

                ScreencopyView {
                    id: screencopyView

                    captureSource: captureLoader.targetToplevel ?? captureLoader.targetScreen
                    height: captureWindow.height
                    live: false
                    paintCursor: false
                    width: captureWindow.width
                    x: -cropViewport.x
                    y: -cropViewport.y
                    onHasContentChanged: {
                        if (!hasContent || captureWindow.done)
                            return;
                        captureWindow.done = true;
                        captureWindow.doGrab();
                    }
                }
            }
        }
        onActiveChanged: {
            if (active && item) {
                item.done        = false;
                item.grabRetries = 0;
            }
            if (!active) {
                targetToplevel = null;
                cropRect       = Qt.rect(0, 0, 0, 0);
            }
        }
    }

    Binding {
        property: "isScreenshotSelectionOpen"
        target: GlobalStates
        value: root.selectionOpen
    }

    Timer {
        id: multiCaptureWatchdog

        interval: 4000
        repeat: false
        onTriggered: {
            if (root.isMultiCapturing)
                root.finishMultiCapture();
        }
    }

    Variants {
        id: multiCaptureVariants

        model: root.isMultiCapturing ? root.multiCaptureSlices : []
        delegate: PanelWindow {
            id: multiCaptureWindow

            required property var modelData

            property bool         multiDone: false
            property int          multiGrabRetries: 0

            function              multiDoGrab() {
                if (multiCaptureWindow.width <= 0 || multiCaptureWindow.height <= 0 || multiCropViewport.width <= 0 || multiCropViewport.height <= 0) {
                    if (multiCaptureWindow.multiGrabRetries < 20) {
                        multiCaptureWindow.multiGrabRetries++;
                        multiGrabRetryTimer.restart();
                    } else {
                        root.pendingCaptureCount = Math.max(0, root.pendingCaptureCount - 1);
                        if (root.pendingCaptureCount === 0 && root.isMultiCapturing)
                            root.finishMultiCapture();
                    }
                    return;
                }

                const scale       = root.multiCaptureScale;
                const sliceX      = Math.round(modelData.outputX * scale);
                const sliceY      = Math.round(modelData.outputY * scale);
                const sliceRight  = Math.round((modelData.outputX + modelData.outputWidth) * scale);
                const sliceBottom = Math.round((modelData.outputY + modelData.outputHeight) * scale);
                const grabSize    = Qt.size(Math.max(1, sliceRight - sliceX), Math.max(1, sliceBottom - sliceY));

                multiCropViewport.grabToImage(result => {
                    if (!root.isMultiCapturing)
                        return;
                    const temporaryBmpPath = Utils.tempCapturePath("bmp");
                    if (result && result.saveToFile(temporaryBmpPath)) {
                        root.capturedSlices.push({
                            path: temporaryBmpPath,
                            x: sliceX,
                            y: sliceY
                        });
                    }
                    root.pendingCaptureCount = Math.max(0, root.pendingCaptureCount - 1);
                    if (root.pendingCaptureCount === 0 && root.isMultiCapturing)
                        root.finishMultiCapture();
                }, grabSize);
            }

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: LayerNamespaces.screenshotOverlay
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            implicitHeight: modelData.screen.height
            implicitWidth: modelData.screen.width
            mask: Region {}
            screen: modelData.screen
            visible: true

            anchors {
                bottom: true
                left: true
                right: true
                top: true
            }

            Timer {
                id: multiGrabRetryTimer

                interval: 50
                repeat: false
                onTriggered: multiCaptureWindow.multiDoGrab()
            }

            Item {
                id: multiCropViewport

                clip: true
                height: multiCaptureWindow.modelData.localHeight
                width: multiCaptureWindow.modelData.localWidth
                x: multiCaptureWindow.modelData.localX
                y: multiCaptureWindow.modelData.localY

                ScreencopyView {
                    id: multiScreencopyView

                    captureSource: multiCaptureWindow.modelData.screen
                    height: multiCaptureWindow.height
                    live: false
                    paintCursor: false
                    width: multiCaptureWindow.width
                    x: -multiCropViewport.x
                    y: -multiCropViewport.y
                    onHasContentChanged: {
                        if (!hasContent || multiCaptureWindow.multiDone)
                            return;
                        multiCaptureWindow.multiDone = true;
                        multiCaptureWindow.multiDoGrab();
                    }
                }
            }
        }
    }

    FrameAnimation {
        id: selectionDragSync

        running: root.selectionDragging
        onTriggered: {
            if (root.selectionEndX !== root.pendingSelectionEndX)
                root.selectionEndX = root.pendingSelectionEndX;
            if (root.selectionEndY !== root.pendingSelectionEndY)
                root.selectionEndY = root.pendingSelectionEndY;
        }
    }

    Variants {
        id: selectionOverlay

        model: root.selectionOpen ? Quickshell.screens : []
        delegate: PanelWindow {
            id: selectionWindow

            required property ShellScreen modelData

            readonly property bool        hasSelectionOnScreen: root.selectionDragging && localRight > localLeft && localBottom > localTop
            readonly property real        localBottom: Math.min(height, Math.max(root.selectionStartY, root.selectionEndY) - offsetY)
            readonly property real        localLeft: Math.max(0, Math.min(root.selectionStartX, root.selectionEndX) - offsetX)
            readonly property real        localRight: Math.min(width, Math.max(root.selectionStartX, root.selectionEndX) - offsetX)
            readonly property real        localTop: Math.max(0, Math.min(root.selectionStartY, root.selectionEndY) - offsetY)
            readonly property real        offsetX: modelData.x
            readonly property real        offsetY: modelData.y

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: LayerNamespaces.screenshotOverlay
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
                color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.5)
            }

            Rectangle {
                border.color: ColorsService.m3Colors.m3OnSurface
                border.width: 2
                color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.2)
                height: selectionWindow.hasSelectionOnScreen ? selectionWindow.localBottom - selectionWindow.localTop : 0
                visible: selectionWindow.hasSelectionOnScreen
                width: selectionWindow.hasSelectionOnScreen ? selectionWindow.localRight - selectionWindow.localLeft : 0
                x: selectionWindow.hasSelectionOnScreen ? selectionWindow.localLeft : 0
                y: selectionWindow.hasSelectionOnScreen ? selectionWindow.localTop : 0
            }

            Item {
                id: focusCatcher

                anchors.fill: parent
                focus: root.selectionOpen
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: root.selectionOpen = false
            }

            Timer {
                id: overlayWatchdog

                interval: 30000
                repeat: false
                running: root.selectionOpen
                onTriggered: {
                    root.selectionOpen = false;
                }
            }

            MouseArea {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPositionChanged: e => {
                    if (root.selectionDragging) {
                        root.pendingSelectionEndX = Math.round(e.x + selectionWindow.offsetX);
                        root.pendingSelectionEndY = Math.round(e.y + selectionWindow.offsetY);
                    }
                }
                onPressed: e => {
                    if (e.button === Qt.RightButton) {
                        root.selectionOpen = false;
                        return;
                    }
                    const startX              = Math.round(e.x + selectionWindow.offsetX);
                    const startY              = Math.round(e.y + selectionWindow.offsetY);
                    root.selectionStartX      = startX;
                    root.selectionStartY      = startY;
                    root.selectionEndX        = startX;
                    root.selectionEndY        = startY;
                    root.pendingSelectionEndX = startX;
                    root.pendingSelectionEndY = startY;
                    root.selectionDragging    = true;
                }
                onReleased: e => {
                    if (!root.selectionDragging)
                        return;
                    root.selectionDragging = false;
                    root.selectionEndX     = Math.round(e.x + selectionWindow.offsetX);
                    root.selectionEndY     = Math.round(e.y + selectionWindow.offsetY);

                    const selectionWidth   = Math.abs(root.selectionEndX - root.selectionStartX);
                    const selectionHeight  = Math.abs(root.selectionEndY - root.selectionStartY);
                    if (selectionWidth < 5 || selectionHeight < 5) {
                        root.selectionOpen = false;
                        return;
                    }

                    root.captureSelectedRegion();
                }
            }
        }
    }

    Timer {
        id: delayTimer

        property var pendingFn: null

        repeat: false
        onTriggered: {
            if (pendingFn) {
                const fn  = pendingFn;
                pendingFn = null;
                fn();
            }
        }
    }

    LazyLoader {
        id: windowPicker

        activeAsync: root.windowPickerOpen
        component: PanelWindow {
            id: pickerWindow

            property real pickerOriginX: 0
            property real pickerOriginY: 0

            // Scrolling layouts place clients at negative or far-positive global
            // coords; the active-workspace union bounds are fitted into the
            // viewport so every window stays visible and clickable.
            property real pickerScale: 1
            // Window boxes use global at[] coords: pin the overlay to the
            // focused monitor's screen or they land on the wrong output when
            // the external monitor is active.
            property var  pickerScreen: Quickshell.screens.find(s => s.name === HyprlandService.focusedMonitor?.name) ?? Quickshell.screens[0]
            property real pickerScreenX: pickerScreen?.x ?? 0
            property real pickerScreenY: pickerScreen?.y ?? 0

            function      recalcPickerTransform() {
                let minX        = Infinity, minY = Infinity;
                let maxX        = -Infinity, maxY = -Infinity;
                const toplevels = HyprlandService.toplevels;
                for (let i = 0; i < toplevels.length; i++) {
                    if (HyprlandService.toplevelWorkspaceAddress(toplevels[i]) !== HyprlandService.activeWsAddress)
                        continue;
                    const ipc  = toplevels[i].lastIpcObject;
                    const at   = ipc?.at;
                    const size = ipc?.size;
                    if (!at || !size || size[0] <= 0 || size[1] <= 0)
                        continue;
                    if (!windowOverlapsPicker(at, size))
                        continue;
                    // at[] is global desktop coords: make it screen-local so the
                    // boxes map 1:1 onto this overlay's output, not the primary.
                    const lx = at[0] - pickerScreenX;
                    const ly = at[1] - pickerScreenY;
                    minX     = Math.min(minX, lx);
                    minY     = Math.min(minY, ly);
                    maxX     = Math.max(maxX, lx + size[0]);
                    maxY     = Math.max(maxY, ly + size[1]);
                }
                if (minX === Infinity) {
                    pickerOriginX = 0;
                    pickerOriginY = 0;
                    pickerScale   = 1;
                    return;
                }
                const margin     = Appearance.margin.normal * 2;
                const spanWidth  = Math.max(1, maxX - minX);
                const spanHeight = Math.max(1, maxY - minY);
                // Never upscale, ordinary layouts keep 1:1 geometry
                pickerScale      = Math.min(1, Math.max(1, pickerWindow.width - margin * 2) / spanWidth, Math.max(1, pickerWindow.height - margin * 2) / spanHeight);
                pickerOriginX    = minX;
                pickerOriginY    = minY;
            }

            // True when the window rect intersects this overlay's screen.

            function      windowOverlapsPicker(at, size): bool {
                if (!at || !size || size[0] <= 0 || size[1] <= 0)
                    return false;
                const lx = at[0] - pickerScreenX;
                const ly = at[1] - pickerScreenY;
                const sw = pickerScreen?.width ?? pickerWindow.width;
                const sh = pickerScreen?.height ?? pickerWindow.height;
                return lx + size[0] > 0 && ly + size[1] > 0 && lx < sw && ly < sh;
            }

            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: LayerNamespaces.screenshotOverlay
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            screen: pickerScreen
            visible: true
            Component.onCompleted: {
                recalcPickerTransform();
                pickerRefreshTimer.start();
            }

            anchors {
                bottom: true
                left: true
                right: true
                top: true
            }

            Item {
                id: pickerFocus

                anchors.fill: parent
                focus: true
                Component.onCompleted: forceActiveFocus()
                Keys.onEscapePressed: {
                    root.windowPickerOpen = false;
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.6)

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.windowPickerOpen = false;
                    }
                }
            }

            Timer {
                id: pickerRefreshTimer

                interval: 400
                repeat: false
                onTriggered: {
                    Hyprland.refreshToplevels();
                    pickerRecalcTimer.restart();
                }
            }

            // Geometry arrives over IPC after refreshToplevels(); recalc on a
            // short delay as well as on toplevel changes so the picker never
            // maps windows with stale at/size.

            Timer {
                id: pickerRecalcTimer

                interval: 150
                repeat: false
                onTriggered: recalcPickerTransform()
            }

            Connections {

                function onToplevelsChanged() {
                    pickerRecalcTimer.restart();
                }

                target: HyprlandService
            }

            Connections {

                function onRawEvent(event) {
                    const eventName = event.name;
                    if (["movewindow", "openwindow", "closewindow", "changefloatingmode"].includes(eventName))
                        pickerRefreshTimer.restart();
                }

                target: Hyprland
            }

            Repeater {
                id: pickerRepeater

                model: HyprlandService.toplevels
                delegate: Rectangle {
                    id: pickerDelegate

                    required property HyprlandToplevel modelData

                    readonly property var              ipc: modelData.lastIpcObject

                    border.color: pickerMouse.containsMouse ? ColorsService.m3Colors.m3OnPrimary : "transparent"
                    border.width: 3
                    color: pickerMouse.containsMouse ? Qt.lighter(ColorsService.m3Colors.m3Primary, 1.4) : ColorsService.m3Colors.m3Primary
                    height: (ipc?.size?.[1] ?? 0) * pickerScale
                    opacity: pickerMouse.containsMouse ? 0.55 : 0.25
                    radius: 6
                    visible: width > 0 && height > 0 && windowOverlapsPicker(ipc?.at, ipc?.size) && HyprlandService.toplevelWorkspaceAddress(modelData) === HyprlandService.activeWsAddress
                    width: (ipc?.size?.[0] ?? 0) * pickerScale
                    x: (((ipc?.at?.[0] ?? 0) - pickerScreenX) - pickerOriginX) * pickerScale
                    y: (((ipc?.at?.[1] ?? 0) - pickerScreenY) - pickerOriginY) * pickerScale
                    z: modelData.focusHistoryID

                    Column {
                        anchors.centerIn: parent
                        spacing: Appearance.spacing.small
                        width: Math.min(parent.width - Appearance.margin.normal * 2, 300)

                        IconImage {
                            anchors.horizontalCenter: parent.horizontalCenter
                            backer.cache: true
                            height: 32
                            source: Quickshell.iconPath(DesktopEntries.heuristicLookup(modelData.lastIpcObject?.class)?.icon, "image-missing")
                            width: 32
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: ColorsService.m3Colors.m3OnPrimary
                            font.bold: true
                            font.pixelSize: Appearance.fonts.size.normal
                            horizontalAlignment: Text.AlignHCenter
                            maximumLineCount: 2
                            text: modelData.lastIpcObject?.class ?? modelData.title ?? "?"
                            width: parent.width
                            wrapMode: Text.WordWrap
                        }
                    }

                    Rectangle {
                        color: Qt.alpha(ColorsService.m3Colors.m3Scrim, 0.6)
                        height: Appearance.spacing.large
                        radius: Appearance.rounding.small
                        visible: pickerMouse.containsMouse

                        anchors {
                            bottom: parent.bottom
                            left: parent.left
                            right: parent.right
                        }

                        StyledText {
                            anchors.centerIn: parent
                            color: ColorsService.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.small
                            text: Math.round(pickerDelegate.x) + "," + Math.round(pickerDelegate.y) + "  " + Math.round(pickerDelegate.width) + "×" + Math.round(pickerDelegate.height)
                        }
                    }

                    MouseArea {
                        id: pickerMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: {
                            const ipc                    = modelData.lastIpcObject;
                            const size                   = ipc?.size ?? [0, 0];
                            const at                     = ipc?.at ?? [0, 0];
                            // Capture on the window's own output: the focused
                            // workspace monitor is wrong when the window lives
                            // on the other screen.
                            const cx                     = at[0] + size[0] / 2;
                            const cy                     = at[1] + size[1] / 2;
                            const workspace              = HyprlandService.focusedWorkspace;
                            const monitor                = workspace?.monitor;
                            const screen                 = Quickshell.screens.find(s => cx >= s.x && cx < s.x + s.width && cy >= s.y && cy < s.y + s.height) ?? (monitor ? (Quickshell.screens.find(s => s.name === monitor.name) ?? Quickshell.screens[0]) : Quickshell.screens[0]);
                            root.pendingAction           = root.pendingWindowAction;
                            captureLoader.targetScreen   = screen;
                            captureLoader.targetToplevel = modelData.wayland;
                            const targetX                = Math.max(0, Math.min((screen?.width ?? 1) - 1, Math.round(at[0] - (screen?.x ?? 0))));
                            const targetY                = Math.max(0, Math.min((screen?.height ?? 1) - 1, Math.round(at[1] - (screen?.y ?? 0))));
                            const maxW                   = Math.max(1, (screen?.width ?? 1) - targetX);
                            const maxH                   = Math.max(1, (screen?.height ?? 1) - targetY);
                            captureLoader.targetX        = targetX;
                            captureLoader.targetY        = targetY;
                            captureLoader.targetWidth    = Math.max(1, Math.min(maxW, Math.round(size[0] || 1)));
                            captureLoader.targetHeight   = Math.max(1, Math.min(maxH, Math.round(size[1] || 1)));
                            captureLoader.cropRect       = Qt.rect(0, 0, 0, 0);
                            captureLoader.active         = true;
                            root.windowPickerOpen        = false;
                        }
                    }
                }
            }
        }
    }
}
