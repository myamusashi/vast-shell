//@ pragma DiskCache
//@ pragma RenderControl
//@ pragma UseQApplication
//@ pragma NativeTextRendering
//@ pragma DropExpensiveFonts
//@ pragma Env QT_FFMPEG_DECODING_HW_DEVICE_TYPES=vaapi
//@ pragma Env QT_FFMPEG_ENCODING_HW_DEVICE_TYPES=vaapi
//@ pragma Env MALLOC_CONF=background_thread:true,dirty_decay_ms:2000,muzzy_decay_ms:2000

import QtQuick
import Quickshell

import qs.Modules.BluetoothAgent
import qs.Modules.Drawers
import qs.Modules.DynamicIslandHost.DragAndDrop
import qs.Modules.DynamicIslandHost.KDEConnect
import qs.Modules.DynamicIslandHost.Privacy
import qs.Modules.DynamicIslandHost.Status
import qs.Modules.Lock
import qs.Modules.Overview
import qs.Modules.Pinentry
import qs.Modules.Polkit
import qs.Modules.SharePicker
import qs.Modules.SystemMonitor
import qs.Modules.Wallpaper
import qs.Modules.Settings
import qs.Modules.DynamicIslandHost
import qs.Modules.Toast
import qs.Services.Capture

ShellRoot {
    Component.onCompleted: {
        void ScreenshotService;
    }

    Lockscreen {}

    WallpaperLayer {}

    Polkit {}

    Pinentry {}

    SharePicker {}

    PairingDialog {}

    Drawers {}

    DragAndDrop {}

    KDEConnect {}

    Privacy {}

    Status {}

    DynamicIsland {}

    Settings {}

    SystemMonitor {}

    Overview {}

    ToastOverlay {}
}
