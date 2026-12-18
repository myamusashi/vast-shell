pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

StyledRect {
    id: root

    required property string iconName
    required property string subtitle
    required property string title

    property color           iconBackgroundColor: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.1)
    property color           iconColor: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
    property int             iconSize: Appearance.fonts.size.extraLarge
    property bool            interactive: true
    property color           subtitleColor: ColorsService.m3Colors.m3OnSurface
    property int             subtitleWeight: Font.Medium
    property string          titleBadge: ""
    property color           titleColor: ColorsService.m3Colors.m3OnSurfaceVariant
    property int             titleWeight: Font.Normal

    signal                   clicked

    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainer
    implicitHeight: 70
    radius: Appearance.rounding.normal

    RippleMouseArea {
        anchors.fill: parent
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.interactive
        hoverEnabled: true
        onClicked: root.clicked()
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Appearance.margin.normal
        spacing: Appearance.spacing.normal

        Rectangle {
            Layout.preferredHeight: 50
            Layout.preferredWidth: 50
            color: root.iconBackgroundColor
            radius: Appearance.rounding.small

            Icon {
                anchors.centerIn: parent
                color: root.iconColor
                font.pixelSize: root.iconSize
                icon: root.iconName
                type: Icon.Material
            }
        }

        Column {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                spacing: Appearance.spacing.small
                width: parent.width

                StyledText {
                    Layout.fillWidth: root.titleBadge === ""
                    color: root.titleColor
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: root.titleWeight
                    text: root.title
                }

                StyledText {
                    Layout.fillWidth: true
                    color: root.titleColor
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    text: root.titleBadge
                    visible: root.titleBadge !== ""
                }
            }

            StyledText {
                color: root.subtitleColor
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: root.subtitleWeight
                text: root.subtitle
                width: parent.width
            }
        }
    }
}
