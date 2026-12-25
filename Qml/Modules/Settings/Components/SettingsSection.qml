pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

AbstractButton {
    id: root

    property string summary: ""

    Layout.fillWidth: true
    Accessible.description: summary
    Accessible.name: text
    checkable: true
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    implicitHeight: Math.max(32, implicitContentHeight + 4)
    implicitWidth: implicitContentWidth
    padding: 0
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    background: Rectangle {
        border.color: ColorsService.m3Colors.m3Primary
        border.width: root.visualFocus ? 2 : 0
        color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, root.down ? 0.12 : root.hovered ? 0.08 : 0)
        radius: Appearance.rounding.small
    }
    contentItem: RowLayout {
        spacing: Appearance.spacing.small

        Icon {
            color: ColorsService.m3Colors.m3Primary
            font.pixelSize: Appearance.fonts.size.larger
            rotation: root.checked ? 180 : 0
            themedIcon: IconMap.expandMore
            Behavior on rotation {
                NAnim {
                    duration: Appearance.animations.durations.small
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.DemiBold
            text: root.text
            wrapMode: Text.Wrap
        }

        StyledText {
            Layout.maximumWidth: 260
            Layout.rightMargin: Appearance.margin.small
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.medium
            text: root.summary
            visible: text !== ""
        }
    }
}
