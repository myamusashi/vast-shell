pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Services.Theme

Rectangle {
    id: root

    default property alias content: fields.data
    property alias         expanded: heading.checked
    property alias         headingText: heading.text
    property alias         summary: heading.summary

    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainerHigh
    implicitHeight: layout.implicitHeight + 2 * Appearance.margin.small
    radius: Appearance.rounding.normal

    ColumnLayout {
        id: layout

        anchors.left: parent.left
        anchors.leftMargin: Appearance.margin.normal
        anchors.right: parent.right
        anchors.rightMargin: Appearance.margin.normal
        anchors.top: parent.top
        anchors.topMargin: Appearance.margin.small
        spacing: Appearance.spacing.small

        SettingsSection {
            id: heading
        }

        ColumnLayout {
            id: fields

            Layout.bottomMargin: Appearance.margin.small
            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: heading.checked
        }
    }
}
