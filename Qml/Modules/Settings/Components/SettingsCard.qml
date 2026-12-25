pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Rectangle {
    id: root

    property bool          collapsible: false
    default property alias content: contentLayout.data
    property bool          expanded: false
    property string        searchKey: ""
    property list<string>  searchKeywords: []
    property bool          showTitle: true
    property string        summary: ""
    property alias         title: titleText.text

    function               expandForSearch(): void {
        if (collapsible)
            expanded = true;
    }

    function               flash() {
        flashLoader.active = false;
        flashLoader.active = true;
    }

    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainerLow
    implicitHeight: layout.implicitHeight + (Appearance.margin.larger * 2)
    radius: Appearance.rounding.normal

    Elevation {
        anchors.fill: parent
        level: 1
        radius: root.radius
        z: -1
    }

    Loader {
        id: flashLoader

        active: false
        anchors.fill: parent
        sourceComponent: Rectangle {
            id: flashBorder

            border.color: ColorsService.m3Colors.m3Primary
            border.width: 2
            color: "transparent"
            opacity: 0
            radius: root.radius

            SequentialAnimation {
                id: flashSeq

                running: true
                onStopped: flashLoader.active = false

                NumberAnimation {
                    duration: 150
                    property: "opacity"
                    target: flashBorder
                    to: 1
                }

                PauseAnimation {
                    duration: 900
                }

                NumberAnimation {
                    duration: 450
                    property: "opacity"
                    target: flashBorder
                    to: 0
                }
            }
        }
    }

    ColumnLayout {
        id: layout

        spacing: Appearance.spacing.smaller

        anchors {
            left: parent.left
            margins: Appearance.margin.larger
            right: parent.right
            top: parent.top
        }

        StyledText {
            id: titleText

            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Primary
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.DemiBold
            visible: root.showTitle && !root.collapsible && text !== ""
        }

        Loader {
            Layout.fillWidth: true
            active: root.collapsible
            visible: active
            sourceComponent: SettingsSection {
                text: root.title
                summary: root.summary
                checked: root.expanded
                onToggled: root.expanded = checked
            }
        }

        ColumnLayout {
            id: contentLayout

            Layout.fillWidth: true
            visible: !root.collapsible || root.expanded
            spacing: Appearance.spacing.small
        }
    }
}
