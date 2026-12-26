pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Vast.Translation

import qs.Core.Configs
import qs.Services
import qs.Core.Utils
import qs.Services.Notifications
import qs.Services.Theme

Singleton {
    id: root

    readonly property string currentLanguage: TranslationManager.currentLanguage
    readonly property color  drawerColors: Configs.generals.transparent ? Qt.alpha(ColorsService.m3Colors.m3Background, Configs.generals.alpha) : ColorsService.m3Colors.m3Background
    readonly property bool   hasInlineReply: inlineReplyOwner !== null
    readonly property bool   hasKeyboardFocusOwner: keyboardFocus.hasOwner
    readonly property bool   idleEnabled: IdleService.enabled
    readonly property bool   isCapsLockOSDVisible: osd.isActive("capslock")
    readonly property bool   isNumLockOSDVisible: osd.isActive("numlock")
    readonly property bool   isShellKeyboardGrabActive: isLauncherOpen || isSessionOpen || isWallpaperSwitcherOpen || (Configs.clipboard.enabled && isClipboardOpen) || hasInlineReply || isAddTodoListOpen || isEditTodoListOpen || isOverviewOpen || quickSettingsKeyboardActive
    readonly property bool   isVolumeOSDVisible: osd.isActive("volume")
    readonly property string keyboardFocusOwner: keyboardFocus.activeOwner
    readonly property bool   quickSettingsKeyboardActive: isQuickSettingsOpen && !isLockscreenOpen

    property alias           activeDrawer: panel.activeDrawer
    property var             inlineReplyOwner: null
    property bool            isAddTodoListOpen: false
    property bool            isBarDropHovered: false
    property bool            isBarOpen: Configs.bar.alwaysOpenBar
    property alias           isClipboardOpen: panel.isClipboardOpen
    property bool            isColorPickerOpen: false
    property alias           isDashboardOpen: panel.isDashboardOpen
    property bool            isDragAndDropActive: false
    property bool            isEditTodoListOpen: false
    property alias           isLauncherOpen: panel.isLauncherOpen
    property bool            isLockscreenOpen: false // qmllint disable
    property alias           isMediaPlayerOpen: panel.isMediaPlayerOpen
    property alias           isNotificationCenterOpen: panel.isNotificationCenterOpen
    property alias           isOverviewOpen: panel.isOverviewOpen
    property alias           isQuickSettingsOpen: panel.isQuickSettingsOpen
    property alias           isRecordingPanelOpen: panel.isRecordingPanelOpen
    property bool            isScreenshotSelectionOpen: false
    property bool            isSelectionOpen: false
    property alias           isSessionOpen: panel.isSessionOpen // qmllint disable
    property alias           isSettingsOpen: panel.isSettingsOpen // qmllint disable
    property alias           isSystemMonitorOpen: panel.isSystemMonitorOpen
    property alias           isWallpaperSwitcherOpen: panel.isWallpaperSwitcherOpen
    property alias           isWeatherPanelOpen: panel.isWeatherPanelOpen
    property string          launcherQuery: ""
    property string          pendingSettingsPage: ""
    property var             pendingShareFiles: []
    property string          previewWallpaper: ""
    property alias           reservedBottomSpace: panel.reservedBottomSpace
    property string          scriptPath: `${Paths.projectRoot}/Assets/shell/screen-capture.sh`

    signal                   quickSettingsDismissed

    function                 closePanel(name): void {
        panel.closePanel(name);
    }

    function                 hideOSD(name): void {
        osd.hide(name);
        if (osd.allHidden())
            requestGc();
    }

    function                 isOSDVisible(name): bool {
        return osd.isActive(name);
    }

    function                 openPanel(name): void {
        panel.openPanel(name);
    }

    function                 openSettingsPage(sourceLabel: string): void {
        root.pendingSettingsPage = sourceLabel;
        root.openPanel("settings");
    }

    function                 pauseOSD(name): void {
        osd.pause(name);
    }

    function                 promoteKeyboardFocus(owner: string): void {
        keyboardFocus.promote(owner);
    }

    function                 requestGc(): void {
        cleanupTimer.restart();
    }

    function                 resumeOSD(name): void {
        osd.resume(name);
    }

    function                 setDragAndDropActive(value, silent): void {
        if (root.isDragAndDropActive === value)
            return;
        root.isDragAndDropActive = value;
        if (!value || silent)
            return;
        ToastService.show(qsTr("Drag and drop is active. Drop files onto the island to share them."), qsTr("Drag and Drop"), "application-vnd.oasis.opendocument.text", 5000);
    }

    function                 setPanel(name, value): void {
        if (name === "bar") {
            root.isBarOpen = value;
            return;
        }
        panel.setPanel(name, value);
    }

    function                 setQuickSettingsPreview(owner: QtObject, shown: bool): void {
        panel.setQuickSettingsPreview(owner, shown);
    }

    function                 shareFilesViaKdeConnect(files): void {
        if (!files || files.length === 0)
            return;
        root.pendingShareFiles = files;
        root.setDragAndDropActive(true, true);
    }

    function                 showOSD(name): void {
        osd.show(name);
    }

    function                 toggleOSD(name): void {
        osd.toggle(name);
    }

    function                 togglePanel(name): void {
        if (name === "bar") {
            root.setPanel(name, !root.isBarOpen);
            return;
        }
        panel.togglePanel(name);
    }

    onHasInlineReplyChanged: keyboardFocus.sync("inlineReply", root.hasInlineReply)
    onIsAddTodoListOpenChanged: keyboardFocus.sync("addTodoList", root.isAddTodoListOpen)
    onIsClipboardOpenChanged: keyboardFocus.sync("clipboard", Configs.clipboard.enabled && root.isClipboardOpen)
    onIsEditTodoListOpenChanged: keyboardFocus.sync("editTodoList", root.isEditTodoListOpen)
    onIsLauncherOpenChanged: keyboardFocus.sync("launcher", root.isLauncherOpen)
    onIsSessionOpenChanged: keyboardFocus.sync("session", root.isSessionOpen)
    onIsWallpaperSwitcherOpenChanged: keyboardFocus.sync("wallpaperSwitcher", root.isWallpaperSwitcherOpen)
    onQuickSettingsKeyboardActiveChanged: keyboardFocus.sync("quickSettings", root.quickSettingsKeyboardActive)

    KeyboardFocusStack {
        id: keyboardFocus
    }

    OsdManager {
        id: osd
    }

    PanelManager {
        id: panel

        onQuickSettingsDismissed: root.quickSettingsDismissed()
    }

    Timer {
        id: cleanupTimer

        interval: 1000
        repeat: false
        onTriggered: gc()
    }

    Variants {
        model: [
            {
                panel: "wallpaperSwitcher",
                shortcut: "wallpaperSwitcher"
            },
            {
                panel: "bar",
                shortcut: "bar"
            },
            {
                panel: "launcher",
                shortcut: "launcher"
            },
            {
                panel: "quickSettings",
                shortcut: "quickSettings"
            },
            {
                panel: "session",
                shortcut: "session"
            },
            {
                panel: "weather",
                shortcut: "weather"
            },
            {
                panel: "settings",
                shortcut: "settings"
            },
            {
                panel: "systemMonitor",
                shortcut: "systemMonitor"
            },
            {
                panel: "clipboard",
                shortcut: "clipboard"
            },
            {
                panel: "recordingPanel",
                shortcut: "recordingPanel"
            },
            {
                panel: "overview",
                shortcut: "overview"
            }
        ]
        delegate: PanelController {
            required property var modelData

            panelName: modelData.panel
            shortcutName: modelData.shortcut
        }
    }

    Connections {

        function onCapsLockChanged() {
            root.showOSD("capslock");
        }

        function onNumLockChanged() {
            root.showOSD("numlock");
        }

        target: KeylockService
    }

    component PanelController: QtObject {
        id: panelController

        required property string panelName

        property IpcHandler      ipc: IpcHandler {

            function close(): void {
                root.closePanel(panelController.panelName);
            }

            function open(): void {
                root.openPanel(panelController.panelName);
            }

            function openWith(query: string): void {
                if (panelController.panelName === "launcher")
                    root.launcherQuery = query;
                root.openPanel(panelController.panelName);
            }

            function toggle(): void {
                root.togglePanel(panelController.panelName);
            }

            target: panelController.panelName
        }

        // qmllint disable
        required property string shortcutName

        property GlobalShortcut  shortcut: GlobalShortcut {
            name: panelController.shortcutName
            onPressed: root.togglePanel(panelController.panelName)
        }
        // qmllint enable
    }
}
