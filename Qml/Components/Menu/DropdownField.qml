pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property string displayText: ModelAdapter.displayText(model, currentIndex, textRole, placeholderText)
    readonly property bool   isOpenOrFocused: dropdownMenu.opened || activeFocus
    readonly property real   targetRadius: {
        if (fieldArea.isPressed)
            return Appearance.rounding.extraSmall;
        return compact ? Appearance.rounding.smallToken : Appearance.rounding.medium;
    }

    property bool            compact: false
    property int             currentIndex: -1
    property var             currentValue: null
    property var             disabledLabel: model => qsTr("N/A")
    property var             isItemActive: (model, itemIndex) => itemIndex === currentIndex
    property var             isItemEnabled: model => true
    property alias           model: dropdownMenu.model
    property string          placeholderText: qsTr("Select…")
    property bool            showScrollBar: false
    property string          textRole: "display"
    property string          valueRole: ""

    signal                   activated(int index)

    function                 syncIndex(): void {
        if (valueRole === "" || currentValue === null || currentValue === undefined)
            return;
        const index = ModelAdapter.indexOfValue(model, valueRole, currentValue);
        if (index >= 0)
            currentIndex = index;
    }

    activeFocusOnTab: enabled
    implicitHeight: compact ? 30 : 48
    implicitWidth: 280
    opacity: enabled ? 1 : 0.38
    Component.onCompleted: syncIndex()
    Keys.onReturnPressed: event => {
        if (enabled) {
            if (dropdownMenu.opened)
                dropdownMenu.close();
            else
                dropdownMenu.open();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: event => {
        if (enabled) {
            if (dropdownMenu.opened)
                dropdownMenu.close();
            else
                dropdownMenu.open();
            event.accepted = true;
        }
    }
    onCurrentValueChanged: syncIndex()
    onModelChanged: syncIndex()
    onValueRoleChanged: syncIndex()

    StyledRect {
        id: fieldSurface

        anchors.fill: parent
        border.color: root.isOpenOrFocused ? ColorsService.m3Colors.m3Primary : (fieldArea.isHovered ? ColorsService.m3Colors.m3OnSurface : Qt.alpha(ColorsService.m3Colors.m3Outline, 0.5))
        border.width: root.isOpenOrFocused ? 2 : 1
        color: ColorsService.m3Colors.m3Surface
        radius: root.targetRadius
        Behavior on border.color {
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

    FocusRing {
        active: root.enabled && root.activeFocus
        radius: fieldSurface.radius
    }

    RippleMouseArea {
        id: fieldArea

        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        enabled: root.enabled
        isFocused: root.activeFocus
        layerColor: ColorsService.m3Colors.m3OnSurface
        layerRadius: fieldSurface.radius
        rippleColor: ColorsService.m3Colors.m3OnSurface
        onClicked: {
            if (dropdownMenu.opened)
                dropdownMenu.close();
            else
                dropdownMenu.open();
        }
        onWheel: wheel => wheel.accepted = false

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.compact ? Appearance.margin.smaller : Appearance.margin.normal
            anchors.rightMargin: root.compact ? Appearance.margin.smaller : Appearance.margin.normal
            spacing: Appearance.spacing.small

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                color: root.currentIndex < 0 ? ColorsService.m3Colors.m3OnSurfaceVariant : ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: root.compact ? Appearance.fonts.size.medium : Appearance.fonts.size.normal
                font.weight: Font.Medium
                text: root.displayText
                Behavior on color {
                    CAnim {
                        speed: CAnim.Fast
                    }
                }
            }

            Item {
                Layout.alignment: Qt.AlignCenter
                Layout.preferredHeight: root.compact ? 18 : 24
                Layout.preferredWidth: root.compact ? 18 : 24
                rotation: dropdownMenu.opened ? 180 : 0
                transformOrigin: Item.Center
                Behavior on rotation {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    color: root.isOpenOrFocused ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: root.compact ? Appearance.fonts.size.larger : Appearance.fonts.size.extraLarge
                    horizontalAlignment: Text.AlignHCenter
                    themedIcon: IconMap.keyboardArrowDown
                    Behavior on color {
                        CAnim {
                            speed: CAnim.Fast
                        }
                    }
                }
            }
        }
    }

    DropdownMenu {
        id: dropdownMenu

        anchorItem: root
        currentIndex: root.currentIndex
        disabledLabel: root.disabledLabel
        isItemActive: root.isItemActive
        isItemEnabled: root.isItemEnabled
        showScrollBar: root.showScrollBar
        textRole: root.textRole
        onActivated: index => {
            root.currentIndex = index;
            root.activated(index);
        }
    }
}
