pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Components.Input
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.SystemMonitor
import qs.Services.Theme

import "../Components"

Rectangle {
    id: root

    property int refreshTrigger: 0

    Layout.fillHeight: true
    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainerLow
    radius: Appearance.rounding.large
    onRefreshTriggerChanged: controller.refresh()

    Elevation {
        anchors.fill: parent
        level: 1
        radius: root.radius
        z: -1
    }

    ProcessController {
        id: controller
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.margin.large
        spacing: Appearance.spacing.normal

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    color: ColorsService.m3Colors.m3Primary
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: qsTr("Processes")
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: controller.summarySubtitle
                }
            }

            ExtendedFloatingButton {
                color: controller.model.paused ? ColorsService.m3Colors.m3TertiaryContainer : ColorsService.m3Colors.m3SurfaceContainerHigh
                compact: true
                icon.color: controller.model.paused ? ColorsService.m3Colors.m3OnTertiaryContainer : ColorsService.m3Colors.m3OnSurface
                icon.name: controller.model.paused ? "play_arrow" : "pause"
                text: controller.model.paused ? qsTr("Resume") : qsTr("Pause")
                textColor: controller.model.paused ? ColorsService.m3Colors.m3OnTertiaryContainer : ColorsService.m3Colors.m3OnSurface
                onClicked: controller.togglePaused()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            MaterialTextField {
                id: searchField

                Layout.fillWidth: true
                compact: true
                leadingIcon.name: "search"
                outlined: true
                placeholderText: controller.searchPlaceholder
                text: controller.model.searchQuery
                trailingIcon.name: text.length > 0 ? "close" : ""
                onTextChanged: controller.model.searchQuery = text
                onTrailingIconClicked: searchField.text = ""
            }

            ConnectedButtonGroup {
                compact: true
                currentIndex: controller.currentScopeIndex
                model: ProcessTableMetrics.searchScopes
                onClicked: index => controller.selectScopeIndex(index)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            color: controller.feedback.isError ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3SecondaryContainer
            implicitHeight: feedbackRow.implicitHeight + Appearance.margin.small * 2
            radius: Appearance.rounding.small
            visible: controller.feedback.visible

            RowLayout {
                id: feedbackRow

                anchors {
                    left: parent.left
                    leftMargin: Appearance.margin.normal
                    right: parent.right
                    rightMargin: Appearance.margin.small
                    verticalCenter: parent.verticalCenter
                }

                spacing: Appearance.spacing.small

                Icon {
                    color: controller.feedback.isError ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSecondaryContainer
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: controller.feedback.isError ? IconMap.error : IconMap.checkCircle
                }

                StyledText {
                    Layout.fillWidth: true
                    color: controller.feedback.isError ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSecondaryContainer
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    text: controller.feedback.message
                }

                FloatingButton {
                    color: "transparent"
                    elevated: false
                    icon.color: controller.feedback.isError ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSecondaryContainer
                    icon.name: "close"
                    size: "compact"
                    tooltipText: qsTr("Dismiss")
                    onClicked: controller.dismissFeedback()
                }
            }
        }

        ClippingRectangle {
            Layout.fillHeight: true
            Layout.fillWidth: true
            border.color: ColorsService.m3Colors.m3OutlineVariant
            border.width: 1
            color: ColorsService.m3Colors.m3SurfaceContainer
            radius: Appearance.rounding.normal

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                ProcessTableHeader {
                    sortColumn: controller.model.sortColumn
                    sortDescending: controller.model.sortDescending
                    onSortRequested: column => controller.model.toggleSort(column)
                }

                ListView {
                    id: processListView

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    model: controller.model
                    reuseItems: true
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }
                    delegate: ProcessRow {
                        required property int index

                        rowIndex: index
                        selected: controller.model.selectedPid === pid
                        width: processListView.width
                        onKillRequested: (processIdentifier, processName, processUser, processCommand) => controller.requestAction(processIdentifier, processName, processUser, processCommand, true)
                        onRowSelected: processIdentifier => controller.toggleSelection(processIdentifier)
                        onTerminateRequested: (processIdentifier, processName, processUser, processCommand) => controller.requestAction(processIdentifier, processName, processUser, processCommand, false)
                    }

                    StyledText {
                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        text: controller.emptyStateText
                        visible: processListView.count === 0
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            border.color: ColorsService.m3Colors.m3OutlineVariant
            border.width: 1
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: inspectorLayout.implicitHeight + Appearance.margin.normal * 2
            radius: Appearance.rounding.normal
            visible: controller.selected.active

            RowLayout {
                id: inspectorLayout

                anchors {
                    left: parent.left
                    margins: Appearance.margin.normal
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                spacing: Appearance.spacing.normal

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.DemiBold
                            text: controller.selected.name
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.family: Fonts.mono
                            font.pixelSize: Appearance.fonts.size.small
                            text: controller.selected.summaryLine
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        elide: Text.ElideRight
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.small
                        maximumLineCount: 2
                        text: controller.selected.command
                        wrapMode: Text.WrapAnywhere
                    }
                }

                ExtendedFloatingButton {
                    color: ColorsService.m3Colors.m3SecondaryContainer
                    compact: true
                    icon.color: ColorsService.m3Colors.m3OnSecondaryContainer
                    icon.name: "stop_circle"
                    text: qsTr("Terminate")
                    textColor: ColorsService.m3Colors.m3OnSecondaryContainer
                    onClicked: controller.requestAction(controller.selected.processIdentifier, controller.selected.name, controller.selected.user, controller.selected.command, false)
                }

                ExtendedFloatingButton {
                    color: ColorsService.m3Colors.m3Error
                    compact: true
                    icon.color: ColorsService.m3Colors.m3OnError
                    icon.name: "dangerous"
                    text: qsTr("Force Kill")
                    textColor: ColorsService.m3Colors.m3OnError
                    onClicked: controller.requestAction(controller.selected.processIdentifier, controller.selected.name, controller.selected.user, controller.selected.command, true)
                }

                FloatingButton {
                    color: "transparent"
                    elevated: false
                    icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                    icon.name: "close"
                    size: "compact"
                    tooltipText: qsTr("Clear selection")
                    onClicked: controller.clearSelection()
                }
            }
        }
    }

    ConfirmDialog {
        id: confirmProcessDialog

        activeAsync: controller.pending.open
        bodyText: controller.pending.body
        cancelText: qsTr("Cancel")
        confirmText: controller.pending.confirmText
        title: controller.pending.title
        onAccepted: controller.confirmAction()
        onRejected: controller.cancelAction()
    }
}
