pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    default property alias content: controlContainer.data
    property alias         description: description.text
    property alias         label: label.text
    property string        searchKey: ""
    property list<string>  searchKeywords: []
    property alias         spacing: rowLayout.columnSpacing

    function               flash(): void {
        flashLoader.active = false;
        flashLoader.active = true;
    }

    Layout.fillWidth: true
    implicitHeight: rowLayout.implicitHeight
    implicitWidth: rowLayout.implicitWidth

    Loader {
        id: flashLoader

        active: false
        anchors.fill: parent
        anchors.margins: -Appearance.margin.small
        sourceComponent: Rectangle {
            id: flashHighlight

            border.color: ColorsService.m3Colors.m3Primary
            border.width: 1
            color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.14)
            opacity: 0
            radius: Appearance.rounding.normal

            SequentialAnimation {
                running: true
                onStopped: flashLoader.active = false

                NumberAnimation {
                    duration: 150
                    property: "opacity"
                    target: flashHighlight
                    to: 1
                }

                PauseAnimation {
                    duration: 900
                }

                NumberAnimation {
                    duration: 450
                    property: "opacity"
                    target: flashHighlight
                    to: 0
                }
            }
        }
    }

    GridLayout {
        id: rowLayout

        anchors.fill: parent
        columnSpacing: Appearance.spacing.normal
        columns: root.width >= controlContainer.implicitWidth + columnSpacing + 12 * Appearance.fonts.size.normal ? 2 : 1
        rowSpacing: Appearance.spacing.small

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                id: label

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                horizontalAlignment: Text.AlignLeft
                wrapMode: Text.Wrap
            }

            StyledText {
                id: description

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                horizontalAlignment: Text.AlignLeft
                visible: text !== ""
                wrapMode: Text.Wrap
            }
        }

        RowLayout {
            id: controlContainer

            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
            Layout.fillWidth: false
            spacing: Appearance.spacing.small
        }
    }
}
