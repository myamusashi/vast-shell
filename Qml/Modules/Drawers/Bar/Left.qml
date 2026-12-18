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

    OsText {
        Layout.alignment: Qt.AlignVCenter
        Layout.rightMargin: 6
    }

    Workspaces {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    WorkspaceName {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
    }
}
