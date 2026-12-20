pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Button
import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Modules.Drawers.CaptureScreen.Screenshot
import qs.Modules.Drawers.CaptureScreen.Video
import qs.Services.Capture
import qs.Services.Theme

Item {
    id: root

    required property bool   opened

    readonly property string title: mode === 0 ? qsTr("Screen Recorder") : qsTr("Screenshot")
    readonly property string titleIcon: mode === 0 ? "screen_record" : "photo_camera"

    property int             mode: 0
    property int             screenshotPage: 0
    property int             videoPage: 0

    clip: true
    implicitHeight: {
        const content = captureLoader.item as ColumnLayout;
        return content ? content.implicitHeight + 2 * Appearance.spacing.small : 0;
    }
    onOpenedChanged: {
        if (opened)
            CaptureHistoryService.reloadFiles();
    }

    Loader {
        id: captureLoader

        active: root.opened || root.visible
        anchors.fill: parent
        asynchronous: true
        enabled: root.opened
        sourceComponent: ColumnLayout {
            anchors.fill: parent
            anchors.margins: Appearance.spacing.small
            spacing: Appearance.spacing.small

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(28, Appearance.spacing.small + Appearance.fonts.size.larger)

                RowLayout {
                    anchors.fill: parent
                    spacing: Appearance.spacing.small

                    Icon {
                        Layout.alignment: Qt.AlignVCenter
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.large
                        icon: root.titleIcon
                        type: Icon.Material
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        text: root.title
                    }

                    FloatingButton {
                        Layout.alignment: Qt.AlignVCenter
                        backgroundRadius: Appearance.rounding.normal
                        color: "transparent"
                        icon.color: ColorsService.m3Colors.m3OnSurface
                        icon.name: "close"
                        icon.size: Appearance.fonts.size.large
                        implicitHeight: 28
                        implicitWidth: 28
                        tooltipText: qsTr("Close")
                        onClicked: GlobalStates.isRecordingPanelOpen = false
                    }
                }
            }

            ConnectedButtonGroup {
                Layout.alignment: Qt.AlignHCenter
                currentIndex: root.mode
                model: [qsTr("Video"), qsTr("Screenshot")]
                onClicked: index => {
                    root.mode = index;
                    if (index === 1)
                        CaptureHistoryService.reloadFiles();
                }
            }

            StyledRect {
                Layout.fillWidth: true
                Layout.preferredHeight: Appearance.margin.normal + Appearance.fonts.size.normal
                color: ScreenRecorderService.isRecording ? Qt.alpha(ColorsService.m3Colors.m3Red, 0.15) : ColorsService.m3Colors.m3SurfaceContainerHighest
                radius: Appearance.rounding.small
                visible: root.mode === 0 && ScreenRecorderService.isRecording

                RowLayout {
                    spacing: Appearance.spacing.small

                    anchors {
                        fill: parent
                        leftMargin: Appearance.spacing.small
                        rightMargin: Appearance.spacing.small
                    }

                    Rectangle {
                        color: ColorsService.m3Colors.m3Red
                        implicitHeight: Appearance.spacing.small
                        implicitWidth: Appearance.spacing.small
                        radius: Appearance.padding.small
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: ScreenRecorderService.isRecording && !ScreenRecorderService.isPaused

                            PropertyAnimation {
                                duration: 600
                                to: 0.3
                            }

                            PropertyAnimation {
                                duration: 600
                                to: 1.0
                            }
                        }
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3Red
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        text: ScreenRecorderService.isPaused ? qsTr("Paused") : qsTr("Recording")
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.bold: true
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.normal
                        text: FormatTimeUtils.formatDuration(ScreenRecorderService.recordingElapsedSeconds)
                    }
                }
            }

            StackLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredHeight: root.mode === 0 ? videoStack.currentPageHeight : screenshotStack.currentPageHeight
                currentIndex: root.mode

                StackLayout {
                    id: videoStack

                    readonly property real currentPageHeight: children[currentIndex]?.implicitHeight ?? 0

                    currentIndex: root.videoPage

                    PageMain {
                        onOpenAudio: root.videoPage = 1
                        onOpenHistory: {
                            CaptureHistoryService.reloadFiles();
                            root.videoPage = 3;
                        }
                        onOpenSettings: root.videoPage = 2
                    }

                    PageAudio {
                        onGoBack: root.videoPage = 0
                    }

                    PageSettings {
                        onGoBack: root.videoPage = 0
                    }

                    PageHistory {
                        onGoBack: root.videoPage = 0
                        onOpenFile: path => CaptureHistoryService.openFile(path, true)
                    }
                }

                StackLayout {
                    id: screenshotStack

                    readonly property real currentPageHeight: children[currentIndex]?.implicitHeight ?? 0

                    currentIndex: root.screenshotPage

                    PageActions {
                        onOpenHistory: {
                            CaptureHistoryService.reloadFiles();
                            root.screenshotPage = 1;
                        }
                    }

                    PageCaptures {
                        onGoBack: root.screenshotPage = 0
                        onOpenFile: path => CaptureHistoryService.openFile(path, false)
                    }
                }
            }
        }
    }
}
