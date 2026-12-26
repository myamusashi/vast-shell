pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Modules.Drawers.QuickSettings.Pages.ColorPicker
import qs.Services.Capture
import qs.Services.QuickSettings
import qs.Services.Theme

ColumnLayout {
    id: root

    spacing: Appearance.spacing.normal
    onVisibleChanged: {
        if (!visible)
            panelState.reset();
    }

    ColorPickerPanelState {
        id: panelState
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: qsTr("Color Picker")
        }

        StyledRect {
            id: pickButton

            border.color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.35)
            border.width: 1
            color: pickMouse.containsMouse ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3PrimaryContainer
            implicitHeight: 28
            implicitWidth: pickButtonRow.implicitWidth + Appearance.padding.normal * 2
            radius: Appearance.rounding.full

            RowLayout {
                id: pickButtonRow

                anchors.centerIn: parent
                spacing: 4

                Icon {
                    color: pickMouse.containsMouse ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnPrimaryContainer
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: IconMap.colorize
                }

                StyledText {
                    color: pickMouse.containsMouse ? ColorsService.m3Colors.m3OnPrimary : ColorsService.m3Colors.m3OnPrimaryContainer
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    text: qsTr("Pick")
                }
            }

            MouseArea {
                id: pickMouse

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: ColorPickerService.openFromQuickSettings()
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        horizontalAlignment: Text.AlignHCenter
        padding: Appearance.padding.normal
        text: qsTr("No recent colors yet")
        visible: ColorPickerService.history.length === 0
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal
        visible: ColorPickerService.history.length > 0

        ColumnLayout {
            id: historyColumn

            Layout.alignment: Qt.AlignTop
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: Math.max(4, Math.round(Appearance.spacing.small / 2))

            Repeater {
                model: ColorPickerService.history
                delegate: ColorHistoryRow {
                    required property int index
                    required property var modelData

                    entry: modelData
                    expanded: panelState.expandedIndex === index
                    onConversionPicked: formatKey => panelState.copyConversion(index, formatKey)
                    onHoveredChanged: hovered => panelState.setHovered(index, hovered)
                    onQuickCopyRequested: ColorPickerService.copyHistoryColor(index)
                    onToggled: panelState.toggleExpanded(index)
                }
            }
        }

        ColorHoverPreview {
            entry: panelState.hoveredEntry
        }
    }
}
