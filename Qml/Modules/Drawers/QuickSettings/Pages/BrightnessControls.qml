pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Theme

ColumnLayout {
    spacing: Appearance.spacing.normal

    BrightnessRow {
        brightness: BrightnessService.value
        label: qsTr("All")
        visible: displaySliders.count > 0
        onAdjusted: value => BrightnessService.setBrightnessAll(value)
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurface
        text: qsTr("No brightness control available")
        visible: displaySliders.count === 0
    }

    Repeater {
        id: displaySliders

        model: ScriptModel {
            // Keep the slider delegates when a brightness update refreshes the display data.
            values: BrightnessService.displays.map(display => display.id)
        }
        delegate: BrightnessRow {
            id: displayControl

            required property string modelData

            readonly property var    display: BrightnessService.displays.find(display => display.id === modelData) ?? null

            brightness: display?.brightness ?? 0
            enabled: display !== null
            label: display?.name || modelData
            onAdjusted: value => BrightnessService.setBrightnessForDisplay(displayControl.modelData, value)
        }
    }

    component BrightnessRow: ColumnLayout {
        id: row

        required property int    brightness
        required property string label

        signal                   adjusted(int value)

        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                color: ColorsService.m3Colors.m3OnSurface
                horizontalAlignment: Text.AlignLeft
                text: row.label
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("%1%").arg(Math.round(slider.value))
            }
        }

        StyledSlider {
            id: slider

            Accessible.name: row.label
            Layout.fillWidth: true
            showValuePopup: false
            to: BrightnessService.maxValue
            onMoved: row.adjusted(slider.value)
            Binding on value {
                restoreMode: Binding.RestoreNone
                value: row.brightness
                when: !slider.pressed
            }
        }
    }
}
