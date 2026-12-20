pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Modules.SharePicker
import qs.Services.Capture
import qs.Services.Hyprland
import qs.Services.Theme

Item {
    id: root

    required property bool            active

    readonly property var             activeTarget: ScreenRecorderService.activeTarget
    readonly property HyprlandMonitor matchedHyprMonitor: matchedScreen ? HyprlandService.monitorFor(matchedScreen) : null
    readonly property ShellScreen     matchedScreen: SharePickerService.findScreenForTarget(root.activeTarget, root.matchedWorkspace)
    readonly property var             matchedToplevel: {
        const target = root.activeTarget;
        if (!target || target.kind !== "window")
            return null;
        return SharePickerService.findMatchingToplevel(target.addressHex ?? "", target.windowClass ?? "", target.windowTitle ?? "");
    }
    readonly property Toplevel        matchedWindowWayland: matchedToplevel?.wayland ?? null // qmllint disable
    readonly property var             matchedWorkspace: {
        const target = root.activeTarget;
        if (!target || target.kind !== "workspace")
            return null;
        return SharePickerService.findHyprlandWorkspace(target.workspaceName ?? "");
    }
    readonly property real            monitorHeight: matchedScreen?.height ?? 1080
    readonly property real            monitorWidth: matchedScreen?.width ?? 1920
    readonly property real            monitorX: matchedHyprMonitor?.x ?? matchedScreen?.x ?? 0
    readonly property real            monitorY: matchedHyprMonitor?.y ?? matchedScreen?.y ?? 0
    readonly property var             previewToplevels: {
        const target = root.activeTarget;
        if (!target)
            return [];
        if (target.kind === "screen" || target.kind === "region")
            return SharePickerService.toplevelsForMonitor(matchedScreen?.name ?? target.outputName ?? "", matchedHyprMonitor);
        if (target.kind === "workspace")
            return SharePickerService.toplevelsForWorkspace(target.workspaceName ?? "", matchedWorkspace);
        return [];
    }
    readonly property string          targetIcon: SharePickerService.targetIcon(root.activeTarget)
    readonly property string          targetKind: root.activeTarget?.kind ?? ""
    readonly property string          targetLabel: SharePickerService.targetLabel(root.activeTarget)
    readonly property string          windowIconPath: SharePickerService.resolveWindowIconPath(root.matchedToplevel, root.activeTarget?.windowClass ?? "")

    property real                     bottomCornerRadius: Appearance.rounding.normal

    ColumnLayout {

        anchors {
            fill: parent
            margins: Appearance.padding.normal
        }

        spacing: Appearance.spacing.small

        ClippingRectangle {
            id: previewFrame

            Layout.fillHeight: true
            Layout.fillWidth: true
            border.color: ColorsService.m3Colors.m3OutlineVariant
            border.width: 1
            color: {
                if (root.targetKind === "screen" || root.targetKind === "workspace" || root.targetKind === "region")
                    return "transparent";
                return ColorsService.m3Colors.m3SurfaceContainer;
            }
            radius: Appearance.rounding.small

            DesktopPreviewCanvas {
                id: desktopPreview

                anchors.fill: parent
                captureEnabled: root.active && visible
                monitorHeight: root.monitorHeight
                monitorWidth: root.monitorWidth
                monitorX: root.monitorX
                monitorY: root.monitorY
                toplevels: root.previewToplevels
                visible: root.targetKind === "screen" || root.targetKind === "workspace" || root.targetKind === "region"
            }

            Item {
                id: regionHighlightOverlay

                readonly property real regionBottom: Math.min(height, regionTop + regionHeight)
                readonly property real regionHeight: Math.max(4, Math.round(((root.activeTarget?.regionHeight ?? 0) / Math.max(1, root.monitorHeight)) * height))
                readonly property real regionLeft: Math.max(0, Math.min(width, Math.round(((root.activeTarget?.regionX ?? 0) / Math.max(1, root.monitorWidth)) * width)))
                readonly property real regionRight: Math.min(width, regionLeft + regionWidth)
                readonly property real regionTop: Math.max(0, Math.min(height, Math.round(((root.activeTarget?.regionY ?? 0) / Math.max(1, root.monitorHeight)) * height)))
                readonly property real regionWidth: Math.max(4, Math.round(((root.activeTarget?.regionWidth ?? 0) / Math.max(1, root.monitorWidth)) * width))

                anchors.fill: parent
                visible: root.targetKind === "region" && (root.activeTarget?.regionWidth ?? 0) > 0 && (root.activeTarget?.regionHeight ?? 0) > 0

                Rectangle {
                    color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.55)
                    height: regionHighlightOverlay.regionTop
                    width: parent.width
                    x: 0
                    y: 0
                }

                Rectangle {
                    color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.55)
                    height: Math.max(0, parent.height - regionHighlightOverlay.regionBottom)
                    width: parent.width
                    x: 0
                    y: regionHighlightOverlay.regionBottom
                }

                Rectangle {
                    color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.55)
                    height: Math.max(0, regionHighlightOverlay.regionBottom - regionHighlightOverlay.regionTop)
                    width: regionHighlightOverlay.regionLeft
                    x: 0
                    y: regionHighlightOverlay.regionTop
                }

                Rectangle {
                    color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.55)
                    height: Math.max(0, regionHighlightOverlay.regionBottom - regionHighlightOverlay.regionTop)
                    width: Math.max(0, parent.width - regionHighlightOverlay.regionRight)
                    x: regionHighlightOverlay.regionRight
                    y: regionHighlightOverlay.regionTop
                }

                Rectangle {
                    border.color: ColorsService.m3Colors.m3Red
                    border.width: 2
                    color: "transparent"
                    height: Math.max(0, regionHighlightOverlay.regionBottom - regionHighlightOverlay.regionTop)
                    width: Math.max(0, regionHighlightOverlay.regionRight - regionHighlightOverlay.regionLeft)
                    x: regionHighlightOverlay.regionLeft
                    y: regionHighlightOverlay.regionTop
                }
            }

            ScreencopyView {
                id: windowPreview

                anchors.centerIn: parent
                captureSource: (root.active && root.targetKind === "window") ? root.matchedWindowWayland : null
                constraintSize: Qt.size(Math.max(1, previewFrame.width - Appearance.padding.small * 2), Math.max(1, previewFrame.height - Appearance.padding.small * 2))
                height: implicitHeight
                live: true
                paintCursor: false
                visible: root.targetKind === "window" && hasContent
                width: implicitWidth
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Appearance.spacing.small
                visible: root.targetKind === "window" && !windowPreview.hasContent
                width: Math.max(0, previewFrame.width - Appearance.padding.large * 2)

                IconImage {
                    Layout.alignment: Qt.AlignHCenter
                    backer.cache: true
                    implicitSize: 36
                    source: root.windowIconPath
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    horizontalAlignment: Text.AlignHCenter
                    text: root.targetLabel
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Appearance.spacing.small
                visible: root.targetKind === ""

                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3Red
                    font.pixelSize: 32
                    themedIcon: IconMap.screenRecord
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("Recording active")
                }
            }

            StyledRect {

                anchors {
                    left: parent.left
                    leftMargin: Appearance.padding.small
                    top: parent.top
                    topMargin: Appearance.padding.small
                }

                color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHighest, 0.88)
                implicitHeight: statusRow.implicitHeight + 6
                implicitWidth: statusRow.implicitWidth + 14
                radius: Appearance.rounding.full

                RowLayout {
                    id: statusRow

                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        color: ScreenRecorderService.isPaused ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3Red
                        implicitHeight: 7
                        implicitWidth: 7
                        radius: 4
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.small - 1
                        font.weight: Font.DemiBold
                        text: {
                            const state = ScreenRecorderService.isPaused ? qsTr("PAUSED") : qsTr("REC");
                            return `${state} ${FormatTimeUtils.formatDuration(ScreenRecorderService.recordingElapsedSeconds)}`;
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Icon {
                color: ColorsService.m3Colors.m3Primary
                font.pixelSize: Appearance.fonts.size.medium
                icon: root.targetIcon
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.DemiBold
                text: root.targetLabel
            }

            StyledRect {
                id: pauseButton

                Layout.preferredHeight: 28
                Layout.preferredWidth: 28
                color: {
                    if (pauseMouseArea.containsMouse)
                        return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.24);
                    return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.14);
                }
                radius: Appearance.rounding.full

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.medium
                    themedIcon: ScreenRecorderService.isPaused ? IconMap.playArrow : IconMap.pause
                }

                RippleMouseArea {
                    id: pauseMouseArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    layerColor: ColorsService.m3Colors.m3Primary
                    layerRadius: pauseButton.radius
                    onClicked: ScreenRecorderService.togglePause()
                }
            }

            StyledRect {
                id: stopButton

                Layout.preferredHeight: 28
                Layout.preferredWidth: 28
                color: {
                    if (stopMouseArea.containsMouse)
                        return Qt.alpha(ColorsService.m3Colors.m3Error, 0.26);
                    return Qt.alpha(ColorsService.m3Colors.m3Error, 0.16);
                }
                radius: Appearance.rounding.full

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3Error
                    font.pixelSize: Appearance.fonts.size.medium
                    themedIcon: IconMap.stop
                }

                RippleMouseArea {
                    id: stopMouseArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    layerColor: ColorsService.m3Colors.m3Error
                    layerRadius: stopButton.radius
                    onClicked: ScreenRecorderService.stopRecording()
                }
            }
        }
    }
}
