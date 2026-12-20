pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Capture
import qs.Services.Theme
import qs.Services.Wallpaper

StyledRect {
    id: root

    signal goBack
    signal openFile(string path)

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
                    text: qsTr("Recordings")
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: root.goBack()
            }
        }

        ListView {
            id: listView

            readonly property int rowHeight: 56

            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredHeight: count * rowHeight + Math.max(0, count - 1) * spacing
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            focus: true
            keyNavigationEnabled: true
            spacing: Appearance.spacing.small
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }
            delegate: StyledRect {
                id: delegateRoot

                required property int index
                required property var modelData

                property string       loadedVideoPath: ""
                property alias        thumbLoader: thumbLoader

                function              requestThumbnail(): void {
                    const path = modelData?.path ?? "";
                    if (path === loadedVideoPath)
                        return;
                    loadedVideoPath       = path;
                    thumbLoader.thumbPath = "";
                    if (path)
                        ThumbnailQueueService.generate(path, ThumbnailQueueService.pathFor(path, Paths.cacheDir + "/video-thumbnails"), null);
                }

                color: listView.currentIndex === index ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.15) : (delegateMouse.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.08) : "transparent")
                height: listView.rowHeight
                radius: Appearance.rounding.small
                width: listView.width
                Component.onCompleted: requestThumbnail()
                onModelDataChanged: requestThumbnail()

                Connections {

                    function onThumbnailReady(videoPath, thumbnailPath) {
                        if (videoPath !== delegateRoot.modelData.path)
                            return;
                        thumbLoader.thumbPath = thumbnailPath ? "file://" + thumbnailPath : "";
                    }

                    target: ThumbnailQueueService
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Appearance.margin.small
                    spacing: Appearance.spacing.small

                    Loader {
                        id: thumbLoader

                        property string thumbPath: ""

                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: 40
                        Layout.preferredWidth: 40
                        sourceComponent: StyledRect {
                            color: ColorsService.m3Colors.m3PrimaryContainer
                            implicitHeight: 40
                            implicitWidth: 40
                            radius: Appearance.rounding.small

                            Image {
                                id: thumbImage

                                readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1.0

                                anchors.centerIn: parent
                                asynchronous: true
                                cache: true
                                fillMode: Image.PreserveAspectCrop
                                height: 40
                                source: thumbLoader.thumbPath
                                sourceSize: Qt.size(Math.ceil(40 * dpr), Math.ceil(40 * dpr))
                                width: 40
                            }

                            Icon {
                                anchors.centerIn: parent
                                color: ColorsService.m3Colors.m3OnPrimaryContainer
                                font.pixelSize: 20
                                themedIcon: IconMap.playCircle
                                type: Icon.Material
                                visible: thumbImage.status !== Image.Ready && thumbImage.status !== Image.Loading
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            id: recordingNameText

                            Layout.fillWidth: true
                            color: listView.currentIndex === delegateRoot.index ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.Medium
                            text: delegateRoot.modelData.name

                            Tooltip {
                                anchorItem: recordingNameText
                                enabled: recordingNameText.truncated
                                text: recordingNameText.text
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            text: {
                                const ts = delegateRoot.modelData.created;
                                const d  = new Date(ts * 1000);
                                return d.toLocaleString("en-US", {
                                    month: "short",
                                    day: "numeric",
                                    hour: "numeric",
                                    minute: "2-digit"
                                });
                            }
                        }
                    }

                    Icon {
                        id: openExternalIcon

                        Layout.alignment: Qt.AlignVCenter
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.medium
                        themedIcon: IconMap.openInNew
                        type: Icon.Material

                        RippleMouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openFile(delegateRoot.modelData.path)
                        }

                        Tooltip {
                            anchorItem: openExternalIcon
                            text: qsTr("Open in video viewer")
                        }
                    }
                }

                RippleMouseArea {
                    id: delegateMouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        listView.currentIndex = delegateRoot.index;
                        root.openFile(delegateRoot.modelData.path);
                    }
                }
            }
            model: ScriptModel {
                values: [...CaptureHistoryService.screenrecordFiles]
            }
            Keys.onDownPressed: {
                if (listView.currentIndex < listView.count - 1)
                    listView.currentIndex++;
            }
            Keys.onReturnPressed: {
                const item = listView.model.get ? listView.model.get(listView.currentIndex) : listView.model[listView.currentIndex];
                if (item)
                    root.openFile(item.path);
            }
            Keys.onUpPressed: {
                if (listView.currentIndex > 0)
                    listView.currentIndex--;
            }
        }
    }
}
