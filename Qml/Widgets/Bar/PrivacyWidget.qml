pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import M3Shapes

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

RowLayout {
    id: privacyRowLayout

    spacing: Appearance.spacing.small
    visible: PrivacyService.activeAppNames.length > 0 || Configs.privacy.enablePrivacyIndicator

    MaterialShape {
        animationDuration: 0
        color: ColorsService.m3Colors.m3Error
        implicitHeight: 8
        implicitWidth: 8
        shape: MaterialShape.Circle
        visible: PrivacyService.activeAppNames.length > 0
    }

    Icon {
        id: screenshareIcon

        Layout.alignment: Qt.AlignVCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.normal
        themedIcon: IconMap.videocam
        type: Icon.Material
        visible: PrivacyService.screenshareAppNames.length > 0

        Tooltip {
            anchorItem: screenshareIcon
            text: PrivacyService.screenshareAppNames.length > 0 ? qsTr("Screen sharing: %1").arg(PrivacyService.screenshareAppNames.join(", ")) : ""
        }
    }

    Icon {
        id: micIcon

        Layout.alignment: Qt.AlignVCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.normal
        themedIcon: IconMap.mic
        type: Icon.Material
        visible: PrivacyService.audioInAppNames.length > 0

        Tooltip {
            anchorItem: micIcon
            text: PrivacyService.audioInAppNames.length > 0 ? qsTr("Microphone: %1").arg(PrivacyService.audioInAppNames.join(", ")) : ""
        }
    }

    Icon {
        id: audioOutIcon

        Layout.alignment: Qt.AlignVCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.normal
        themedIcon: IconMap.volumeUp
        type: Icon.Material
        visible: PrivacyService.audioOutAppNames.length > 0

        Tooltip {
            anchorItem: audioOutIcon
            text: PrivacyService.audioOutAppNames.length > 0 ? qsTr("Audio output: %1").arg(PrivacyService.audioOutAppNames.join(", ")) : ""
        }
    }

    Item {
        id: marquee

        readonly property real gap: 24
        readonly property real maxViewportWidth: 180
        readonly property bool overflowing: content.implicitWidth > maxViewportWidth

        Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: 16
        Layout.preferredWidth: Math.min(content.implicitWidth, maxViewportWidth)
        clip: true
        visible: PrivacyService.activeAppNames.length > 0

        Row {
            id: scroller

            property real scrollOffset: 0

            height: parent.height
            spacing: marquee.gap
            x: scrollOffset

            Row {
                id: content

                height: parent.height
                spacing: Appearance.spacing.small

                Repeater {
                    delegate: appDelegate
                    model: PrivacyService.activeAppNames
                }
            }

            Row {
                id: contentCopy

                height: parent.height
                spacing: Appearance.spacing.small
                visible: marquee.overflowing

                Repeater {
                    delegate: appDelegate
                    model: PrivacyService.activeAppNames
                }
            }

            SequentialAnimation {
                id: scrollAnim

                loops: Animation.Infinite
                running: marquee.overflowing && marquee.visible

                PauseAnimation {
                    duration: 5000
                }

                NumberAnimation {
                    duration: (content.implicitWidth + marquee.gap) / 40 * 1000
                    easing.type: Easing.Linear
                    from: 0
                    property: "scrollOffset"
                    target: scroller
                    to: -(content.implicitWidth + marquee.gap)
                }
            }
        }

        Connections {

            function onActiveAppNamesChanged() {
                scrollAnim.stop();
                scroller.scrollOffset = 0;
                if (marquee.overflowing && marquee.visible)
                    scrollAnim.start();
            }

            target: PrivacyService
        }

        Tooltip {
            anchorItem: marquee
            enabled: marquee.overflowing
            text: PrivacyService.activeAppNames.join(", ")
        }
    }

    Component {
        id: appDelegate

        RowLayout {
            id: entry

            required property string modelData

            spacing: Appearance.spacing.small

            IconImage {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 16
                Layout.preferredWidth: 16
                source: IconUtils.iconForId(entry.modelData)
                visible: Configs.privacy.enablePrivacyIcon
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                text: entry.modelData
            }
        }
    }
}
