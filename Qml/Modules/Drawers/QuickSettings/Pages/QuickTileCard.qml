pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Button {
    id: root

    readonly property color contentColor: root.selected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
    readonly property alias previewHovered: pointerHover.hovered

    property Component      artwork: iconArtwork
    property string         detailName: ""
    property bool           emphasized: false
    property IconPair       glyph: null
    property bool           selected: false
    property string         statusText: ""
    property bool           statusVisible: false
    property string         valueText: statusText

    Accessible.description: root.statusText
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    implicitHeight: Math.ceil((statusVisible ? 44 : 32) * Math.max(1, Appearance.fonts.size.small / 12))
    padding: 2
    Keys.onEnterPressed: root.click()
    Keys.onReturnPressed: root.click()
    background: StyledRect {
        border.color: root.visualFocus ? ColorsService.m3Colors.m3Primary : "transparent"
        border.width: 1
        color: {
            if (root.selected)
                return ColorsService.m3Colors.m3PrimaryContainer;
            if (root.down || root.hovered)
                return ColorsService.m3Colors.m3SurfaceContainerHighest;
            return Qt.alpha(ColorsService.m3Colors.m3SurfaceContainer, 0.55);
        }
        radius: Appearance.rounding.small
    }
    contentItem: ColumnLayout {
        spacing: 1

        Loader {
            Layout.alignment: Qt.AlignHCenter
            sourceComponent: root.artwork
        }

        StyledText {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            color: root.selected ? root.contentColor : ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignHCenter
            text: root.valueText
            visible: root.statusVisible
        }
    }

    HoverHandler {
        id: pointerHover

        cursorShape: Qt.PointingHandCursor
    }

    Tooltip {
        anchorItem: root
        text: root.statusText === "" ? root.text : qsTr("%1 · %2").arg(root.text).arg(root.statusText)
    }

    Component {
        id: iconArtwork

        Icon {
            color: root.emphasized && !root.selected ? ColorsService.m3Colors.m3Primary : root.contentColor
            font.pixelSize: Appearance.fonts.size.larger
            themedIcon: root.glyph
        }
    }
}
