pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Widgets.Bar
import qs.Widgets.Bar.Tray
import qs.Components.Drawer

RowLayout {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property bool                  compactMode: false
    property var                   notchController: null

    ClockWidget {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
        notchController: root.notchController
    }

    NotificationDotsWidget {
        Layout.alignment: Qt.AlignVCenter
        notchController: root.notchController
    }

    SystemUsageWidget {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    TrayWidget {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    KdeConnectWidget {
        Layout.alignment: Qt.AlignVCenter
    }

    BatteryWidget {
        Layout.alignment: Qt.AlignVCenter
        heightBattery: Math.max(12, Math.min(18, Math.round(root.height * 0.54)))
        widthBattery: Math.round(heightBattery * 2)
    }

    SoundWidget {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    PrivacyWidget {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }
}
