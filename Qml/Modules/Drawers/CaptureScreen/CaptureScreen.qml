pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Button
import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Components.Drawer
import qs.Modules.Drawers.CaptureScreen.Screenshot
import qs.Modules.Drawers.CaptureScreen.Video
import qs.Services.Capture
import qs.Services.Theme

Drawer {
    id: root

    readonly property real   bottomClearance: GlobalStates.reservedBottomSpace + root.dockSpacing
    readonly property real   dockSpacing: Appearance.spacing.normal
    readonly property bool   shown: FocusedMonitorState.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable
    readonly property string title: mode === 0 ? qsTr("Screen Recorder") : qsTr("Screenshot")
    readonly property string titleIcon: mode === 0 ? "screen_record" : "photo_camera"

    property int             mode: 0
    property int             screenshotPage: 0
    property int             videoPage: 0

    function                 openCaptureFile(path, isVideo) {
        const app = isVideo ? Configs.generals.apps.videoViewer : Configs.generals.apps.imageViewer;
        if (app === "")
            return;
        Quickshell.execDetached({
            command: [app, path]
        });
    }

    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: Math.round(Math.max(Math.min(300, parentHoleWidth), Math.min(380, parentHoleWidth * 0.24)))
    edge: Qt.RightEdge
    filletRadius: 40
    length: Math.round(Math.min(380, Math.max(0, Math.floor(parentHoleHeight - filletRadius * 2 - root.bottomClearance))))
    open: shown && GlobalStates.isRecordingPanelOpen
    yOffset: Math.max(-(parentHoleHeight - height) / 2, (parentHoleHeight - height) / 2 - root.bottomClearance)
    onOpenChanged: {
        if (open)
            CaptureHistoryService.reloadFiles();
    }

    Loader {
        active: root.visible
        anchors.fill: parent
        asynchronous: true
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
                currentIndex: root.mode

                StackLayout {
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
                        onOpenFile: path => root.openCaptureFile(path, true)
                    }
                }

                StackLayout {
                    currentIndex: root.screenshotPage

                    PageActions {
                        onOpenHistory: {
                            CaptureHistoryService.reloadFiles();
                            root.screenshotPage = 1;
                        }
                    }

                    PageCaptures {
                        onGoBack: root.screenshotPage = 0
                        onOpenFile: path => root.openCaptureFile(path, false)
                    }
                }
            }
        }
    }
}
