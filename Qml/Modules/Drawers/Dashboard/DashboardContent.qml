pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Modules.Drawers.Dashboard.Calendar
import qs.Modules.Drawers.Dashboard.Date
import qs.Modules.Drawers.Dashboard.Events
import qs.Modules.Drawers.Dashboard.WeatherSummary
import qs.Services.Theme

RowLayout {
    id: root

    property bool compactCalendar: false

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
            color: ColorsService.m3Colors.m3OutlineVariant
        }

        WeatherSummary {}
    }

    Rectangle {
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        color: ColorsService.m3Colors.m3OutlineVariant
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
            compact: root.compactCalendar
        }

        Events {
            selectedDate: calendar.selectedDate
        }
    }
}
