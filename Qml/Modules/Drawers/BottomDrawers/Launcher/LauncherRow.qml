pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services

Item {
    id: root

    required property string comment
    required property string filePath
    required property string icon
    required property int    index
    required property bool   isDir
    required property string itemId
    required property string kind
    required property string name

    readonly property bool   isPinned: root.kind === "app" && DockServices.pinnedIds.includes(root.itemId)

    signal                   rowClicked(int rowIndex)
    signal                   rowHovered(int rowIndex)

    implicitHeight: Math.max(50, Math.ceil(rowContent.implicitHeight) + Appearance.padding.small * 2)
    implicitWidth: 300

    MArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.rowClicked(root.index)
        onEntered: root.rowHovered(root.index)
    }

    RowLayout {
        id: rowContent

        anchors.fill: parent
        spacing: Appearance.spacing.normal

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: Appearance.margin.normal
            clip: true
            implicitHeight: 40
            implicitWidth: 40

            IconImage {
                anchors.centerIn: parent
                backer.asynchronous: true
                backer.cache: true
                implicitSize: parent.height
                source: root.kind === "app" ? Quickshell.iconPath(root.icon, "image-missing") : ""
                visible: root.kind === "app"
            }

            Icon {
                anchors.centerIn: parent
                color: Colours.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.larger
                icon: root.icon
                visible: root.kind === "file"
            }
        }

        Column {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.rightMargin: Appearance.margin.normal
            spacing: 2

            HighlightText {
                color: Colours.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                fullText: root.name
                searchText: LauncherServices.rowSearchText
                width: parent.width
            }

            StyledText {
                color: Colours.m3Colors.m3OnSurfaceVariant
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                text: root.comment
                visible: text !== ""
                width: parent.width
            }
        }

        Item {
            id: pinButton

            Layout.alignment: Qt.AlignVCenter
            Layout.rightMargin: Appearance.margin.normal
            implicitHeight: 32
            implicitWidth: 32
            visible: root.kind === "app"

            Icon {
                anchors.centerIn: parent
                color: root.isPinned ? Colours.m3Colors.m3Primary : Colours.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.large
                icon: root.isPinned ? "keep" : "keep_off"
            }

            MArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                layerRadius: Appearance.rounding.normal
                onClicked: DockServices.togglePin(root.itemId)
                onEntered: root.rowHovered(root.index)
            }

            Tooltip {
                anchorItem: pinButton
                enabled: root.kind === "app"
                text: root.isPinned ? qsTr("Unpin from Dock") : qsTr("Pin to Dock")
            }
        }
    }
}
