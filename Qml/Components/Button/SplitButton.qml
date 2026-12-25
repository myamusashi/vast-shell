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
    readonly property int      hoveredInnerRadius: effectiveHeight >= 56 ? Appearance.rounding.medium : Appearance.rounding.smallToken
    readonly property int      innerRadius: effectiveHeight >= 64 ? Appearance.rounding.medium : (effectiveHeight >= 56 ? Appearance.rounding.smallToken : Appearance.rounding.extraSmall)
    readonly property bool     mainHovered: mainHoverHandler.hovered
    readonly property bool     mainPressed: mainTapHandler.pressed
    readonly property bool     menuHovered: menuHoverHandler.hovered
    readonly property bool     menuPressed: menuTapHandler.pressed
    readonly property int      pressedInnerRadius: effectiveHeight >= 56 ? Appearance.rounding.largeIncreased : Appearance.rounding.medium
    readonly property color    resolvedContainerColor: {
        if (variant === "outlined")
            return "transparent";
        if (variant === "filled")
            return ColorsService.m3Colors.m3Primary;
        if (variant === "elevated")
            return ColorsService.m3Colors.m3SurfaceContainerLow;
        if (variant === "tonal")
            return ColorsService.m3Colors.m3SecondaryContainer;
        return containerColor;
    }
    readonly property color    resolvedContentColor: {
        if (variant === "filled")
            return ColorsService.m3Colors.m3OnPrimary;
        if (variant === "elevated" || variant === "outlined")
            return ColorsService.m3Colors.m3Primary;
        if (variant === "tonal")
            return ColorsService.m3Colors.m3OnSecondaryContainer;
        return contentColor;
    }
    readonly property int      segmentCount: ModelAdapter.countOf(model)
    readonly property int      segmentHeight: {
        if (buttonSize === "xs")
            return 32;
        if (buttonSize === "s")
            return 40;
        if (buttonSize === "m")
            return 48;
        if (buttonSize === "l")
            return 56;
        if (buttonSize === "xl")
            return 64;
        return compact ? 32 : 40;
    }

    property string            buttonSize: ""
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
    property string            variant: ""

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
    Behavior on opacity {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    Keys.onReturnPressed: event => {
        if (enabled) {
            mainRipple.burst(mainSegment.width * 0.5, mainSegment.height * 0.5);
            clicked();
            event.accepted = true;
        }
    }
    Keys.onSpacePressed: event => {
        if (enabled) {
            mainRipple.burst(mainSegment.width * 0.5, mainSegment.height * 0.5);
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

        readonly property real targetInner: {
            if (!root.hasMenu)
                return root.effectiveHeight * 0.5;
            if (root.mainPressed)
                return root.pressedInnerRadius;
            if (root.mainHovered)
                return root.hoveredInnerRadius;
            return root.innerRadius;
        }

        activeFocusOnTab: root.enabled
        border.color: root.variant === "outlined" ? ColorsService.m3Colors.m3OutlineVariant : "transparent"
        border.width: root.variant === "outlined" ? 1 : 0
        bottomLeftRadius: Appearance.rounding.full
        bottomRightRadius: targetInner
        color: root.resolvedContainerColor
        height: root.effectiveHeight
        topLeftRadius: Appearance.rounding.full
        topRightRadius: targetInner
        width: {
            if (root.leadingFillsWidth || root.compact)
                return root.width - (root.hasMenu ? 2 + menuSegment.width : 0);
            if (root.fillWidth)
                return root.distributedSegmentWidth;
            return root.hasMenu ? root.implicitWidth - 2 - menuSegment.width : root.implicitWidth;
        }
        x: 0
        Behavior on bottomRightRadius {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
        Behavior on topRightRadius {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        Keys.onReturnPressed: event => {
            if (root.enabled) {
                mainRipple.burst(width * 0.5, height * 0.5);
                root.clicked();
                event.accepted = true;
            }
        }
        Keys.onSpacePressed: event => {
            if (root.enabled) {
                mainRipple.burst(width * 0.5, height * 0.5);
                root.clicked();
                event.accepted = true;
            }
        }

        Elevation {
            level: root.mainHovered && !root.mainPressed ? 2 : 1
            radius: mainSegment.bottomLeftRadius
            visible: root.variant === "elevated" && root.enabled
        }

        StateLayer {
            anchors.fill: parent
            bottomLeftRadius: mainSegment.bottomLeftRadius
            bottomRightRadius: mainSegment.bottomRightRadius
            color: root.resolvedContentColor
            layerEnabled: root.enabled
            layerFocused: mainSegment.activeFocus
            layerHovered: root.mainHovered
            layerPressed: root.mainPressed
            topLeftRadius: mainSegment.topLeftRadius
            topRightRadius: mainSegment.topRightRadius
        }

        RippleEffect {
            id: mainRipple

            anchors.fill: parent
            bottomLeftRadius: mainSegment.bottomLeftRadius
            bottomRightRadius: mainSegment.bottomRightRadius
            color: root.resolvedContentColor
            topLeftRadius: mainSegment.topLeftRadius
            topRightRadius: mainSegment.topRightRadius
            visible: root.enabled
        }

        FocusRing {
            active: root.enabled && mainSegment.activeFocus
            bottomLeftRadius: mainSegment.bottomLeftRadius
            bottomRightRadius: mainSegment.bottomRightRadius
            topLeftRadius: mainSegment.topLeftRadius
            topRightRadius: mainSegment.topRightRadius
        }

        RowLayout {
            id: mainRow

            anchors.centerIn: parent
            spacing: Math.max(4, Math.round(root.effectiveHeight * 0.2))
            width: root.compact ? Math.min(implicitWidth, Math.max(0, parent.width - 16)) : implicitWidth

            Icon {
                color: root.resolvedContentColor
                font.pixelSize: root.icon.size
                icon: root.icon.name
                visible: root.icon.name !== ""
            }

            StyledText {
                Layout.fillWidth: root.compact
                color: root.resolvedContentColor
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
            onCanceled: mainRipple.cancel()
            onPressedChanged: {
                if (pressed)
                    mainRipple.press(point.pressPosition.x, point.pressPosition.y);
                else
                    mainRipple.release();
            }
            onTapped: root.clicked()
        }
    }

    StyledRect {
        id: menuSegment

        readonly property real targetInner: {
            if (root.menuOpen)
                return root.effectiveHeight * 0.5;
            if (root.menuPressed)
                return root.pressedInnerRadius;
            if (root.menuHovered)
                return root.hoveredInnerRadius;
            return root.innerRadius;
        }

        activeFocusOnTab: root.enabled
        border.color: root.variant === "outlined" ? ColorsService.m3Colors.m3OutlineVariant : "transparent"
        border.width: root.variant === "outlined" ? 1 : 0
        bottomLeftRadius: targetInner
        bottomRightRadius: Appearance.rounding.full
        color: root.resolvedContainerColor
        height: root.effectiveHeight
        topLeftRadius: targetInner
        topRightRadius: Appearance.rounding.full
        visible: root.hasMenu
        width: menuRow.implicitWidth + Math.max(8, Math.round(root.effectiveHeight * 0.4))
        x: mainSegment.width + 2
        Behavior on bottomLeftRadius {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        Behavior on color {
            CAnim {
                speed: CAnim.Fast
            }
        }
        Behavior on topLeftRadius {
            SpatialAnim {
                speed: SpatialAnim.Fast
            }
        }
        Keys.onReturnPressed: event => {
            if (root.enabled) {
                menuRipple.burst(width * 0.5, height * 0.5);
                root.toggleMenu();
                event.accepted = true;
            }
        }
        Keys.onSpacePressed: event => {
            if (root.enabled) {
                menuRipple.burst(width * 0.5, height * 0.5);
                root.toggleMenu();
                event.accepted = true;
            }
        }

        Elevation {
            level: root.menuHovered && !root.menuPressed ? 2 : 1
            radius: menuSegment.bottomRightRadius
            visible: root.variant === "elevated" && root.enabled
        }

        StateLayer {
            anchors.fill: parent
            bottomLeftRadius: menuSegment.bottomLeftRadius
            bottomRightRadius: menuSegment.bottomRightRadius
            color: root.resolvedContentColor
            layerEnabled: root.enabled
            layerFocused: menuSegment.activeFocus
            layerHovered: root.menuHovered || root.menuOpen
            layerPressed: root.menuPressed
            topLeftRadius: menuSegment.topLeftRadius
            topRightRadius: menuSegment.topRightRadius
        }

        RippleEffect {
            id: menuRipple

            anchors.fill: parent
            bottomLeftRadius: menuSegment.bottomLeftRadius
            bottomRightRadius: menuSegment.bottomRightRadius
            color: root.resolvedContentColor
            topLeftRadius: menuSegment.topLeftRadius
            topRightRadius: menuSegment.topRightRadius
            visible: root.enabled
        }

        FocusRing {
            active: root.enabled && menuSegment.activeFocus
            bottomLeftRadius: menuSegment.bottomLeftRadius
            bottomRightRadius: menuSegment.bottomRightRadius
            topLeftRadius: menuSegment.topLeftRadius
            topRightRadius: menuSegment.topRightRadius
        }

        RowLayout {
            id: menuRow

            anchors.centerIn: parent
            spacing: 8

            Icon {
                color: root.variant !== "" ? root.resolvedContentColor : root.menuIcon.color
                font.pixelSize: root.menuIcon.size
                icon: root.menuIcon.name
                rotation: root.menuOpen ? 180 : 0
                Behavior on rotation {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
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
            onCanceled: menuRipple.cancel()
            onPressedChanged: {
                if (pressed)
                    menuRipple.press(point.pressPosition.x, point.pressPosition.y);
                else
                    menuRipple.release();
            }
            onTapped: root.toggleMenu()
        }
    }

    component IconComponent: QtObject {
        property color  color: ColorsService.m3Colors.m3OnSecondaryContainer
        property string name: ""
        property int    size: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.2)
    }
    component MenuIconComponent: QtObject {
        property color  color: ColorsService.m3Colors.m3OnSecondaryContainer
        property string name: "keyboard_arrow_down"
        property int    size: root.compact ? Appearance.fonts.size.large : Math.round(Appearance.fonts.size.large * 1.2)
    }
}
