pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Capture
import qs.Services.Theme
import qs.Core.Utils

StyledRect {
    id: root

    signal goBack

    clip: true
    color: "transparent"
    implicitHeight: pageLayout.implicitHeight
    radius: 0

    ColumnLayout {
        id: pageLayout

        anchors.fill: parent
        spacing: Appearance.spacing.small

        StyledRect {
            Layout.fillWidth: true
            Layout.preferredHeight: Appearance.margin.normal + Appearance.fonts.size.normal
            color: backButtonMouseArea.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.08) : "transparent"
            radius: Appearance.rounding.small

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Appearance.spacing.small
                spacing: Appearance.spacing.small

                Icon {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.arrowBack
                    type: Icon.Material
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: qsTr("Settings")
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            RippleMouseArea {
                id: backButtonMouseArea

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: root.goBack()
            }
        }

        Flickable {
            id: flickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredHeight: contentHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: settingsColumn.implicitHeight
            contentWidth: width
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: settingsColumn

                spacing: Appearance.spacing.normal
                width: flickable.width

                SettingSection {
                    label: qsTr("Frame Rate")
                    model: [
                        {
                            text: "30 FPS",
                            value: 30
                        },
                        {
                            text: "60 FPS",
                            value: 60
                        },
                        {
                            text: "120 FPS",
                            value: 120
                        }
                    ]
                    selectedValue: ScreenRecorderService.maxFps
                    onSelected: value => ScreenRecorderService.maxFps = value
                }

                SettingSection {
                    label: qsTr("Quality")
                    model: [
                        {
                            text: qsTr("Medium"),
                            value: "medium"
                        },
                        {
                            text: qsTr("High"),
                            value: "high"
                        },
                        {
                            text: qsTr("Very High"),
                            value: "very_high"
                        },
                        {
                            text: qsTr("Ultra"),
                            value: "ultra"
                        }
                    ]
                    selectedValue: ScreenRecorderService.quality
                    onSelected: value => ScreenRecorderService.quality = value
                }

                SettingSection {
                    label: qsTr("Video Codec")
                    model: [
                        {
                            text: "Auto",
                            value: ""
                        },
                        {
                            text: "H.264",
                            value: "h264"
                        },
                        {
                            text: "HEVC",
                            value: "hevc"
                        },
                        {
                            text: "VP8",
                            value: "vp8"
                        },
                        {
                            text: "VP9",
                            value: "vp9"
                        },
                        {
                            text: "AV1",
                            value: "av1"
                        }
                    ]
                    selectedValue: ScreenRecorderService.videoCodec
                    onSelected: value => ScreenRecorderService.videoCodec = value
                }

                SettingSection {
                    label: qsTr("Audio Codec")
                    model: [
                        {
                            text: "Auto",
                            value: ""
                        },
                        {
                            text: "AAC",
                            value: "aac"
                        },
                        {
                            text: "MP3",
                            value: "mp3"
                        },
                        {
                            text: "Opus",
                            value: "opus"
                        }
                    ]
                    selectedValue: ScreenRecorderService.audioCodec
                    onSelected: value => ScreenRecorderService.audioCodec = value
                }

                SettingSection {
                    extraActive: item => {
                        switch (item.value) {
                        case "cursor":
                            return ScreenRecorderService.showCursor;
                        case "lowPower":
                            return ScreenRecorderService.lowPower;
                        default:
                            return false;
                        }
                    }
                    label: qsTr("Toggles")
                    model: [
                        {
                            text: qsTr("Show Cursor"),
                            value: "cursor"
                        },
                        {
                            text: qsTr("Low Power"),
                            value: "lowPower"
                        }
                    ]
                    selectedValue: ""
                    onSelected: value => {
                        switch (value) {
                        case "cursor":
                            ScreenRecorderService.showCursor = !ScreenRecorderService.showCursor;
                            break;
                        case "lowPower":
                            ScreenRecorderService.lowPower = !ScreenRecorderService.lowPower;
                            break;
                        }
                    }
                }
            }
        }
    }

    component SettingSection: ColumnLayout {
        id: section

        required property string label
        required property var    model
        required property var    selectedValue

        property var             extraActive: null

        signal                   selected(var value)

        spacing: Appearance.spacing.small

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: section.label
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.small
            columns: 2
            rowSpacing: Appearance.spacing.small

            Repeater {
                model: section.model
                delegate: StyledRect {
                    id: optionDelegate

                    required property var  modelData

                    readonly property bool active: section.extraActive ? section.extraActive(modelData) : section.selectedValue === value // qmllint disable
                    readonly property var  value: optionDelegate.modelData.value ?? optionDelegate.modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    Layout.preferredHeight: 40
                    color: optionDelegate.active ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.2) : (pillMouse.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.08) : "transparent")
                    radius: Appearance.rounding.small

                    StyledText {

                        anchors {
                            left: parent.left
                            leftMargin: Appearance.margin.small
                            right: parent.right
                            rightMargin: Appearance.margin.small
                            verticalCenter: parent.verticalCenter
                        }

                        color: optionDelegate.active ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: optionDelegate.active ? Font.DemiBold : Font.Normal
                        horizontalAlignment: Text.AlignHCenter
                        text: optionDelegate.modelData.text ?? optionDelegate.modelData
                    }

                    RippleMouseArea {
                        id: pillMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: section.selected(optionDelegate.value)
                    }
                }
            }
        }
    }
}
