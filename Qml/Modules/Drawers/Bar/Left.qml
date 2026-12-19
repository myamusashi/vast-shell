import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Drawer
import qs.Widgets.Bar
import qs.Widgets.Bar.Workspace

RowLayout {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    property bool                  compactMode: false
    property var                   notchController: null

    DistroIconWidget {
        Layout.alignment: Qt.AlignVCenter
        Layout.rightMargin: 6
    }

    WorkspacesWidget {
        Layout.alignment: Qt.AlignVCenter
        monitor: root.monitor
        notchController: root.notchController
        screenBorder: root.screenBorder
    }

    ActiveAppWidget {
        Layout.alignment: Qt.AlignVCenter
        compactMode: root.compactMode
    }
}
