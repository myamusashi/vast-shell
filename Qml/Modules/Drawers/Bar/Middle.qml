pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Drawer
import qs.Widgets.Bar
import qs.Widgets.Bar.Mpris

RowLayout {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property bool                  compactMode: false
    property var                   notchController: null

    MprisWidget {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    RecordIndicatorWidget {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }
}
