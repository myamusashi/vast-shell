pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property real expandedItemHeight: 56
    readonly property real iconCellSize: 24
    readonly property real iconCellX: Appearance.margin.normal

    property bool          badgeDot: false
    property string        badgeText: ""
    property bool          expanded: true
    property bool          firstInSection: false
    property string        icon: ""
    property string        label: ""
    property bool          selected: false
    property IconPair      themedIcon: null

    signal                 triggered

    activeFocusOnTab: true
    implicitHeight: expandedItemHeight
    implicitWidth: parent ? parent.width : 200
    Keys.onReturnPressed: event => {
        root.triggered();
        event.accepted = true;
    }
    Keys.onSpacePressed: event => {
        root.triggered();
        event.accepted = true;
    }

    Item {
        id: background

        anchors.fill: parent

        Rectangle {
            id: activeIndicatorPill

            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3SecondaryContainer
            height: parent.height
            opacity: root.selected ? 1 : 0
            radius: area.isPressed ? Appearance.rounding.medium : Appearance.rounding.full
            width: root.selected ? parent.width : Math.round(parent.width * 0.45)
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on radius {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on width {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
        }
    }

    FocusRing {
        active: root.activeFocus
        radius: activeIndicatorPill.radius
    }

    Item {
        id: iconCell

        anchors.verticalCenter: background.verticalCenter
        height: root.iconCellSize
        width: root.iconCellSize
        x: root.expanded ? root.iconCellX : Math.round((root.width - width) / 2)
        Behavior on x {
            SpatialAnim {
                speed: SpatialAnim.Default
            }
        }

        Icon {
            anchors.centerIn: parent
            color: root.selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
            filled: root.selected
            font.pixelSize: Appearance.fonts.size.larger
            icon: root.icon
            themedIcon: root.themedIcon
            Behavior on color {
                CAnim {
                    speed: CAnim.Fast
                }
            }
        }

        Loader {
            anchors.left: parent.right
            anchors.leftMargin: root.badgeText !== "" ? -10 : -4
            anchors.top: parent.top
            anchors.topMargin: -4
            active: root.badgeDot || root.badgeText !== ""
            visible: active
            sourceComponent: RailBadge {
                dot: root.badgeDot
                text: root.badgeText
            }
        }
    }

    StyledText {
        id: labelText

        anchors.left: iconCell.right
        anchors.leftMargin: Appearance.spacing.normal
        anchors.right: parent.right
        anchors.rightMargin: Appearance.margin.normal
        anchors.verticalCenter: background.verticalCenter
        color: root.selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.normal
        font.weight: root.selected ? Font.DemiBold : Font.Normal
        grade: root.selected ? 40 : 0
        horizontalAlignment: Text.AlignLeft
        opacity: root.expanded ? 1 : 0
        text: root.label
        visible: opacity > 0.01
        wrapMode: Text.NoWrap
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
        Behavior on opacity {
            EffectsAnim {
                speed: EffectsAnim.Fast
            }
        }
    }

    RippleMouseArea {
        id: area

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        isFocused: root.activeFocus
        layerColor: root.selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
        layerRadius: activeIndicatorPill.radius
        rippleColor: root.selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurface
        onClicked: root.triggered()
    }
}
