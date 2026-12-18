pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base.DrawerComponents
import qs.Widgets

RowLayout {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property bool                  compactMode: false
    property var                   notchController: null

    Mpris {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    RecordIndicator {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
    }
}
