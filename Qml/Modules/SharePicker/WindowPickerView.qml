pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Input
import qs.Core.Configs
import qs.Services.Capture
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    required property bool captureEnabled

    readonly property var  filteredWindows: SharePickerService.filterWindows(searchField.text)

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.small

        MaterialTextField {
            id: searchField

            Layout.fillWidth: true
            compact: true
            leadingIcon.name: "search"
            outlined: true
            placeholderText: qsTr("Filter windows...")
            trailingIcon.name: text.length > 0 ? "close" : ""
            onTrailingIconClicked: text = ""
        }

        Flickable {
            id: flickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: gridLayout.implicitHeight
            contentWidth: width
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            GridLayout {
                id: gridLayout

                columnSpacing: Appearance.spacing.normal
                columns: 2
                rowSpacing: Appearance.spacing.normal
                width: flickable.width

                Repeater {
                    model: root.filteredWindows
                    delegate: ClippingRectangle {
                        id: windowCard

                        required property var      modelData

                        readonly property string   addressHex: modelData.addressHex ?? ""
                        readonly property int      handleLo: modelData.handleLo ?? 0
                        readonly property string   iconPath: SharePickerService.resolveWindowIconPath(matchedToplevel, windowClass)
                        readonly property bool     isSelected: SharePickerService.selectedWindowHandle === handleLo
                        readonly property var      matchedToplevel: SharePickerService.findMatchingToplevel(addressHex, windowClass, windowTitle)
                        readonly property Toplevel waylandHandle: matchedToplevel?.wayland ?? null // qmllint disable
                        readonly property string   windowClass: modelData.windowClass ?? ""
                        readonly property string   windowTitle: modelData.title ?? ""
                        readonly property string   workspaceLabel: matchedToplevel ? HyprlandService.toplevelWorkspaceAddress(matchedToplevel) : ""

                        Layout.fillWidth: true
                        Layout.preferredHeight: 196
                        border.color: {
                            if (isSelected)
                                return ColorsService.m3Colors.m3Primary;
                            if (cardHoverHandler.hovered)
                                return ColorsService.m3Colors.m3Outline;
                            return ColorsService.m3Colors.m3OutlineVariant;
                        }
                        border.width: isSelected ? 2 : 1
                        color: {
                            if (isSelected)
                                return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.14);
                            return ColorsService.m3Colors.m3SurfaceContainer;
                        }
                        radius: Appearance.rounding.normal

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0

                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                color: {
                                    if (windowCard.isSelected)
                                        return Qt.alpha(ColorsService.m3Colors.m3Primary, 0.18);
                                    return ColorsService.m3Colors.m3SurfaceContainerHighest;
                                }
                                radius: 0

                                RowLayout {

                                    anchors {
                                        fill: parent
                                        leftMargin: Appearance.padding.normal
                                        rightMargin: Appearance.padding.small
                                    }

                                    spacing: Appearance.spacing.small

                                    IconImage {
                                        Layout.alignment: Qt.AlignVCenter
                                        backer.cache: true
                                        implicitSize: 18
                                        source: windowCard.iconPath
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        color: ColorsService.m3Colors.m3OnSurface
                                        elide: Text.ElideRight
                                        font.pixelSize: Appearance.fonts.size.small
                                        font.weight: Font.Medium
                                        text: windowCard.windowTitle !== "" ? windowCard.windowTitle : windowCard.windowClass
                                    }

                                    StyledRect {
                                        color: ColorsService.m3Colors.m3SecondaryContainer
                                        implicitHeight: 18
                                        implicitWidth: workspaceBadgeText.implicitWidth + 10
                                        radius: Appearance.rounding.full
                                        visible: windowCard.workspaceLabel !== ""

                                        StyledText {
                                            id: workspaceBadgeText

                                            anchors.centerIn: parent
                                            color: ColorsService.m3Colors.m3OnSecondaryContainer
                                            font.pixelSize: Appearance.fonts.size.small - 1
                                            font.weight: Font.Medium
                                            text: qsTr("WS %1").arg(windowCard.workspaceLabel)
                                        }
                                    }
                                }
                            }

                            Item {
                                id: previewArea

                                Layout.fillHeight: true
                                Layout.fillWidth: true
                                clip: true

                                ScreencopyView {
                                    id: screencopyView

                                    anchors.centerIn: parent
                                    captureSource: root.captureEnabled ? windowCard.waylandHandle : null
                                    constraintSize: Qt.size(Math.max(1, previewArea.width - Appearance.padding.small * 2), Math.max(1, previewArea.height - Appearance.padding.small * 2))
                                    height: implicitHeight
                                    live: true
                                    paintCursor: false
                                    visible: hasContent
                                    width: implicitWidth
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: Appearance.spacing.small
                                    visible: !screencopyView.hasContent
                                    width: Math.max(0, previewArea.width - Appearance.padding.large * 2)

                                    IconImage {
                                        Layout.alignment: Qt.AlignHCenter
                                        backer.cache: true
                                        implicitSize: 40
                                        source: windowCard.iconPath
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                                        elide: Text.ElideRight
                                        font.pixelSize: Appearance.fonts.size.small
                                        horizontalAlignment: Text.AlignHCenter
                                        text: windowCard.windowClass
                                    }
                                }
                            }
                        }

                        HoverHandler {
                            id: cardHoverHandler

                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SharePickerService.setSelectedTarget({
                                kind: "window",
                                handleLo: windowCard.handleLo,
                                addressHex: windowCard.addressHex,
                                windowClass: windowCard.windowClass,
                                windowTitle: windowCard.windowTitle
                            })
                            onDoubleClicked: SharePickerService.confirmTarget({
                                kind: "window",
                                handleLo: windowCard.handleLo,
                                addressHex: windowCard.addressHex,
                                windowClass: windowCard.windowClass,
                                windowTitle: windowCard.windowTitle
                            })
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Appearance.spacing.small
                visible: root.filteredWindows.length === 0

                Icon {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: 40
                    themedIcon: IconMap.webAssetOff
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    text: {
                        if (searchField.text.trim() !== "")
                            return qsTr("No windows match your filter");
                        return qsTr("No shareable windows available");
                    }
                }
            }
        }
    }
}
