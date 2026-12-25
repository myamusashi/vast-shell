pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property color contentColor: selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
    readonly property real  horizontalInset: Math.max(8, Math.round(Appearance.margin.larger * menuScale))
    readonly property int   itemRadius: Math.max(6, Math.round(Appearance.rounding.smallToken * menuScale))
    readonly property real  pillInset: Math.max(4, Math.round(Appearance.margin.small * menuScale))
    readonly property real  targetPillRadius: {
        if (itemArea.isPressed)
            return Math.max(4, Math.round(Appearance.rounding.extraSmall * menuScale));
        if (selected)
            return height * 0.5;
        return itemRadius;
    }

    property string         disabledLabel: ""
    property string         label: ""
    property string         leadingIcon: ""
    property real           menuScale: 1.0
    property bool           selected: false
    property string         trailingText: ""

    signal                  triggered

    implicitHeight: Math.max(28, Math.round((leadingIcon === "" ? 48 : 56) * menuScale))
    implicitWidth: parent ? parent.width : 200
    opacity: enabled ? 1 : 0.38

    Rectangle {
        id: selectionPill

        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        anchors.left: parent.left
        anchors.leftMargin: root.pillInset
        anchors.right: parent.right
        anchors.rightMargin: root.pillInset
        anchors.top: parent.top
        anchors.topMargin: 2
        color: root.selected ? ColorsService.m3Colors.m3SecondaryContainer : "transparent"
        radius: Math.min(root.targetPillRadius, height * 0.5)
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
        Behavior on radius {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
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
                filled: root.selected
                font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.large * root.menuScale))
                icon: root.leadingIcon
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            color: root.contentColor
            elide: Text.ElideRight
            font.letterSpacing: 0.15
            font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.normal * root.menuScale))
            font.weight: root.selected ? Font.DemiBold : Font.Medium
            grade: root.selected ? 35 : 0
            text: root.label
            verticalAlignment: Text.AlignVCenter
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }

        Icon {
            Layout.alignment: Qt.AlignVCenter
            Layout.maximumWidth: Math.max(12, Math.round(20 * root.menuScale))
            Layout.minimumWidth: Math.max(12, Math.round(20 * root.menuScale))
            Layout.preferredHeight: Math.max(12, Math.round(20 * root.menuScale))
            Layout.preferredWidth: Math.max(12, Math.round(20 * root.menuScale))
            color: ColorsService.m3Colors.m3OnSecondaryContainer
            font.pixelSize: Math.max(10, Math.round(Appearance.fonts.size.large * root.menuScale))
            opacity: root.selected ? 1 : 0
            scale: root.selected ? 1 : 0.4
            themedIcon: IconMap.check
            visible: opacity > 0.01
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on scale {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
        }

        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: root.trailingText !== ""
            visible: active
            sourceComponent: StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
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
        id: itemArea

        anchors.fill: selectionPill
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.enabled
        layerColor: root.contentColor
        layerRadius: selectionPill.radius
        preventStealing: true
        rippleColor: root.contentColor
        onClicked: root.triggered()
    }
}
