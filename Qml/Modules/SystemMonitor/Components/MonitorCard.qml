pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Rectangle {
    id: root

    default property alias content: contentLayout.data
    property alias         headerTrailing: headerTrailingRow.data
    property bool          showTitle: true
    property alias         title: titleText.text

    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainerLow
    implicitHeight: layout.implicitHeight + (Appearance.margin.large * 2)
    radius: Appearance.rounding.large

    Elevation {
        anchors.fill: parent
        level: 1
        radius: root.radius
        z: -1
    }

    ColumnLayout {
        id: layout

        spacing: Appearance.spacing.larger

        anchors {
            left: parent.left
            margins: Appearance.margin.large
            right: parent.right
            top: parent.top
        }

        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            spacing: Appearance.spacing.normal
            visible: (root.showTitle && titleText.text !== "") || headerTrailingRow.children.length > 0

            StyledText {
                id: titleText

                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3Primary
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                visible: root.showTitle && text !== ""
            }

            RowLayout {
                id: headerTrailingRow

                Layout.alignment: Qt.AlignVCenter
                spacing: Appearance.spacing.small
                visible: children.length > 0
            }
        }

        ColumnLayout {
            id: contentLayout

            Layout.fillWidth: true
            spacing: Appearance.spacing.normal
        }
    }
}
