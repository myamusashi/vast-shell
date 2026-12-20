pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services
import qs.Services.Theme
import qs.Core.Utils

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

    readonly property bool   isPinned: root.kind === "app" && DockService.pinnedIds.includes(root.itemId)

    signal                   rowClicked(int rowIndex)
    signal                   rowHovered(int rowIndex)

    implicitHeight: Math.max(50, Math.ceil(rowContent.implicitHeight) + Appearance.padding.small * 2)
    implicitWidth: 300

    RippleMouseArea {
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
                color: ColorsService.m3Colors.m3OnSurfaceVariant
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
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.large
                font.weight: Font.DemiBold
                fullText: root.name
                searchText: LauncherService.rowSearchText
                width: parent.width
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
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
                color: root.isPinned ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: root.isPinned ? IconMap.keep : IconMap.keepOff
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                layerRadius: Appearance.rounding.normal
                onClicked: DockService.togglePin(root.itemId)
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
