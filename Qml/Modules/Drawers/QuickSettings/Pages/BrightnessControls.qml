pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Button
import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services
import qs.Services.Hyprland
import qs.Services.Theme

RowLayout {
    id: root

    readonly property bool multiDisplay: BrightnessService.displays.length > 1
    readonly property var  selectedDisplay: BrightnessService.displays.find(displayItem => displayItem.id === targetId) ?? null
    readonly property int  selectedIndex: targets.findIndex(targetItem => targetItem.value === targetId)
    readonly property var  targets: multiDisplay ? [
        {
            display: qsTr("All"),
            value: ""
        },
        ...BrightnessService.displays.map(displayItem => ({
                    display: displayItem.isInternal ? qsTr("Internal") : String(displayItem.name).split(" ")[0],
                    value: displayItem.id
                }))] : []

    property string        targetId: ""

    spacing: Appearance.spacing.normal

    Connections {

        function onDisplaysChanged() {
            if (root.targetId !== "" && !BrightnessService.displays.some(displayItem => displayItem.id === root.targetId))
                root.targetId = "";
        }

        target: BrightnessService
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 55
        color: "transparent"
        radius: Appearance.rounding.small

        border {
            color: ColorsService.m3Colors.m3Outline
            width: 2
        }

        RowLayout {

            anchors {
                fill: parent
                leftMargin: Appearance.margin.small
                rightMargin: Appearance.margin.small
            }

            StyledSlider {
                id: brightnessSlider

                Layout.fillWidth: true
                Layout.preferredHeight: 45
                icon: "brightness_5"
                iconSize: Appearance.fonts.size.large * 1.5
                to: BrightnessService.maxValue || 1
                value: brightnessSlider.pressed ? brightnessSlider.value : (root.selectedDisplay?.brightness ?? BrightnessService.value)
                onMoved: {
                    if (root.targetId === "")
                        BrightnessService.setBrightnessAll(brightnessSlider.value);
                    else
                        BrightnessService.setBrightnessForDisplay(root.targetId, brightnessSlider.value);
                }
            }

            SplitButton {
                id: splitButton

                Layout.alignment: Qt.AlignVCenter
                currentIndex: root.selectedIndex
                icon.name: "tv_displays"
                model: root.targets
                text: root.targets[root.selectedIndex]?.display ?? qsTr("All")
                textRole: "display"
                onMenuItemActivated: index => root.targetId = root.targets[index].value

                Tooltip {
                    anchorItem: splitButton
                    enabled: !splitButton.menuOpen
                    text: root.selectedDisplay ? qsTr("Brightness target: %1").arg(root.selectedDisplay.name) : qsTr("Select brightness display")
                }
            }
        }
    }

    FloatingButton {
        color: HyprsunsetService.isNightModeOn ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3Primary, 0.3)
        icon.color: HyprsunsetService.isNightModeOn ? ColorsService.m3Colors.m3OnPrimary : Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
        icon.name: "bedtime"
        tooltipText: HyprsunsetService.isNightModeOn ? qsTr("Disable night light") : qsTr("Enable night light")
        onClicked: HyprsunsetService.isNightModeOn ? HyprsunsetService.down() : HyprsunsetService.up()
    }
}
