pragma Singleton

import QtQuick
import Quickshell

import qs.Core.Utils

Singleton {
    id: root

    readonly property IconPair accountCircle: IconPair {
        material: "account_circle"
        phosphor: "user-circle"
    }
    readonly property IconPair add: IconPair {
        material: "add"
        phosphor: "plus"
    }
    readonly property IconPair air: IconPair {
        material: "air"
        phosphor: "wind"
    }
    readonly property IconPair apps: IconPair {
        material: "apps"
        phosphor: "dots-nine"
    }
    readonly property IconPair arrowBack: IconPair {
        material: "arrow_back"
        phosphor: "arrow-left"
    }
    readonly property IconPair arrowBackIosNew: IconPair {
        material: "arrow_back_ios_new"
        phosphor: "arrow-left"
    }
    readonly property IconPair arrowDownward: IconPair {
        material: "arrow_downward"
        phosphor: "arrow-down"
    }
    readonly property IconPair arrowForward: IconPair {
        material: "arrow_forward"
        phosphor: "arrow-right"
    }
    readonly property IconPair arrowUpward: IconPair {
        material: "arrow_upward"
        phosphor: "arrow-up"
    }
    readonly property IconPair assignment: IconPair {
        material: "assignment"
        phosphor: "clipboard-text"
    }
    readonly property IconPair audioFile: IconPair {
        material: "audio_file"
        phosphor: "file-audio"
    }
    readonly property IconPair autofpsSelect: IconPair {
        material: "autofps_select"
        phosphor: "gauge"
    }
    readonly property IconPair battery6Bar: IconPair {
        material: "battery_6_bar"
        phosphor: "battery-high"
    }
    readonly property IconPair batteryAlert: IconPair {
        material: "battery_alert"
        phosphor: "battery-warning"
    }
    readonly property IconPair batteryChargingFull: IconPair {
        material: "battery_charging_full"
        phosphor: "battery-charging"
    }
    readonly property IconPair batteryFull: IconPair {
        material: "battery_full"
        phosphor: "battery-full"
    }
    readonly property IconPair batteryLow: IconPair {
        material: "battery_low"
        phosphor: "battery-low"
    }
    readonly property IconPair batteryStd: IconPair {
        material: "battery_std"
        phosphor: "battery-medium"
    }
    readonly property IconPair bedtime: IconPair {
        material: "bedtime"
        phosphor: "moon-stars"
    }
    readonly property IconPair block: IconPair {
        material: "block"
        phosphor: "prohibit"
    }
    readonly property IconPair bluetooth: IconPair {
        material: "bluetooth"
        phosphor: "bluetooth"
    }
    readonly property IconPair bluetoothAudio: IconPair {
        material: "bluetooth_audio"
        phosphor: "bluetooth-connected"
    }
    readonly property IconPair bluetoothConnected: IconPair {
        material: "bluetooth_connected"
        phosphor: "bluetooth-connected"
    }
    readonly property IconPair bluetoothDisabled: IconPair {
        material: "bluetooth_disabled"
        phosphor: "bluetooth-slash"
    }
    readonly property IconPair bluetoothSearching: IconPair {
        material: "bluetooth_searching"
        phosphor: "bluetooth"
    }
    readonly property IconPair bolt: IconPair {
        material: "bolt"
        phosphor: "lightning"
    }
    readonly property IconPair brightness5: IconPair {
        material: "brightness_5"
        phosphor: "sun"
    }
    readonly property IconPair brightness6: IconPair {
        material: "brightness_6"
        phosphor: "sun"
    }
    readonly property IconPair brightnessHigh: IconPair {
        material: "brightness_high"
        phosphor: "sun"
    }
    readonly property IconPair brightnessLow: IconPair {
        material: "brightness_low"
        phosphor: "sun-dim"
    }
    readonly property IconPair brightnessMedium: IconPair {
        material: "brightness_medium"
        phosphor: "sun-horizon"
    }
    readonly property IconPair calendarMonth: IconPair {
        material: "calendar_month"
        phosphor: "calendar-dots"
    }
    readonly property IconPair cancel: IconPair {
        material: "cancel"
        phosphor: "x"
    }
    readonly property IconPair cast: IconPair {
        material: "cast"
        phosphor: "screencast"
    }
    readonly property IconPair category: IconPair {
        material: "category"
        phosphor: "squares-four"
    }
    readonly property IconPair check: IconPair {
        material: "check"
        phosphor: "check"
    }
    readonly property IconPair checkBox: IconPair {
        material: "check_box"
        phosphor: "check-square"
    }
    readonly property IconPair checkBoxOutlineBlank: IconPair {
        material: "check_box_outline_blank"
        phosphor: "square"
    }
    readonly property IconPair checkCircle: IconPair {
        material: "check_circle"
        phosphor: "check-circle"
    }
    readonly property IconPair chevronLeft: IconPair {
        material: "chevron_left"
        phosphor: "caret-left"
    }
    readonly property IconPair chevronRight: IconPair {
        material: "chevron_right"
        phosphor: "caret-right"
    }
    readonly property IconPair clearAll: IconPair {
        material: "clear_all"
        phosphor: "broom"
    }
    readonly property IconPair close: IconPair {
        material: "close"
        phosphor: "x-circle"
    }
    readonly property IconPair cloud: IconPair {
        material: "cloud"
        phosphor: "cloud"
    }
    readonly property IconPair code: IconPair {
        material: "code"
        phosphor: "code"
    }
    readonly property IconPair colorize: IconPair {
        material: "colorize"
        phosphor: "eyedropper"
    }
    readonly property IconPair compress: IconPair {
        material: "compress"
        phosphor: "arrows-in-line-vertical"
    }
    readonly property IconPair computer: IconPair {
        material: "computer"
        phosphor: "desktop-tower"
    }
    readonly property IconPair contentCopy: IconPair {
        material: "content_copy"
        phosphor: "copy"
    }
    readonly property IconPair contentPaste: IconPair {
        material: "content_paste"
        phosphor: "clipboard"
    }
    readonly property IconPair crop: IconPair {
        material: "crop"
        phosphor: "crop"
    }
    readonly property IconPair dangerous: IconPair {
        material: "dangerous"
        phosphor: "warning-octagon"
    }
    readonly property IconPair dashboard: IconPair {
        material: "dashboard"
        phosphor: "squares-four"
    }
    readonly property IconPair dataObject: IconPair {
        material: "data_object"
        phosphor: "brackets-curly"
    }
    readonly property IconPair deleteIcon: IconPair {
        material: "delete"
        phosphor: "trash"
    }
    readonly property IconPair description: IconPair {
        material: "description"
        phosphor: "file-text"
    }
    readonly property IconPair desktopAccessDisabled: IconPair {
        material: "desktop_access_disabled"
        phosphor: "prohibit"
    }
    readonly property IconPair desktopWindows: IconPair {
        material: "desktop_windows"
        phosphor: "desktop"
    }
    readonly property IconPair devices: IconPair {
        material: "devices"
        phosphor: "devices"
    }
    readonly property IconPair discoverTune: IconPair {
        material: "discover_tune"
        phosphor: "magic-wand"
    }
    readonly property IconPair dockToBottom: IconPair {
        material: "dock_to_bottom"
        phosphor: "tabs"
    }
    readonly property IconPair documentScanner: IconPair {
        material: "document_scanner"
        phosphor: "scan"
    }
    readonly property IconPair doorOpen: IconPair {
        material: "door_open"
        phosphor: "door-open"
    }
    readonly property IconPair download: IconPair {
        material: "download"
        phosphor: "download-simple"
    }
    readonly property IconPair earbuds: IconPair {
        material: "earbuds"
        phosphor: "headphones"
    }
    readonly property IconPair edit: IconPair {
        material: "edit"
        phosphor: "pen"
    }
    readonly property IconPair error: IconPair {
        material: "error"
        phosphor: "warning-circle"
    }
    readonly property IconPair expandLess: IconPair {
        material: "expand_less"
        phosphor: "caret-up"
    }
    readonly property IconPair expandMore: IconPair {
        material: "expand_more"
        phosphor: "caret-down"
    }
    readonly property IconPair explore: IconPair {
        material: "explore"
        phosphor: "navigation-arrow"
    }
    readonly property IconPair filterList: IconPair {
        material: "filter_list"
        phosphor: "funnel"
    }
    readonly property IconPair folder: IconPair {
        material: "folder"
        phosphor: "folder"
    }
    readonly property IconPair folderOpen: IconPair {
        material: "folder_open"
        phosphor: "folder-open"
    }
    readonly property IconPair formatColorFill: IconPair {
        material: "format_color_fill"
        phosphor: "palette"
    }
    readonly property IconPair genres: IconPair {
        material: "genres"
        phosphor: "vinyl-record"
    }
    readonly property IconPair graphicEq: IconPair {
        material: "graphic_eq"
        phosphor: "equalizer"
    }
    readonly property IconPair gridView: IconPair {
        material: "grid_view"
        phosphor: "grid-four"
    }
    readonly property IconPair hd: IconPair {
        material: "hd"
        phosphor: "film-reel"
    }
    readonly property IconPair headphones: IconPair {
        material: "headphones"
        phosphor: "headphones"
    }
    readonly property IconPair headsetMic: IconPair {
        material: "headset_mic"
        phosphor: "headset"
    }
    readonly property IconPair history: IconPair {
        material: "history"
        phosphor: "clock-counter-clockwise"
    }
    readonly property IconPair home: IconPair {
        material: "home"
        phosphor: "house"
    }
    readonly property IconPair hourglass: IconPair {
        material: "hourglass"
        phosphor: "hourglass"
    }
    readonly property IconPair image: IconPair {
        material: "image"
        phosphor: "image"
    }
    readonly property IconPair imagesmode: IconPair {
        material: "imagesmode"
        phosphor: "images"
    }
    readonly property IconPair info: IconPair {
        material: "info"
        phosphor: "info"
    }
    readonly property IconPair keep: IconPair {
        material: "keep"
        phosphor: "push-pin-simple"
    }
    readonly property IconPair keepOff: IconPair {
        material: "keep_off"
        phosphor: "push-pin-simple-slash"
    }
    readonly property IconPair key: IconPair {
        material: "key"
        phosphor: "key"
    }
    readonly property IconPair keyboard: IconPair {
        material: "keyboard"
        phosphor: "keyboard"
    }
    readonly property IconPair keyboardArrowDown: IconPair {
        material: "keyboard_arrow_down"
        phosphor: "caret-down"
    }
    readonly property IconPair keyboardArrowUp: IconPair {
        material: "keyboard_arrow_up"
        phosphor: "caret-up"
    }
    readonly property IconPair keyboardCapslock: IconPair {
        material: "keyboard_capslock"
        phosphor: "arrow-fat-line-up"
    }
    readonly property IconPair lan: IconPair {
        material: "lan"
        phosphor: "network"
    }
    readonly property IconPair language: IconPair {
        material: "language"
        phosphor: "translate"
    }
    readonly property IconPair layers: IconPair {
        material: "layers"
        phosphor: "stack"
    }
    readonly property IconPair link: IconPair {
        material: "link"
        phosphor: "link"
    }
    readonly property IconPair linkOff: IconPair {
        material: "link_off"
        phosphor: "link-break"
    }
    readonly property IconPair listAlt: IconPair {
        material: "list_alt"
        phosphor: "list-bullets"
    }
    readonly property IconPair locationOn: IconPair {
        material: "location_on"
        phosphor: "map-pin"
    }
    readonly property IconPair lock: IconPair {
        material: "lock"
        phosphor: "lock"
    }
    readonly property IconPair lockOpenRight: IconPair {
        material: "lock_open_right"
        phosphor: "lock-open"
    }
    readonly property IconPair lockPerson: IconPair {
        material: "lock_person"
        phosphor: "lock-key"
    }
    readonly property IconPair login: IconPair {
        material: "login"
        phosphor: "sign-in"
    }
    readonly property IconPair lyrics: IconPair {
        material: "lyrics"
        phosphor: "quotes"
    }
    readonly property IconPair memory: IconPair {
        material: "memory"
        phosphor: "cpu"
    }
    readonly property IconPair menu: IconPair {
        material: "menu"
        phosphor: "text-indent"
    }
    readonly property IconPair menuOpen: IconPair {
        material: "menu_open"
        phosphor: "text-outdent"
    }
    readonly property IconPair mic: IconPair {
        material: "mic"
        phosphor: "microphone"
    }
    readonly property IconPair micOff: IconPair {
        material: "mic_off"
        phosphor: "microphone-slash"
    }
    readonly property IconPair monitor: IconPair {
        material: "monitor"
        phosphor: "monitor"
    }
    readonly property IconPair mouse: IconPair {
        material: "mouse"
        phosphor: "mouse-simple"
    }
    readonly property IconPair movie: IconPair {
        material: "movie"
        phosphor: "film-slate"
    }
    readonly property IconPair musicNote: IconPair {
        material: "music_note"
        phosphor: "music-notes"
    }
    readonly property IconPair networkCheck: IconPair {
        material: "network_check"
        phosphor: "pulse"
    }
    readonly property IconPair networkWifi: IconPair {
        material: "network_wifi"
        phosphor: "wifi-high"
    }
    readonly property IconPair networkWifi1Bar: IconPair {
        material: "network_wifi_1_bar"
        phosphor: "wifi-low"
    }
    readonly property IconPair networkWifi1BarLocked: IconPair {
        material: "network_wifi_1_bar_locked"
        phosphor: "wifi-low"
    }
    readonly property IconPair networkWifi2Bar: IconPair {
        material: "network_wifi_2_bar"
        phosphor: "wifi-medium"
    }
    readonly property IconPair networkWifi2BarLocked: IconPair {
        material: "network_wifi_2_bar_locked"
        phosphor: "wifi-medium"
    }
    readonly property IconPair networkWifi3Bar: IconPair {
        material: "network_wifi_3_bar"
        phosphor: "wifi-high"
    }
    readonly property IconPair networkWifi3BarLocked: IconPair {
        material: "network_wifi_3_bar_locked"
        phosphor: "wifi-high"
    }
    readonly property IconPair networkWifiLocked: IconPair {
        material: "network_wifi_locked"
        phosphor: "wifi-high"
    }
    readonly property IconPair notes: IconPair {
        material: "notes"
        phosphor: "note"
    }
    readonly property IconPair notifications: IconPair {
        material: "notifications"
        phosphor: "bell"
    }
    readonly property IconPair notificationsActive: IconPair {
        material: "notifications_active"
        phosphor: "bell-ringing"
    }
    readonly property IconPair notificationsNone: IconPair {
        material: "notifications_none"
        phosphor: "bell"
    }
    readonly property IconPair notificationsOff: IconPair {
        material: "notifications_off"
        phosphor: "bell-slash"
    }
    readonly property IconPair notificationsUnread: IconPair {
        material: "notifications_unread"
        phosphor: "bell-ringing"
    }
    readonly property IconPair openInNew: IconPair {
        material: "open_in_new"
        phosphor: "arrow-square-out"
    }
    readonly property IconPair palette: IconPair {
        material: "palette"
        phosphor: "palette"
    }
    readonly property IconPair passkey: IconPair {
        material: "passkey"
        phosphor: "fingerprint"
    }
    readonly property IconPair pause: IconPair {
        material: "pause"
        phosphor: "pause"
    }
    readonly property IconPair pauseCircle: IconPair {
        material: "pause_circle"
        phosphor: "pause-circle"
    }
    readonly property IconPair person: IconPair {
        material: "person"
        phosphor: "user"
    }
    readonly property IconPair photoCamera: IconPair {
        material: "photo_camera"
        phosphor: "camera"
    }
    readonly property IconPair playArrow: IconPair {
        material: "play_arrow"
        phosphor: "play"
    }
    readonly property IconPair playCircle: IconPair {
        material: "play_circle"
        phosphor: "play-circle"
    }
    readonly property IconPair power: IconPair {
        material: "power"
        phosphor: "power"
    }
    readonly property IconPair powerSettingsCircle: IconPair {
        material: "power_settings_circle"
        phosphor: "power"
    }
    readonly property IconPair powerSettingsNew: IconPair {
        material: "power_settings_new"
        phosphor: "power"
    }
    readonly property IconPair printIcon: IconPair {
        material: "print"
        phosphor: "printer"
    }
    readonly property IconPair privacy: IconPair {
        material: "privacy"
        phosphor: "shield-check"
    }
    readonly property IconPair progressActivity: IconPair {
        material: "progress_activity"
        phosphor: "spinner"
    }
    readonly property IconPair publicIcon: IconPair {
        material: "public"
        phosphor: "globe"
    }
    readonly property IconPair questionMark: IconPair {
        material: "question_mark"
        phosphor: "question-mark"
    }
    readonly property IconPair radioButtonChecked: IconPair {
        material: "radio_button_checked"
        phosphor: "radio-button"
    }
    readonly property IconPair radioButtonUnchecked: IconPair {
        material: "radio_button_unchecked"
        phosphor: "radio-button"
    }
    readonly property IconPair rainy: IconPair {
        material: "rainy"
        phosphor: "cloud-rain"
    }
    readonly property IconPair refresh: IconPair {
        material: "refresh"
        phosphor: "arrow-clockwise"
    }
    readonly property IconPair repeat: IconPair {
        material: "repeat"
        phosphor: "repeat"
    }
    readonly property IconPair repeatOn: IconPair {
        material: "repeat_on"
        phosphor: "repeat"
    }
    readonly property IconPair repeatOneOn: IconPair {
        material: "repeat_one_on"
        phosphor: "repeat-once"
    }
    readonly property IconPair restartAlt: IconPair {
        material: "restart_alt"
        phosphor: "arrow-counter-clockwise"
    }
    readonly property IconPair rule: IconPair {
        material: "rule"
        phosphor: "list-checks"
    }
    readonly property IconPair save: IconPair {
        material: "save"
        phosphor: "floppy-disk"
    }
    readonly property IconPair schedule: IconPair {
        material: "schedule"
        phosphor: "clock"
    }
    readonly property IconPair screenRecord: IconPair {
        material: "screen_record"
        phosphor: "record"
    }
    readonly property IconPair search: IconPair {
        material: "search"
        phosphor: "magnifying-glass"
    }
    readonly property IconPair security: IconPair {
        material: "security"
        phosphor: "shield"
    }
    readonly property IconPair select: IconPair {
        material: "select"
        phosphor: "selection"
    }
    readonly property IconPair selectAll: IconPair {
        material: "select_all"
        phosphor: "selection-all"
    }
    readonly property IconPair selectWindow2: IconPair {
        material: "select_window_2"
        phosphor: "app-window"
    }
    readonly property IconPair send: IconPair {
        material: "send"
        phosphor: "paper-plane-tilt"
    }
    readonly property IconPair settings: IconPair {
        material: "settings"
        phosphor: "gear"
    }
    readonly property IconPair settingsEthernet: IconPair {
        material: "settings_ethernet"
        phosphor: "network"
    }
    readonly property IconPair showChart: IconPair {
        material: "show_chart"
        phosphor: "chart-line"
    }
    readonly property IconPair shuffle: IconPair {
        material: "shuffle"
        phosphor: "shuffle"
    }
    readonly property IconPair shuffleOn: IconPair {
        material: "shuffle_on"
        phosphor: "shuffle"
    }
    readonly property IconPair shutterSpeed: IconPair {
        material: "shutter_speed"
        phosphor: "aperture"
    }
    readonly property IconPair signalCellularAlt: IconPair {
        material: "signal_cellular_alt"
        phosphor: "cell-signal-high"
    }
    readonly property IconPair signalWifi0Bar: IconPair {
        material: "signal_wifi_0_bar"
        phosphor: "wifi-low"
    }
    readonly property IconPair skipNext: IconPair {
        material: "skip_next"
        phosphor: "skip-forward"
    }
    readonly property IconPair skipPrevious: IconPair {
        material: "skip_previous"
        phosphor: "skip-back"
    }
    readonly property IconPair sleep: IconPair {
        material: "sleep"
        phosphor: "moon"
    }
    readonly property IconPair sliders: IconPair {
        material: "sliders"
        phosphor: "sliders-horizontal"
    }
    readonly property IconPair smartphone: IconPair {
        material: "smartphone"
        phosphor: "device-mobile"
    }
    readonly property IconPair speaker: IconPair {
        material: "speaker"
        phosphor: "speaker-high"
    }
    readonly property IconPair speed: IconPair {
        material: "speed"
        phosphor: "speedometer"
    }
    readonly property IconPair splitSceneRight: IconPair {
        material: "split_scene_right"
        phosphor: "columns"
    }
    readonly property IconPair star: IconPair {
        material: "star"
        phosphor: "star"
    }
    readonly property IconPair stop: IconPair {
        material: "stop"
        phosphor: "stop"
    }
    readonly property IconPair stopCircle: IconPair {
        material: "stop_circle"
        phosphor: "stop-circle"
    }
    readonly property IconPair storage: IconPair {
        material: "storage"
        phosphor: "hard-drives"
    }
    readonly property IconPair sunny: IconPair {
        material: "sunny"
        phosphor: "sun"
    }
    readonly property IconPair swapHoriz: IconPair {
        material: "swap_horiz"
        phosphor: "swap"
    }
    readonly property IconPair sync: IconPair {
        material: "sync"
        phosphor: "arrows-clockwise"
    }
    readonly property IconPair tableChart: IconPair {
        material: "table_chart"
        phosphor: "table"
    }
    readonly property IconPair tableRows: IconPair {
        material: "table_rows"
        phosphor: "rows"
    }
    readonly property IconPair tablet: IconPair {
        material: "tablet"
        phosphor: "device-tablet"
    }
    readonly property IconPair terminal: IconPair {
        material: "terminal"
        phosphor: "terminal-window"
    }
    readonly property IconPair transitionChop: IconPair {
        material: "transition_chop"
        phosphor: "swap"
    }
    readonly property IconPair tune: IconPair {
        material: "tune"
        phosphor: "faders"
    }
    readonly property IconPair tv: IconPair {
        material: "tv"
        phosphor: "television"
    }
    readonly property IconPair tvDisplays: IconPair {
        material: "tv_displays"
        phosphor: "broadcast"
    }
    readonly property IconPair update: IconPair {
        material: "update"
        phosphor: "arrows-clockwise"
    }
    readonly property IconPair verifiedUser: IconPair {
        material: "verified_user"
        phosphor: "shield-check"
    }
    readonly property IconPair verticalAlignBottom: IconPair {
        material: "vertical_align_bottom"
        phosphor: "arrow-line-down"
    }
    readonly property IconPair verticalAlignCenter: IconPair {
        material: "vertical_align_center"
        phosphor: "arrows-in-line-vertical"
    }
    readonly property IconPair verticalAlignTop: IconPair {
        material: "vertical_align_top"
        phosphor: "arrow-line-up"
    }
    readonly property IconPair videocam: IconPair {
        material: "videocam"
        phosphor: "video-camera"
    }
    readonly property IconPair videoFile: IconPair {
        material: "video_file"
        phosphor: "file-video"
    }
    readonly property IconPair videogameAsset: IconPair {
        material: "videogame_asset"
        phosphor: "game-controller"
    }
    readonly property IconPair viewColumn: IconPair {
        material: "view_column"
        phosphor: "columns"
    }
    readonly property IconPair visibility: IconPair {
        material: "visibility"
        phosphor: "eye"
    }
    readonly property IconPair visibilityOff: IconPair {
        material: "visibility_off"
        phosphor: "eye-slash"
    }
    readonly property IconPair volumeDown: IconPair {
        material: "volume_down"
        phosphor: "speaker-low"
    }
    readonly property IconPair volumeMute: IconPair {
        material: "volume_mute"
        phosphor: "speaker-slash"
    }
    readonly property IconPair volumeOff: IconPair {
        material: "volume_off"
        phosphor: "speaker-x"
    }
    readonly property IconPair volumeUp: IconPair {
        material: "volume_up"
        phosphor: "speaker-high"
    }
    readonly property IconPair vpnLock: IconPair {
        material: "vpn_lock"
        phosphor: "shield-check"
    }
    readonly property IconPair wallArt: IconPair {
        material: "wall_art"
        phosphor: "frame-corners"
    }
    readonly property IconPair wallpaper: IconPair {
        material: "wallpaper"
        phosphor: "mountains"
    }
    readonly property IconPair warning: IconPair {
        material: "warning"
        phosphor: "warning"
    }
    readonly property IconPair watch: IconPair {
        material: "watch"
        phosphor: "watch"
    }
    readonly property IconPair waterDrop: IconPair {
        material: "water_drop"
        phosphor: "drop"
    }
    readonly property IconPair waves: IconPair {
        material: "waves"
        phosphor: "waves"
    }
    readonly property IconPair wbSunny: IconPair {
        material: "wb_sunny"
        phosphor: "sun"
    }
    readonly property IconPair wbTwilight: IconPair {
        material: "wb_twilight"
        phosphor: "sun-horizon"
    }
    readonly property IconPair webAsset: IconPair {
        material: "web_asset"
        phosphor: "app-window"
    }
    readonly property IconPair webAssetOff: IconPair {
        material: "web_asset_off"
        phosphor: "prohibit"
    }
    readonly property IconPair wifi: IconPair {
        material: "wifi"
        phosphor: "wifi-high"
    }
    readonly property IconPair wifiAdd: IconPair {
        material: "wifi_add"
        phosphor: "plugs-connected"
    }
    readonly property IconPair wifiOff: IconPair {
        material: "wifi_off"
        phosphor: "wifi-slash"
    }
    readonly property IconPair window: IconPair {
        material: "window"
        phosphor: "terminal-window"
    }
    readonly property IconPair workspaces: IconPair {
        material: "workspaces"
        phosphor: "squares-four"
    }

    function                   nameFor(iconId: string, setId: string): string {
        if (setId !== "phosphor" || iconId === "")
            return iconId;

        // Keep accepting raw strings from configuration and dynamic models.
        const key  = iconId.replace(/_([a-z0-9])/g, (_, letter) => letter.toUpperCase());
        const pair = key === "delete" || key === "print" || key === "public" ? root[`${key}Icon`] : root[key];
        return pair?.material === iconId ? pair.phosphor : iconId;
    }
}
