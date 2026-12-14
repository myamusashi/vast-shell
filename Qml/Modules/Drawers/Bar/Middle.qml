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

    Mpris {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        screenBorder: root.screenBorder
    }

    RecordIndicator {
        Layout.alignment: Qt.AlignVCenter
    }
}
