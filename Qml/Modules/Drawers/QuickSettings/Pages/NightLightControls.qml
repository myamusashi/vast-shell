pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Hyprland
import qs.Services.Theme

ColumnLayout {
    id: root

    spacing: Appearance.spacing.normal

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            text: qsTr("Night Light")
        }

        StyledSwitch {
            Accessible.name: qsTr("Night Light")
            Layout.preferredHeight: 32
            Layout.preferredWidth: 52
            checked: HyprsunsetService.isNightModeOn
            onToggled: {
                if (checked)
                    HyprsunsetService.up();
                else
                    HyprsunsetService.down();
            }
        }
    }

    ColumnLayout {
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
                text: qsTr("Temperature")
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("%1K").arg(temperatureSlider.temperatureValue)
            }
        }

        Slider {
            id: temperatureSlider

            readonly property real availableTrackSize: availableWidth - handleGap * 2
            readonly property real handleGap: 6
            readonly property real handleSize: pressed ? 6 : 8
            readonly property int  temperatureValue: Math.round(HyprsunsetService.maxTemperature - value)
            readonly property real trackOuterRadius: Math.min(Math.max(0, trackSize * 0.5), Appearance.rounding.smallToken)
            readonly property real trackSize: height - 15

            Accessible.name: qsTr("Color temperature")
            Layout.fillWidth: true
            bottomPadding: 0
            from: 0
            hoverEnabled: true
            implicitHeight: StyledSlider.ContainerSize.M
            implicitWidth: 200
            leftPadding: 0
            padding: 0
            rightPadding: 0
            stepSize: HyprsunsetService.temperatureStep
            to: HyprsunsetService.maxTemperature - HyprsunsetService.minTemperature
            topPadding: 0
            onMoved: HyprsunsetService.setTemperature(temperatureSlider.temperatureValue)
            Binding on value {
                restoreMode: Binding.RestoreNone
                value: HyprsunsetService.maxTemperature - HyprsunsetService.temperature
                when: !temperatureSlider.pressed
            }
            background: Item {
                height: temperatureSlider.availableHeight
                implicitHeight: temperatureSlider.implicitHeight
                implicitWidth: temperatureSlider.implicitWidth
                width: temperatureSlider.availableWidth
                x: temperatureSlider.leftPadding
                y: temperatureSlider.topPadding

                StyledRect {
                    anchors.verticalCenter: parent.verticalCenter
                    height: temperatureSlider.trackSize
                    radius: temperatureSlider.trackOuterRadius
                    width: parent.width
                    gradient: Gradient {
                        orientation: Gradient.Horizontal

                        GradientStop {
                            color: "#4C8DFF"
                            position: 0.0
                        }

                        GradientStop {
                            color: "#9CC3FF"
                            position: 0.22
                        }

                        GradientStop {
                            color: "#FFF8F0"
                            position: 0.39
                        }

                        GradientStop {
                            color: "#FFD194"
                            position: 0.61
                        }

                        GradientStop {
                            color: "#FF9436"
                            position: 0.78
                        }

                        GradientStop {
                            color: "#E63926"
                            position: 1.0
                        }
                    }
                }
            }
            handle: StyledRect {
                id: temperatureHandle

                border.color: ColorsService.m3Colors.m3OnSurface
                border.width: 2
                color: ColorsService.m3Colors.m3Surface
                height: temperatureSlider.height
                radius: Appearance.rounding.full
                width: temperatureSlider.handleSize
                x: temperatureSlider.leftPadding + temperatureSlider.handleGap + (temperatureSlider.visualPosition * temperatureSlider.availableTrackSize) - width / 2
                y: temperatureSlider.topPadding + (temperatureSlider.availableHeight - height) / 2
                Behavior on width {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }

                FocusRing {
                    active: temperatureSlider.enabled && temperatureSlider.visualFocus
                    outerOffset: 2
                    radius: Appearance.rounding.full
                }

                StateLayer {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurface
                    height: parent.height + 8
                    layerEnabled: temperatureSlider.enabled
                    layerFocused: temperatureSlider.visualFocus
                    layerHovered: temperatureSlider.hovered
                    layerPressed: temperatureSlider.pressed
                    radius: Appearance.rounding.full
                    width: 24
                    z: -1
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: temperatureSlider.pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                onPressed: mouse => {
                    mouse.accepted = false;
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Cool (%1K)").arg(HyprsunsetService.maxTemperature)
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Warm (%1K)").arg(HyprsunsetService.minTemperature)
            }
        }
    }
}
