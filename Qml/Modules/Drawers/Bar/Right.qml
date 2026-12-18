pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Widgets as Wid

RowLayout {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property bool                  compactMode: false
    property var                   notchController: null

    Wid.Clock {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
        notchController: root.notchController
    }

    Wid.NotificationDots {
        Layout.alignment: Qt.AlignVCenter
        notchController: root.notchController
    }

    Wid.Tray {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    Wid.KdeConnect {
        Layout.alignment: Qt.AlignVCenter
    }

    Wid.Battery {
        Layout.alignment: Qt.AlignVCenter
        heightBattery: Math.max(12, Math.min(18, Math.round(root.height * 0.54)))
        widthBattery: Math.round(heightBattery * 2)
    }

    Wid.Sound {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
    }

    Wid.Privacy {
        Layout.alignment: Qt.AlignVCenter
        visible: Configs.privacy.enablePrivacyIndicator
    }
}
