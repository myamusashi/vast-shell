pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services

ColumnLayout {
    id: root

    readonly property var  audioSink: Pipewire.defaultAudioSink?.audio ?? null
    readonly property bool batteryAvailable: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property bool isMuted: audioSink?.muted ?? false
    readonly property real volumeValue: audioSink ? Math.min(1.0, Math.max(0.0, audioSink.volume)) : 0

    signal                 interactionCompleted

    activeFocusOnTab: false
    focus: false
    spacing: Appearance.spacing.normal

    // Date & Battery Header
    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                color: Colours.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                text: Qt.formatDateTime(Time.date, "dddd")
            }

            StyledText {
                color: Colours.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: Qt.formatDateTime(Time.date, "d MMMM yyyy")
            }
        }

        StyledRect {
            color: Colours.m3Colors.m3PrimaryContainer
            implicitHeight: 30
            implicitWidth: batteryLabel.implicitWidth + Appearance.padding.normal * 2
            radius: Appearance.rounding.full
            visible: root.batteryAvailable

            StyledText {
                id: batteryLabel

                anchors.centerIn: parent
                color: Colours.m3Colors.m3OnPrimaryContainer
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.DemiBold
                text: Battery.charging ? qsTr("%1% · Charging").arg(Battery.percentage) : `${Battery.percentage}%`
            }
        }
    }

    // Weather Summary Card
    StyledRect {
        Layout.fillWidth: true
        color: Colours.m3Colors.m3SurfaceContainer
        implicitHeight: weatherCol.implicitHeight + Appearance.padding.normal * 2
        radius: Appearance.rounding.normal
        visible: Weather.hasData

        ColumnLayout {
            id: weatherCol

            spacing: Appearance.spacing.small

            anchors {
                left: parent.left
                margins: Appearance.padding.normal
                right: parent.right
                top: parent.top
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.normal

                Icon {
                    color: Colours.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.extraLarge * 1.4
                    icon: Weather.weatherIcon
                    type: Icon.Weather
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: Colours.m3Colors.m3OnSurface
                            font.pixelSize: Appearance.fonts.size.larger
                            font.weight: Font.DemiBold
                            text: `${Weather.temperature}°`
                        }

                        StyledText {
                            color: Colours.m3Colors.m3Secondary
                            font.pixelSize: Appearance.fonts.size.normal
                            text: `${Weather.temperatureMax}° / ${Weather.temperatureMin}°`
                        }
                    }

                    StyledText {
                        color: Colours.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        text: Weather.weatherCondition
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.normal

                StyledText {
                    Layout.fillWidth: true
                    color: Colours.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("Feels like %1°").arg(Weather.feelsLike)
                }

                StyledText {
                    color: Colours.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("Humidity %1%").arg(Weather.humidity)
                }

                StyledText {
                    color: Colours.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("UV %1").arg(Weather.uvIndex)
                }
            }
        }
    }

    // Quick Controls Card
    StyledRect {
        Layout.fillWidth: true
        color: Colours.m3Colors.m3SurfaceContainer
        implicitHeight: controlsCol.implicitHeight + Appearance.padding.normal * 2
        radius: Appearance.rounding.normal

        ColumnLayout {
            id: controlsCol

            spacing: Appearance.spacing.normal

            anchors {
                left: parent.left
                margins: Appearance.padding.normal
                right: parent.right
                top: parent.top
            }

            // Volume Control
            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small
                visible: root.audioSink !== null

                FloatingButton {
                    color: root.isMuted ? Colours.m3Colors.m3ErrorContainer : Colours.m3Colors.m3SurfaceContainerHighest
                    icon.color: root.isMuted ? Colours.m3Colors.m3OnErrorContainer : Colours.m3Colors.m3OnSurface
                    icon.name: root.isMuted ? "volume_off" : (root.volumeValue > 0.5 ? "volume_up" : "volume_down")
                    size: "small"
                    tooltipText: root.isMuted ? qsTr("Unmute") : qsTr("Mute")
                    onClicked: {
                        if (root.audioSink)
                            root.audioSink.muted = !root.audioSink.muted;
                        root.interactionCompleted();
                    }
                }

                StyledSlide {
                    Layout.fillWidth: true
                    activeFocusOnTab: false
                    focus: false
                    from: 0
                    showValuePopup: false
                    to: 100
                    value: Math.round(root.volumeValue * 100)
                    valueHeight: StyledSlide.ContainerSize.S
                    onMoved: {
                        if (root.audioSink) {
                            root.audioSink.volume = value / 100;
                            if (root.audioSink.muted && value > 0)
                                root.audioSink.muted = false;
                        }
                    }
                    onPressedChanged: {
                        if (!pressed)
                            root.interactionCompleted();
                    }
                }

                StyledText {
                    Layout.preferredWidth: 36
                    color: Colours.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignRight
                    text: `${Math.round(root.volumeValue * 100)}%`
                }
            }

            // Brightness Control
            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small
                visible: Brightness.available

                Icon {
                    color: Colours.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.large
                    icon: "brightness_6"
                }

                StyledSlide {
                    Layout.fillWidth: true
                    activeFocusOnTab: false
                    focus: false
                    from: 5
                    showValuePopup: false
                    to: 100
                    value: Brightness.value
                    valueHeight: StyledSlide.ContainerSize.S
                    onMoved: Brightness.setBrightness(Math.round(value))
                    onPressedChanged: {
                        if (!pressed)
                            root.interactionCompleted();
                    }
                }

                StyledText {
                    Layout.preferredWidth: 36
                    color: Colours.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignRight
                    text: `${Brightness.value}%`
                }
            }
        }
    }
}
