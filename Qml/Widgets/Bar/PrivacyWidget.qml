pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import M3Shapes

import qs.Components.Base
import qs.Components.Drawer
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme
import qs.Widgets.Bar.Privacy

StyledRect {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder

    readonly property bool         hasActiveApps: PrivacyService.activeAppNames.length > 0
    readonly property bool         panelExpanded: privacyPreview.showing || root.notchController?.activePanel === "privacy"

    property var                   notchController: null
    property real                  previewTargetX: 0

    function                       syncPreviewAnchor(): void {
        if (root.notchController) {
            root.notchController.updatePrivacyAnchorX(root.notchController.centerXOf(root));
        } else if (hoverHandler.hovered) {
            root.previewTargetX = root.mapToItem(null, root.width / 2, 0).x; // qmllint disable
        }
    }

    color: (hoverHandler.hovered || root.panelExpanded) ? Qt.alpha(ColorsService.m3Colors.m3Error, 0.14) : "transparent"
    implicitHeight: parent ? parent.height : 28
    implicitWidth: root.hasActiveApps ? (privacyRowLayout.implicitWidth + Appearance.padding.small * 2) : 0
    radius: 6
    visible: Configs.privacy.enablePrivacyIndicator && root.hasActiveApps
    onHasActiveAppsChanged: {
        if (!root.hasActiveApps && root.notchController?.activeHoverPanel === "privacy")
            root.notchController.leaveTrigger("privacy");
    }
    onWidthChanged: root.syncPreviewAnchor()
    onXChanged: root.syncPreviewAnchor()
    Behavior on color {
        CAnim {
            duration: Appearance.animations.durations.small
        }
    }

    HoverHandler {
        id: hoverHandler

        enabled: root.hasActiveApps
        onHoveredChanged: {
            if (!root.notchController)
                root.syncPreviewAnchor();
            else if (hovered)
                root.notchController.enterPrivacy(root.notchController.centerXOf(root));
            else
                root.notchController.leaveTrigger("privacy");
        }
    }

    PrivacyPreview {
        id: privacyPreview

        monitor: root.monitor
        screenBorder: root.screenBorder
        targetX: root.previewTargetX
        triggerHovered: !root.notchController && root.hasActiveApps && hoverHandler.hovered
    }

    RowLayout {
        id: privacyRowLayout

        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        MaterialShape {
            Layout.alignment: Qt.AlignVCenter
            animationDuration: 0
            color: ColorsService.m3Colors.m3Error
            implicitHeight: 8
            implicitWidth: 8
            shape: MaterialShape.Circle
            visible: root.hasActiveApps
        }

        Icon {
            id: cameraIcon

            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            themedIcon: IconMap.videocam
            type: Icon.Material
            visible: PrivacyService.cameraAppNames.length > 0

            Tooltip {
                anchorItem: cameraIcon
                enabled: !root.panelExpanded && PrivacyService.cameraAppNames.length > 0
                text: PrivacyService.cameraAppNames.length > 0 ? qsTr("Camera: %1").arg(PrivacyService.cameraAppNames.join(", ")) : ""
            }
        }

        Icon {
            id: screenshareIcon

            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            themedIcon: IconMap.cast
            type: Icon.Material
            visible: PrivacyService.screenshareAppNames.length > 0

            Tooltip {
                anchorItem: screenshareIcon
                enabled: !root.panelExpanded && PrivacyService.screenshareAppNames.length > 0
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
                enabled: !root.panelExpanded && PrivacyService.audioInAppNames.length > 0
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
                enabled: !root.panelExpanded && PrivacyService.audioOutAppNames.length > 0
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
            visible: root.hasActiveApps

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
                enabled: marquee.overflowing && !root.panelExpanded
                text: PrivacyService.activeAppNames.join(", ")
            }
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
