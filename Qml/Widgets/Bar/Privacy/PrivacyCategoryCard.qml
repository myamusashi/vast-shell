pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import M3Shapes

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Audio
import qs.Services.Theme

Rectangle {
    id: root

    required property var      entries
    required property string   kind

    readonly property color    accentColor: {
        if (root.kind === "camera")
            return ColorsService.m3Colors.m3Error;
        if (root.kind === "screenshare")
            return ColorsService.m3Colors.m3Secondary;
        if (root.kind === "audioIn")
            return ColorsService.m3Colors.m3Tertiary;
        return ColorsService.m3Colors.m3Primary;
    }
    readonly property IconPair categoryIcon: {
        if (root.kind === "camera")
            return IconMap.videocam;
        if (root.kind === "screenshare")
            return IconMap.cast;
        if (root.kind === "audioIn")
            return IconMap.mic;
        return IconMap.volumeUp;
    }
    readonly property string   categoryTitle: {
        if (root.kind === "camera")
            return qsTr("Camera");
        if (root.kind === "screenshare")
            return qsTr("Screen share");
        if (root.kind === "audioIn")
            return qsTr("Microphone");
        return qsTr("Speaker");
    }
    readonly property int      entryCount: root.entries ? root.entries.length : 0

    border.color: ColorsService.m3Colors.m3OutlineVariant
    border.width: 1
    color: ColorsService.m3Colors.m3SurfaceContainerLow
    implicitHeight: cardColumn.implicitHeight + Appearance.padding.normal * 2
    radius: Appearance.rounding.normal

    ColumnLayout {
        id: cardColumn

        anchors {
            left: parent.left
            margins: Appearance.padding.normal
            right: parent.right
            top: parent.top
        }

        spacing: Appearance.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Icon {
                Layout.alignment: Qt.AlignVCenter
                color: root.accentColor
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: root.categoryIcon
                type: Icon.Material
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                text: root.categoryTitle
            }

            StyledRect {
                Layout.alignment: Qt.AlignVCenter
                color: Qt.alpha(root.accentColor, 0.14)
                implicitHeight: countLabel.implicitHeight + 4
                implicitWidth: Math.max(22, countLabel.implicitWidth + 12)
                radius: Appearance.rounding.full

                StyledText {
                    id: countLabel

                    anchors.centerIn: parent
                    color: root.accentColor
                    font.family: Fonts.mono
                    font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                    font.weight: Font.DemiBold
                    text: String(root.entryCount)
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.45)
            implicitHeight: 1
        }

        Repeater {
            model: ScriptModel {
                objectProp: "key"
                values: root.entries ?? []
            }
            delegate: RowLayout {
                id: entryRow

                required property var    modelData

                readonly property string detailText: {
                    const parts = [];
                    if (entryRow.modelData.mediaName)
                        parts.push(entryRow.modelData.mediaName);
                    if (entryRow.modelData.deviceName)
                        parts.push(entryRow.modelData.deviceName);
                    return parts.join(" · ");
                }
                readonly property bool   hasAudioControl: entryRow.streamNode !== null && entryRow.streamNode.audio !== null
                readonly property bool   isAudioInput: root.kind === "audioIn"
                readonly property bool   isMuted: entryRow.hasAudioControl && entryRow.streamNode.audio.muted
                readonly property PwNode streamNode: entryRow.modelData.node ?? null

                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                IconImage {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: 28
                    backer.cache: true
                    source: IconUtils.guessIconPath(entryRow.streamNode)
                    visible: Configs.privacy.enablePrivacyIcon
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                    spacing: 1

                    StyledText {
                        id: appTitleText

                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurface
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.Medium
                        text: entryRow.modelData.appName

                        Tooltip {
                            anchorItem: appTitleText
                            enabled: appTitleText.truncated
                            text: appTitleText.text
                        }
                    }

                    StyledText {
                        id: detailSubtitleText

                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        text: entryRow.detailText
                        visible: text !== ""

                        Tooltip {
                            anchorItem: detailSubtitleText
                            enabled: detailSubtitleText.truncated
                            text: detailSubtitleText.text
                        }
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    color: entryRow.isMuted ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
                    font.family: Fonts.mono
                    font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                    font.weight: entryRow.isMuted ? Font.DemiBold : Font.Normal
                    text: entryRow.isMuted ? qsTr("Muted") : `${Math.round(entryRow.streamNode.audio.volume * 100)}%`
                    visible: entryRow.hasAudioControl
                }

                StyledRect {
                    id: muteButton

                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: 28
                    color: {
                        if (entryRow.isMuted)
                            return Qt.alpha(ColorsService.m3Colors.m3Error, muteMouseArea.containsMouse ? 0.24 : 0.14);
                        return Qt.alpha(root.accentColor, muteMouseArea.containsMouse ? 0.22 : 0.12);
                    }
                    radius: Appearance.rounding.full
                    visible: entryRow.hasAudioControl

                    Icon {
                        anchors.centerIn: parent
                        color: entryRow.isMuted ? ColorsService.m3Colors.m3Error : root.accentColor
                        font.pixelSize: Appearance.fonts.size.normal
                        themedIcon: {
                            if (entryRow.isAudioInput)
                                return entryRow.isMuted ? IconMap.micOff : IconMap.mic;
                            return entryRow.isMuted ? IconMap.volumeOff : IconMap.volumeUp;
                        }
                        type: Icon.Material
                    }

                    RippleMouseArea {
                        id: muteMouseArea

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        layerColor: entryRow.isMuted ? ColorsService.m3Colors.m3Error : root.accentColor
                        layerRadius: muteButton.radius
                        onClicked: {
                            if (entryRow.hasAudioControl)
                                AudioService.toggleMute(entryRow.streamNode);
                        }
                    }

                    Tooltip {
                        anchorItem: muteButton
                        text: entryRow.isMuted ? qsTr("Unmute") : qsTr("Mute")
                    }
                }

                StyledRect {
                    Layout.alignment: Qt.AlignVCenter
                    color: Qt.alpha(root.accentColor, 0.14)
                    implicitHeight: liveBadgeRow.implicitHeight + 6
                    implicitWidth: liveBadgeRow.implicitWidth + 12
                    radius: Appearance.rounding.full
                    visible: !entryRow.hasAudioControl

                    RowLayout {
                        id: liveBadgeRow

                        anchors.centerIn: parent
                        spacing: 5

                        MaterialShape {
                            Layout.alignment: Qt.AlignVCenter
                            animationDuration: 0
                            color: root.accentColor
                            implicitHeight: 6
                            implicitWidth: 6
                            shape: MaterialShape.Circle
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignVCenter
                            color: root.accentColor
                            font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                            font.weight: Font.DemiBold
                            text: qsTr("Live")
                        }
                    }
                }
            }
        }
    }
}
