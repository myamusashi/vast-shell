pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import QtMultimedia

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Wallpaper

Item {
    id: root

    required property int  cardIndex
    required property real closeness
    required property var  controller
    required property bool isCurrent
    required property var  modelData
    required property var  thumbnailAvailability
    required property real viewportWidth

    readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1.0
    readonly property real foldFraction: width > 0 ? visibleWidth / width : 0
    readonly property bool isVideo: MediaKindUtils.isVideo(modelData)
    readonly property real visibleWidth: Math.max(0, Math.min(x + width, viewportWidth) - Math.max(x, 0))

    signal                 activateRequested(var modelData)
    signal                 selectRequested(int index)

    z: closeness
    Component.onCompleted: {
        if (isCurrent && root.isVideo)
            controller.ensureThumbnail(modelData);
    }
    onIsCurrentChanged: {
        if (isCurrent && root.isVideo)
            controller.ensureThumbnail(modelData);
    }

    ClippingRectangle {
        id: card

        anchors.fill: parent
        color: "transparent"
        opacity: 0.85 + 0.15 * root.closeness
        radius: Appearance.rounding.normal
        visible: root.foldFraction > 0.01
        transform: Scale {
            origin.x: root.x < 0 ? root.width : 0
            xScale: root.foldFraction
        }

        Elevation {
            anchors.fill: parent
            level: root.closeness > 0.5 ? 3 : 0
            z: -1
        }

        Image {
            anchors.fill: parent
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
            source: root.visible && !root.isVideo ? "file://" + root.modelData : ""
            sourceSize: Qt.size(Math.ceil(360 * root.dpr), Math.ceil(240 * root.dpr))
            visible: !root.isVideo
        }

        Image {
            id: videoThumbnailCache

            anchors.fill: parent
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
            source: root.visible && root.thumbnailAvailability[root.modelData] ? "file://" + MediaKindUtils.videoThumbnailPathFor(root.modelData) + "?v=" + root.controller.thumbnailVersion : ""
            sourceSize: Qt.size(Math.ceil(360 * root.dpr), Math.ceil(240 * root.dpr))
            visible: root.isVideo && status === Image.Ready && !videoPreview.videoReady
            onStatusChanged: {
                if (status === Image.Error && root.isVideo && root.thumbnailAvailability[root.modelData])
                    root.controller.markThumbnail(root.modelData, false);
            }
        }

        Loader {
            id: videoPreview

            readonly property bool videoReady: active && (item?.videoReady ?? false) // qmllint disable missing-property

            active: root.isCurrent && root.isVideo && root.visible
            anchors.fill: parent
            asynchronous: false
            sourceComponent: Component {

                Item {
                    id: videoPreviewItem

                    readonly property bool videoReady: cardVideoPlayer.hasVideo && cardVideoPlayer.playbackState === MediaPlayer.PlayingState

                    anchors.fill: parent

                    MediaPlayer {
                        id: cardVideoPlayer

                        loops: MediaPlayer.Infinite
                        source: Qt.resolvedUrl(root.modelData)
                        videoOutput: cardVideoOutput
                        onErrorOccurred: (error, errorString) => {
                            console.warn("[WallpaperSelector] Card video error:", errorString);
                            videoPreview.active = false;
                        }
                        onMediaStatusChanged: {
                            if (mediaStatus === MediaPlayer.LoadedMedia)
                                play();
                            else if (mediaStatus === MediaPlayer.InvalidMedia)
                                videoPreview.active = false;
                        }
                    }

                    VideoOutput {
                        id: cardVideoOutput

                        anchors.fill: parent
                        endOfStreamPolicy: VideoOutput.KeepLastFrame
                        fillMode: VideoOutput.PreserveAspectCrop
                        visible: videoPreviewItem.videoReady
                    }
                }
            }
        }

        Rectangle {
            id: dimOverlay

            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.22 * (1 - root.closeness) + 0.3 * (1 - root.foldFraction))
            radius: card.radius
        }

        RippleMouseArea {
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!root.isCurrent)
                    root.selectRequested(root.cardIndex);
                else
                    root.activateRequested(root.modelData);
            }
        }

        Tooltip {
            anchorItem: card
            enabled: root.foldFraction > 0.5 && Boolean(root.modelData)
            position: Edges.Top
            text: {
                const name = root.modelData ? String(root.modelData).split("/").pop() : "";
                return root.isCurrent && name ? qsTr("%1 — Click to apply").arg(name) : name;
            }
        }
    }
}
