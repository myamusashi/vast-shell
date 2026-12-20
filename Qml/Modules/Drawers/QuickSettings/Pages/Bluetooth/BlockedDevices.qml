pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Bluetooth
import qs.Services.Theme
import qs.Core.Utils

ColumnLayout {
    spacing: Math.round(Appearance.spacing.small * 0.5)
    visible: BluetoothService.hasBlocked
    clip: true

    StyledText {
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.normal
        font.weight: Font.DemiBold
        text: qsTr("Blocked devices")
    }

    Repeater {
        model: BluetoothService.blockedDevices
        delegate: WrapperRectangle {
            id: blockedDelegate

            required property var modelData

            Layout.fillWidth: true
            color: "transparent"
            margin: Appearance.margin.small
            radius: Appearance.rounding.large

            RowLayout {
                spacing: Appearance.spacing.small

                anchors {
                    left: parent.left
                    margins: Appearance.margin.small
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: 28
                    color: Qt.alpha(ColorsService.m3Colors.m3Error, 0.12)
                    radius: Appearance.rounding.small

                    Icon {
                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3Error
                        font.pixelSize: Appearance.fonts.size.large
                        themedIcon: IconMap.block
                    }
                }

                StyledText {
                    id: deviceNameText

                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    text: BluetoothService.displayName(blockedDelegate.modelData)

                    Tooltip {
                        anchorItem: deviceNameText
                        enabled: deviceNameText.truncated
                        text: deviceNameText.text
                    }
                }

                FloatingButton {
                    backgroundRadius: Appearance.rounding.normal
                    color: "transparent"
                    icon.name: "block"
                    implicitHeight: 28
                    implicitWidth: 28
                    tooltipText: qsTr("Unblock device")
                    onClicked: blockedDelegate.modelData.blocked = false
                }
            }
        }
    }
}
