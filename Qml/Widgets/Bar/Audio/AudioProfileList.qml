pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Vast.Audio

import qs.Components.Base
import qs.Components.Menu as Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Audio
import qs.Services.Theme

ColumnLayout {
    id: root

    readonly property AudioCard card: AudioService.defaultSinkCard

    property bool               expanded: false

    spacing: Appearance.spacing.small
    visible: (card?.profiles.count ?? 0) > 0
    onCardChanged: expanded = false

    StyledRect {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3SecondaryContainer
        implicitHeight: 36
        radius: Appearance.rounding.normal

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Appearance.padding.normal
            anchors.rightMargin: Appearance.padding.normal

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSecondaryContainer
                elide: Text.ElideRight
                text: root.card?.activeProfile.readable || qsTr("Audio profile")
            }

            Icon {
                color: ColorsService.m3Colors.m3OnSecondaryContainer
                themedIcon: root.expanded ? IconMap.expandLess : IconMap.expandMore
            }
        }

        RippleMouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }
    }

    Repeater {
        model: root.expanded ? root.card?.profiles : null
        delegate: Menu.MenuItem {
            required property var modelData

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            disabledLabel: qsTr("N/A")
            enabled: modelData.available === "yes"
            label: modelData.readable
            selected: modelData.name === root.card?.activeProfile.name
            onTriggered: {
                AudioService.selectCardProfile(root.card, modelData);
                root.expanded = false;
            }
        }
    }
}
