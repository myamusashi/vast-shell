pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property real horizontalInset: Math.max(6, Math.round(Appearance.margin.larger * menuScale))
    readonly property int  itemRadius: Math.max(4, Math.round(Appearance.rounding.small * menuScale))

    property string        disabledLabel: ""
    property string        label: ""
    property string        leadingIcon: ""
    property real          menuScale: 1.0
    property bool          selected: false
    property string        trailingText: ""

    signal                 triggered

    implicitHeight: Math.max(28, Math.round((leadingIcon === "" ? 48 : 56) * menuScale))
    implicitWidth: parent ? parent.width : 200
    opacity: enabled ? 1 : 0.38

    Rectangle {
        anchors.fill: parent
        anchors.rightMargin: root.horizontalInset
        color: ColorsService.m3Colors.m3SecondaryContainer
        radius: root.itemRadius
        visible: root.selected
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.horizontalInset
        anchors.rightMargin: root.horizontalInset

        Loader {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: Math.max(14, Math.round(24 * root.menuScale))
            Layout.preferredWidth: Math.max(14, Math.round(24 * root.menuScale))
            active: root.leadingIcon !== ""
            visible: active
            sourceComponent: Icon {
                color: root.selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.large * root.menuScale))
                icon: root.leadingIcon
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            color: root.selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.family: Fonts.sans
            font.letterSpacing: 0.15
            font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.normal * root.menuScale))
            font.weight: Font.Medium
            text: root.label
            verticalAlignment: Text.AlignVCenter
        }

        Icon {
            Layout.alignment: Qt.AlignVCenter
            Layout.maximumWidth: Math.max(12, Math.round(20 * root.menuScale))
            Layout.minimumWidth: Math.max(12, Math.round(20 * root.menuScale))
            Layout.preferredHeight: Math.max(12, Math.round(20 * root.menuScale))
            Layout.preferredWidth: Math.max(12, Math.round(20 * root.menuScale))
            color: ColorsService.m3Colors.m3OnSecondaryContainer
            font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.large * root.menuScale))
            themedIcon: IconMap.check
            visible: root.selected
        }

        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: root.trailingText !== ""
            visible: active
            sourceComponent: Text {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.family: Fonts.sans
                font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.normal * root.menuScale))
                text: root.trailingText
                verticalAlignment: Text.AlignVCenter
            }
        }

        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: !root.enabled && root.disabledLabel !== ""
            visible: active
            sourceComponent: StyledRect {
                Layout.minimumWidth: badgeText.implicitWidth + Math.max(6, Math.round(10 * root.menuScale))
                Layout.preferredHeight: Math.max(16, Math.round(24 * root.menuScale))
                Layout.preferredWidth: badgeText.implicitWidth + Math.max(6, Math.round(10 * root.menuScale))
                radius: Math.max(4, Math.round(Appearance.rounding.normal * root.menuScale))

                StyledText {
                    id: badgeText

                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3Error
                    font.pixelSize: Math.max(9, Math.round(Appearance.fonts.size.small * root.menuScale))
                    font.weight: Font.Medium
                    text: root.disabledLabel
                }
            }
        }
    }

    RippleMouseArea {
        enabled: root.enabled
        layerRadius: root.itemRadius
        preventStealing: true
        onClicked: root.triggered()
    }
}
