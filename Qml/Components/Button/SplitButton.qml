pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    readonly property real     contentScale: effectiveHeight / segmentHeight
    readonly property real     distributedSegmentWidth: segmentCount > 0 ? (width - (segmentCount - 1) * 2) / segmentCount : width
    readonly property int      effectiveHeight: height > 0 ? height : segmentHeight
    readonly property bool     hasMenu: ModelAdapter.countOf(model) > 0
    readonly property int      innerRadius: 8
    readonly property bool     mainHovered: mainHoverHandler.hovered
    readonly property bool     mainPressed: mainTapHandler.pressed
    readonly property bool     menuHovered: menuHoverHandler.hovered
    readonly property bool     menuPressed: menuTapHandler.pressed
    readonly property int      pressedInnerRadius: 4
    readonly property int      segmentCount: ModelAdapter.countOf(model)
    readonly property int      segmentHeight: compact ? 32 : 40

    property bool              compact: false
    property color             containerColor: ColorsService.m3Colors.m3SecondaryContainer
    property color             contentColor: ColorsService.m3Colors.m3OnSecondaryContainer
    property int               currentIndex: -1
    property var               disabledLabel: modelData => ""
    property bool              fillWidth: false
    property IconComponent     icon: IconComponent {}
    property var               isItemEnabled: modelData => true
    property bool              leadingFillsWidth: false
    property MenuIconComponent menuIcon: MenuIconComponent {}
    property bool              menuOpen: false
    property var               model: []
    property bool              showScrollBar: false
    property string            text: ""
    property string            textRole: "text"
    property int               textSize: compact ? Appearance.fonts.size.medium : Appearance.fonts.size.normal

    signal                     clicked
    signal                     menuItemActivated(int index)

    function                   openMenu() {
        if (!enabled || !hasMenu)
            return;
        menuLoader.active = true;
        (menuLoader.item as DropdownMenu).open();
    }

    function                   toggleMenu() {
        if (!enabled || !hasMenu)
            return;
        if (root.menuOpen)
            (menuLoader.item as DropdownMenu)?.close();
        else
            openMenu();
    }

    implicitHeight: segmentHeight
    implicitWidth: {
        let w = mainRow.implicitWidth + Math.max(16, Math.round(effectiveHeight * 0.8));
        if (hasMenu)
            w += 2 + menuRow.implicitWidth + Math.max(8, Math.round(effectiveHeight * 0.4));
        return compact ? Math.min(280, w) : w;
    }
    opacity: enabled ? 1 : 0.38
    Keys.onReturnPressed: event => {
        if (enabled) {
            clicked();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: event => {
        if (enabled) {
            clicked();
            event.accepted = true;
        }
    }

    Loader {
        id: menuLoader

        active: false
        sourceComponent: DropdownMenu {
            anchorItem: root
            closePolicy: Popup.CloseOnPressOutsideParent | Popup.CloseOnEscape
            currentIndex: root.currentIndex
            disabledLabel: root.disabledLabel
            isItemEnabled: root.isItemEnabled
            maxWidth: root.width
            menuScale: root.contentScale
            model: root.model
            popupParent: root
            showScrollBar: root.showScrollBar
            textRole: root.textRole
            onAboutToHide: root.menuOpen = false
            onAboutToShow: root.menuOpen = true
            onActivated: index => {
                root.currentIndex = index;
                root.menuItemActivated(index);
                close();
            }
            onClosed: menuLoader.active = false
        }
    }

    StyledRect {
        id: mainSegment

        activeFocusOnTab: root.enabled
        bottomLeftRadius: Appearance.rounding.full
        bottomRightRadius: root.mainPressed ? root.pressedInnerRadius : root.innerRadius
        color: root.containerColor
        height: root.effectiveHeight
        topLeftRadius: Appearance.rounding.full
        topRightRadius: root.mainPressed ? root.pressedInnerRadius : root.innerRadius
        width: {
            if (root.leadingFillsWidth || root.compact)
                return root.width - (root.hasMenu ? 2 + menuSegment.width : 0);
            if (root.fillWidth)
                return root.distributedSegmentWidth;
            return root.hasMenu ? root.implicitWidth - 2 - menuSegment.width : root.implicitWidth;
        }
        x: 0
        Behavior on bottomRightRadius {
            NAnim {
                duration: Appearance.animations.durations.normal
                easing.type: Easing.OutBack
            }
        }
        Behavior on topRightRadius {
            NAnim {
                duration: Appearance.animations.durations.normal
                easing.type: Easing.OutBack
            }
        }
        Keys.onReturnPressed: event => {
            if (root.enabled) {
                root.clicked();
                event.accepted = true;
            }
        }
        Keys.onSpacePressed: event => {
            if (root.enabled) {
                root.clicked();
                event.accepted = true;
            }
        }

        StyledRect {
            id: mainOverlay

            anchors.fill: parent
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            color: root.contentColor
            opacity: root.mainHovered || root.mainPressed ? (root.mainPressed ? 0.12 : 0.08) : 0
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
        }

        Rectangle {
            anchors.fill: parent
            border.color: ColorsService.m3Colors.m3Primary
            border.width: 2
            bottomLeftRadius: mainSegment.bottomLeftRadius
            bottomRightRadius: mainSegment.bottomRightRadius
            color: "transparent"
            opacity: mainSegment.activeFocus ? 1 : 0
            topLeftRadius: mainSegment.topLeftRadius
            topRightRadius: mainSegment.topRightRadius
        }

        RowLayout {
            id: mainRow

            anchors.centerIn: parent
            width: root.compact ? Math.min(implicitWidth, Math.max(0, parent.width - 16)) : implicitWidth
            spacing: Math.max(4, Math.round(root.effectiveHeight * 0.2))

            Icon {
                color: root.contentColor
                font.pixelSize: root.icon.size
                icon: root.icon.name
                visible: root.icon.name !== ""
            }

            StyledText {
                Layout.fillWidth: root.compact
                color: root.contentColor
                font.pixelSize: root.textSize
                font.weight: Font.Medium
                text: root.text
                visible: root.text !== ""
            }
        }

        HoverHandler {
            id: mainHoverHandler

            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        TapHandler {
            id: mainTapHandler

            enabled: root.enabled
            onTapped: root.clicked()
        }
    }

    StyledRect {
        id: menuSegment

        activeFocusOnTab: root.enabled
        bottomLeftRadius: root.innerRadius
        bottomRightRadius: Appearance.rounding.full
        color: root.containerColor
        height: root.effectiveHeight
        topLeftRadius: root.innerRadius
        topRightRadius: Appearance.rounding.full
        visible: root.hasMenu
        width: menuRow.implicitWidth + Math.max(8, Math.round(root.effectiveHeight * 0.4))
        x: mainSegment.width + 2

        // qmllint disable
        states: [
            State {
                name: "menu_open"
                when: root.menuOpen

                PropertyChanges {
                    bottomLeftRadius: root.effectiveHeight * 0.5
                    target: menuSegment
                    topLeftRadius: root.effectiveHeight * 0.5
                }
            },
            State {
                name: "menu_pressed"
                when: root.menuPressed

                PropertyChanges {
                    bottomLeftRadius: root.pressedInnerRadius
                    target: menuSegment
                    topLeftRadius: root.pressedInnerRadius
                }
            }
        ]
        // qmllint enable

        transitions: Transition {
            from: "*"
            to: "*"

            NAnim {
                duration: Appearance.animations.durations.normal
                easing.type: Easing.OutBack
                properties: "topLeftRadius,bottomLeftRadius"
            }
        }
        Keys.onReturnPressed: event => {
            if (root.enabled) {
                root.toggleMenu();
                event.accepted = true;
            }
        }
        Keys.onSpacePressed: event => {
            if (root.enabled) {
                root.toggleMenu();
                event.accepted = true;
            }
        }

        StyledRect {
            id: menuOverlay

            anchors.fill: parent
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            color: root.contentColor
            opacity: root.menuHovered || root.menuPressed || root.menuOpen ? (root.menuPressed ? 0.12 : 0.08) : 0
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
        }

        Rectangle {
            anchors.fill: parent
            border.color: ColorsService.m3Colors.m3Primary
            border.width: 2
            bottomLeftRadius: menuSegment.bottomLeftRadius
            bottomRightRadius: menuSegment.bottomRightRadius
            color: "transparent"
            opacity: menuSegment.activeFocus ? 1 : 0
            topLeftRadius: menuSegment.topLeftRadius
            topRightRadius: menuSegment.topRightRadius
        }

        RowLayout {
            id: menuRow

            anchors.centerIn: parent
            spacing: 8

            Icon {
                color: root.menuIcon.color
                font.pixelSize: root.menuIcon.size
                icon: root.menuIcon.name
                rotation: root.menuOpen ? 180 : 0
                Behavior on rotation {
                    NAnim {}
                }
            }
        }

        HoverHandler {
            id: menuHoverHandler

            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        TapHandler {
            id: menuTapHandler

            enabled: root.enabled
            onTapped: root.toggleMenu()
        }
    }

    component IconComponent: QtObject {
        property color  color: ColorsService.m3Colors.m3OnSecondaryContainer
        property string name: ""
        property int    size: root.compact ? Appearance.fonts.size.large : Appearance.fonts.size.large * 1.2
    }
    component MenuIconComponent: QtObject {
        property color  color: ColorsService.m3Colors.m3OnSecondaryContainer
        property string name: "keyboard_arrow_down"
        property int    size: root.compact ? Appearance.fonts.size.large : Appearance.fonts.size.large * 1.2
    }
}
