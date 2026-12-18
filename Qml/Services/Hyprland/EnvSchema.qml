pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Environment variable presets modeled after:
    // https://wiki.hypr.land/configuring/core/environment-variables/
    readonly property var categories: [
        {
            id: "toolkit",
            label: qsTr("Toolkit Backend")
        },
        {
            id: "xdg",
            label: qsTr("XDG Specifications")
        },
        {
            id: "qt",
            label: qsTr("Qt")
        },
        {
            id: "theming",
            label: qsTr("Theming & Cursors")
        },
        {
            id: "nvidia",
            label: qsTr("NVIDIA")
        },
        {
            id: "hyprland",
            label: qsTr("Hyprland")
        },
        {
            id: "aquamarine",
            label: qsTr("Aquamarine")
        }
    ]
    readonly property var presets: [
        {
            key: "GDK_BACKEND",
            category: "toolkit",
            defaultValue: "wayland,x11,*",
            suggestions: ["wayland,x11,*", "wayland", "x11"],
            description: qsTr("GTK: use Wayland if available, otherwise fall back to X11.")
        },
        {
            key: "QT_QPA_PLATFORM",
            category: "toolkit",
            defaultValue: "wayland;xcb",
            suggestions: ["wayland;xcb", "wayland", "xcb"],
            description: qsTr("Qt: use Wayland if available, otherwise fall back to X11 (xcb).")
        },
        {
            key: "SDL_VIDEODRIVER",
            category: "toolkit",
            defaultValue: "wayland",
            suggestions: ["wayland", "x11"],
            description: qsTr("Run SDL2 applications on Wayland. Remove or set x11 for older SDL games.")
        },
        {
            key: "CLUTTER_BACKEND",
            category: "toolkit",
            defaultValue: "wayland",
            suggestions: ["wayland", "x11"],
            description: qsTr("Force Clutter applications to use the Wayland backend.")
        },
        {
            key: "ELECTRON_OZONE_PLATFORM_HINT",
            category: "toolkit",
            defaultValue: "auto",
            suggestions: ["auto", "wayland", "x11"],
            description: qsTr("Hint Electron and Chromium applications to run natively on Wayland via Ozone.")
        },
        {
            key: "MOZ_ENABLE_WAYLAND",
            category: "toolkit",
            defaultValue: "1",
            suggestions: ["1", "0"],
            description: qsTr("Enable native Wayland support in Firefox and other Mozilla applications.")
        },
        {
            key: "XDG_CURRENT_DESKTOP",
            category: "xdg",
            defaultValue: "Hyprland",
            suggestions: ["Hyprland"],
            dbusRecommended: true,
            description: qsTr("Desktop identifier used by xdg-desktop-portal and desktop applications.")
        },
        {
            key: "XDG_SESSION_TYPE",
            category: "xdg",
            defaultValue: "wayland",
            suggestions: ["wayland"],
            dbusRecommended: true,
            description: qsTr("Session display server protocol type.")
        },
        {
            key: "XDG_SESSION_DESKTOP",
            category: "xdg",
            defaultValue: "Hyprland",
            suggestions: ["Hyprland"],
            dbusRecommended: true,
            description: qsTr("Session desktop name used by portals and desktop integrations.")
        },
        {
            key: "QT_AUTO_SCREEN_SCALE_FACTOR",
            category: "qt",
            defaultValue: "1",
            suggestions: ["1", "0"],
            description: qsTr("Enable automatic HiDPI scaling based on monitor pixel density.")
        },
        {
            key: "QT_WAYLAND_DISABLE_WINDOWDECORATION",
            category: "qt",
            defaultValue: "1",
            suggestions: ["1", "0"],
            description: qsTr("Disable client-side window decorations drawn by Qt on Wayland.")
        },
        {
            key: "QT_QPA_PLATFORMTHEME",
            category: "qt",
            defaultValue: "qt6ct",
            suggestions: ["qt6ct", "qt5ct", "kde", "gtk3"],
            description: qsTr("Platform theme plugin used to style Qt applications.")
        },
        {
            key: "GTK_THEME",
            category: "theming",
            defaultValue: "",
            suggestions: ["Adwaita:dark", "Adwaita"],
            description: qsTr("Force a GTK theme name; usually prefer gsettings or nwg-look instead.")
        },
        {
            key: "XCURSOR_THEME",
            category: "theming",
            defaultValue: "",
            suggestions: [],
            description: qsTr("XCursor theme name for XWayland and non-hyprcursor applications.")
        },
        {
            key: "XCURSOR_SIZE",
            category: "theming",
            defaultValue: "24",
            suggestions: ["16", "24", "32", "48"],
            description: qsTr("Cursor size in pixels for XCursor applications.")
        },
        {
            key: "HYPRCURSOR_THEME",
            category: "theming",
            defaultValue: "",
            suggestions: [],
            description: qsTr("Hyprcursor theme name for Hyprland and hyprcursor-aware clients.")
        },
        {
            key: "HYPRCURSOR_SIZE",
            category: "theming",
            defaultValue: "24",
            suggestions: ["16", "24", "32", "48"],
            description: qsTr("Cursor size in pixels for Hyprcursor.")
        },
        {
            key: "LIBVA_DRIVER_NAME",
            category: "nvidia",
            defaultValue: "nvidia",
            suggestions: ["nvidia"],
            description: qsTr("Hardware video acceleration (VA-API) driver for NVIDIA GPUs.")
        },
        {
            key: "GBM_BACKEND",
            category: "nvidia",
            defaultValue: "nvidia-drm",
            suggestions: ["nvidia-drm"],
            description: qsTr("Force GBM as the buffer backend on NVIDIA GPUs.")
        },
        {
            key: "__GLX_VENDOR_LIBRARY_NAME",
            category: "nvidia",
            defaultValue: "nvidia",
            suggestions: ["nvidia"],
            description: qsTr("Select NVIDIA's GLX vendor library for OpenGL applications.")
        },
        {
            key: "NVD_BACKEND",
            category: "nvidia",
            defaultValue: "direct",
            suggestions: ["direct", "egl"],
            description: qsTr("Backend used by nvidia-vaapi-driver for hardware video decoding.")
        },
        {
            key: "HYPRLAND_TRACE",
            category: "hyprland",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Enable more verbose Hyprland logging for debugging.")
        },
        {
            key: "HYPRLAND_NO_RT",
            category: "hyprland",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Disable realtime (RT) priority setting by Hyprland.")
        },
        {
            key: "HYPRLAND_NO_SD_NOTIFY",
            category: "hyprland",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Disable systemd sd_notify calls when running under systemd.")
        },
        {
            key: "HYPRLAND_NO_SD_VARS",
            category: "hyprland",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Disable Hyprland's management of variables in systemd and D-Bus activation environments.")
        },
        {
            key: "HYPRLAND_NO_WATCHDOG_WARNING",
            category: "hyprland",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Suppress the Hyprland watchdog warning on startup.")
        },
        {
            key: "HYPRLAND_CONFIG",
            category: "hyprland",
            defaultValue: "",
            suggestions: [],
            requiresRestart: true,
            description: qsTr("Custom file path for the Hyprland configuration file.")
        },
        {
            key: "AQ_TRACE",
            category: "aquamarine",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Enable very verbose Aquamarine backend trace logging.")
        },
        {
            key: "AQ_DRM_DEVICES",
            category: "aquamarine",
            defaultValue: "",
            suggestions: ["/dev/dri/card0:/dev/dri/card1", "/dev/dri/card1:/dev/dri/card0"],
            requiresRestart: true,
            description: qsTr("Explicit colon-separated list of DRM GPU devices; first device is primary.")
        },
        {
            key: "AQ_FORCE_LINEAR_BLIT",
            category: "aquamarine",
            defaultValue: "0",
            suggestions: ["0", "1"],
            requiresRestart: true,
            description: qsTr("Control forcing linear explicit modifiers on multi-GPU buffers (0 works around some NVIDIA issues).")
        },
        {
            key: "AQ_NO_MODIFIERS",
            category: "aquamarine",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Disable modifiers for DRM buffers as a workaround for severe graphical corruption.")
        },
        {
            key: "AQ_MGPU_NO_EXPLICIT",
            category: "aquamarine",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            description: qsTr("Disable passing explicit sync fences for multi-GPU scanouts.")
        },
        {
            key: "AQ_NO_ATOMIC",
            category: "aquamarine",
            defaultValue: "1",
            suggestions: ["1", "0"],
            requiresRestart: true,
            discouraged: true,
            description: qsTr("Disable atomic KMS modesetting (heavily discouraged; debugging only).")
        }
    ]

    function              categoryLabel(categoryId: string): string {
        const found = root.categories.find(category => category.id === categoryId); // qmllint disable
        return found ? String(found.label) : qsTr("Custom");
    }

    function              categoryLabelForKey(key: string): string {
        const preset = root.presetByKey(key);
        return preset ? root.categoryLabel(String(preset.category)) : qsTr("Custom");
    }

    function              presetByKey(key: string): var { // qmllint disable
        if (key === "")
            return null;
        return root.presets.find(preset => preset.key === key) ?? null;
    }

    function              presetsForCategory(categoryId: string): var {
        return root.presets.filter(preset => preset.category === categoryId);
    }
}
