pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

StyledRect {
    id: root

    required property string categoryId
    required property string glyph
    required property string label
    required property int    resultCount

    readonly property color  primaryTextColor: selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
    readonly property color  secondaryTextColor: selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant

    property bool            selected: false

    signal                   categoryClicked(string categoryId)

    color: root.selected ? ColorsService.m3Colors.m3SecondaryContainer : "transparent"
    implicitHeight: Math.max(40, Math.ceil(contentRow.implicitHeight) + Appearance.padding.small * 2)
    implicitWidth: 160
    radius: Appearance.rounding.large
    Behavior on color {
        CAnim {}
    }

    RowLayout {
        id: contentRow

        spacing: Appearance.spacing.normal

        anchors {
            fill: parent
            leftMargin: Appearance.margin.normal
            rightMargin: Appearance.margin.normal
        }

        Icon {
            Layout.minimumHeight: 24
            Layout.minimumWidth: 24
            color: root.secondaryTextColor
            font.pixelSize: Appearance.fonts.size.larger
            icon: root.glyph
            Behavior on color {
                CAnim {}
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: root.primaryTextColor
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: root.selected ? Font.Medium : Font.Normal
            text: root.label
        }

        StyledText {
            color: root.secondaryTextColor
            font.pixelSize: Appearance.fonts.size.small
            text: root.resultCount
        }
    }

    RippleMouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.categoryClicked(root.categoryId)
    }
}
