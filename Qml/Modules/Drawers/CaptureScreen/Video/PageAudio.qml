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
            color: "transparent"
            radius: Appearance.rounding.small

            RowLayout {
                spacing: Appearance.spacing.small

                anchors {
                    fill: parent
                    leftMargin: Appearance.spacing.small
                }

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
                    text: qsTr("Audio Input")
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
            contentHeight: columnLayout.implicitHeight
            contentWidth: width
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: columnLayout

                spacing: Appearance.padding.small
                width: flickable.width

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    leftPadding: Appearance.margin.smaller
                    text: qsTr("Microphones")
                    topPadding: Appearance.padding.small
                }

                Repeater {
                    model: ScreenRecorderService.sources()
                    delegate: AudioDeviceItem {
                        required property var modelData

                        audioDescription: modelData.description || modelData.name
                        audioName: modelData.name
                        iconName: "mic"
                        isSelected: modelData.name === ScreenRecorderService.audioDevice
                        onSelect: name => {
                            ScreenRecorderService.audioDevice  = name;
                            ScreenRecorderService.audioDeviceDescription = modelData.description || modelData.name;
                            ScreenRecorderService.includeAudio = true;
                            root.goBack();
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Appearance.margin.smaller
                    Layout.preferredHeight: 1
                    Layout.rightMargin: Appearance.margin.smaller
                    color: Qt.alpha(ColorsService.m3Colors.m3Outline, 0.15)
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    leftPadding: Appearance.margin.smaller
                    text: qsTr("Desktop Audio")
                    topPadding: Appearance.padding.small
                }

                Repeater {
                    model: ScreenRecorderService.monitors()
                    delegate: AudioDeviceItem {
                        required property var modelData

                        audioDescription: modelData.description || modelData.name
                        audioName: modelData.name
                        iconName: "speaker"
                        isSelected: modelData.name === ScreenRecorderService.audioDevice
                        onSelect: name => {
                            ScreenRecorderService.audioDevice  = name;
                            ScreenRecorderService.audioDeviceDescription = modelData.description || modelData.name;
                            ScreenRecorderService.includeAudio = true;
                            root.goBack();
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Appearance.margin.smaller
                    Layout.preferredHeight: 1
                    Layout.rightMargin: Appearance.margin.smaller
                    color: Qt.alpha(ColorsService.m3Colors.m3Outline, 0.15)
                }

                AudioDeviceItem {
                    audioDescription: qsTr("No Audio")
                    audioName: ""
                    iconName: "mic_off"
                    isSelected: !ScreenRecorderService.includeAudio
                    onSelect: {
                        ScreenRecorderService.audioDevice  = "";
                        ScreenRecorderService.audioDeviceDescription = "";
                        ScreenRecorderService.includeAudio = false;
                        root.goBack();
                    }
                }
            }
        }
    }
}
