pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

import "Calendar/"
import "Date/"
import "Events/"
import "WeatherSummary/"

Drawer {
    id: container

    readonly property bool onFocusedMonitor: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable

    alignment: Qt.AlignRight
    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: Math.round(Math.min(500, Math.max(Math.min(360, Math.max(0, parentHoleHeight - filletRadius - 12)), parentHoleHeight - filletRadius - 12)))
    edge: Qt.TopEdge
    filletRadius: 40
    length: Math.round(Math.max(Math.min(620, Math.max(0, parentHoleWidth - filletRadius)), Math.min(820, parentHoleWidth * 0.45)))
    open: onFocusedMonitor && GlobalStates.isDashboardOpen
    onOpenChanged: {
        if (!open) {
            GlobalStates.isEditTodoListOpen = false;
            GlobalStates.isAddTodoListOpen  = false;
        }
    }

    Loader {
        id: contentLoader

        active: container.onFocusedMonitor && (container.open || container.visible)
        anchors.fill: parent
        asynchronous: true
        onActiveChanged: {
            if (!active)
                GlobalStates.requestGc();
        }
        sourceComponent: RowLayout {

            anchors {
                fill: parent
                margins: Appearance.margin.normal
            }

            spacing: Appearance.spacing.large

            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: Appearance.spacing.large

                DateHeader {}

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Colours.m3Colors.m3OutlineVariant
                }

                WeatherSummary {}
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Colours.m3Colors.m3OutlineVariant
            }

            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: Appearance.spacing.large

                Calendar {
                    id: calendar

                    Layout.fillHeight: false
                    Layout.fillWidth: true
                    compact: container.depth < 450
                }

                Events {
                    selectedDate: calendar.selectedDate
                }
            }
        }
    }
}
