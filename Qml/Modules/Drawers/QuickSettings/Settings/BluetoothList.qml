pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Core.Configs
import qs.Components.Popup

import "Bluetooth" as BT

ZoomPopup {
    id: root

    clipContent: true
    contentMargin: Appearance.margin.normal
    enableScroll: false
    content: ColumnLayout {
        spacing: Appearance.spacing.small
        width: Math.max(0, root.width - root.contentMargin * 2)

        BT.Header {}

        BT.AdapterControls {
            isVisible: root.isVisible
        }

        ScrollView {
            id: deviceScroll

            readonly property int maxListHeight: Math.max(120, Math.min(320, Math.floor((root.hostItem ? root.hostItem.height : 480) * 0.85) - 180))

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(deviceColumn.implicitHeight, maxListHeight)
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical.policy: ScrollBar.AsNeeded
            clip: true
            contentWidth: availableWidth

            ColumnLayout {
                id: deviceColumn

                spacing: Appearance.spacing.small
                width: deviceScroll.availableWidth
                clip: true

                BT.PairedDevices {
                    Layout.fillWidth: true
                }

                BT.AvailableDevices {
                    Layout.fillWidth: true
                }

                BT.BlockedDevices {
                    Layout.fillWidth: true
                }
            }
        }
    }
}
