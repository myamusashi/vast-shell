pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base.DrawerComponents
import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

Scope {
    id: root

    required property bool         dotHovered
    required property real         dotX
    required property ShellScreen  monitor
    required property ScreenBorder screenBorder
    // `toplevels` arrives already ordered with that workspace's last focused
    // window first.
    required property var          toplevels

    readonly property real         barBottom: Math.round(root.screenBorder.topThickness)
    readonly property real         boardHeight: Math.min(root.maxBoardHeight, Math.ceil(root.shownRows * root.cellSize + Math.max(0, root.shownRows - 1) * root.cellGap + root.cardPadding * 2))
    readonly property real         boardWidth: Math.min(Math.max(160, Math.floor((root.monitor ? root.monitor.width : 1280) - 96)), Math.ceil(root.shownColumns * root.cellSize + Math.max(0, root.shownColumns - 1) * root.cellGap + root.cardPadding * 2))
    readonly property real         cardPadding: Appearance.padding.small
    readonly property real         cellGap: Appearance.margin.small
    readonly property int          cells: 9
    readonly property real         cellSize: {
        const screenHeight = root.monitor ? root.monitor.height : 720;
        const maxGridH     = Math.max(160, Math.floor(screenHeight - root.barBottom - GlobalStates.reservedBottomSpace - root.shadowPadding - 24) - root.cardPadding * 2 - 2 * root.cellGap);
        return Math.max(96, Math.min(150, Math.floor(maxGridH / 3)));
    }
    readonly property int          columns: 3
    readonly property real         maxBoardHeight: Math.ceil(3 * root.cellSize + 2 * root.cellGap + root.cardPadding * 2)
    readonly property list<var>    orderedToplevels: {
        const live = [...(root.toplevels ?? [])].slice(0, root.cells);
        if (root.latchedOrder.length === 0)
            return live;

        const byAddress = {};
        for (const toplevel of live)
            byAddress[toplevel.address] = toplevel;

        return root.latchedOrder.map(address => byAddress[address]).filter(toplevel => toplevel !== undefined);
    }
    readonly property real         shadowPadding: root.screenBorder.shadowPadding
    readonly property bool         showing: root.shownCount > 0 && (root.dotHovered || root.pointerInside || root.grace)
    readonly property int          shownColumns: Math.min(root.columns, root.shownCount)
    readonly property int          shownCount: root.orderedToplevels.length
    readonly property int          shownRows: Math.ceil(root.shownCount / root.columns)

    // Grace window between leaving the dot and the board actually closing, so
    // the pointer can travel down onto the board.
    property bool                  grace: false
    // Cell currently under the pointer, -1 when it is off the grid
    property int                   hoveredIndex: -1
    // Cell order as it stood when the board opened; empty while it is closed.
    property var                   latchedOrder: []
    // Whether the window is mapped. Split from `showing` so the surface stays
    // up for the whole close animation and is only unmapped once closed.
    property bool                  mapped: false
    property bool                  pointerInside: false

    function                       activateCell(index: int): void {
        if (index < 0)
            return;
        root.orderedToplevels[index]?.wayland?.activate();
    }

    // Cell under a board-relative point, or -1 outside the grid.

    function                       cellAt(x: real, y: real): int {
        const column = Math.floor((x - root.cardPadding) / (root.cellSize + root.cellGap));
        const row    = Math.floor((y - root.cardPadding) / (root.cellSize + root.cellGap));
        if (column < 0 || column >= root.shownColumns || row < 0 || row >= root.shownRows)
            return -1;
        const index = row * root.columns + column;
        return index < root.shownCount ? index : -1;
    }

    // Freeze the hovered workspace's window list, so the board keeps showing it
    // after the pointer has left the dot.

    function                       latch(): void {
        const latched = root.latchOrder(root.toplevels);
        if (latched.length > 0 && latched.join() !== root.latchedOrder.join())
            root.latchedOrder = latched;
    }

    // Snapshot the display order at open time, so it outlives the activation
    // the click is about to cause.

    function                       latchOrder(list: var): var {
        return [...(list ?? [])].slice(0, root.cells).map(toplevel => toplevel.address);
    }

    onDotHoveredChanged: {
        if (root.dotHovered) {
            closeTimer.stop();
            root.grace = false;
        } else {
            closeTimer.restart();
            root.grace = true;
        }
    }
    onShowingChanged: {
        if (root.showing) {
            hideTimer.stop();
            root.hoveredIndex = -1;
            root.mapped       = true;
        } else {
            hideTimer.restart();
        }
    }
    onToplevelsChanged: root.latch()

    Timer {
        id: closeTimer

        interval: Appearance.animations.durations.small
        onTriggered: {
            root.pointerInside = false;
            root.grace         = false;
        }
    }

    Timer {
        id: hideTimer

        interval: Appearance.animations.durations.expressiveDefaultSpatial
        onTriggered: {
            root.mapped       = false;
            root.latchedOrder = [];
        }
    }

    LazyLoader {
        id: previewLoader

        activeAsync: root.showing || root.mapped
        component: PanelWindow {
            id: panelWindow

            readonly property var shadowCutouts: {
                if (!boardHost.visible || !board.visible || board.snappedDepth <= 0)
                    return [];
                const bodyStart = boardHost.x + board.bodyInsetX;
                const bodyEnd   = bodyStart + board.snappedLength;
                return [
                    {
                        edge: Qt.TopEdge,
                        start: Math.floor(bodyStart - board.activeAttachedFillet),
                        end: Math.ceil(bodyEnd + board.activeAttachedFillet)
                    }
                ];
            }

            BackgroundEffect.blurRegion: Configs.generals.transparent ? regionBlur : null
            HyprlandWindow.visibleMask: regionVisible
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: LayerNamespaces.drawers
            aboveWindows: false
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            implicitHeight: root.maxBoardHeight + root.shadowPadding
            margins.top: root.barBottom // qmllint disable
            mask: regionContent
            screen: root.monitor
            Component.onCompleted: {
                boardHost.armAnimations();
                root.screenBorder.setExternalShadowCutouts("workspacePreview", shadowCutouts);
            }
            Component.onDestruction: root.screenBorder.setExternalShadowCutouts("workspacePreview", [])
            onShadowCutoutsChanged: root.screenBorder.setExternalShadowCutouts("workspacePreview", shadowCutouts)
            onWidthChanged: boardHost.armAnimations()

            Region {
                id: regionBlur

                item: board.visible ? board.bodyItem : null
            }

            Region {
                id: regionContent

                item: board.visible ? boardHost : null
            }

            Region {
                id: regionVisible

                item: board.visible ? board.shadowItem : null
            }

            anchors {
                left: true
                right: true
                top: true
            }

            Item {
                id: boardHost

                readonly property real screenWidth: root.monitor ? root.monitor.width : panelWindow.width

                property real          animatedX: Math.round(Math.max(0, Math.min(root.dotX - board.bodyInsetX, Math.max(0, screenWidth - board.width))))
                property bool          animateX: false
                property bool          openReady: false

                // Defer arming until after initial layout/configure so Drawer starts at
                // depth 0 and animates down on open without sliding x from 0.
                function               armAnimations(): void {
                    if (openReady || board.width <= 0 || panelWindow.width < screenWidth - 1)
                        return;
                    Qt.callLater(() => {
                        if (panelWindow.width >= boardHost.screenWidth - 1 && root.mapped) {
                            boardHost.openReady = true;
                            boardHost.animateX  = true;
                        }
                    });
                }

                height: board.height
                visible: panelWindow.width >= screenWidth - 1 && panelWindow.height > 0
                width: board.width

                // The bar window is anchored to the screen's top-left, so scene
                // coordinates on the dot are screen coordinates here.
                x: Math.round(animatedX)
                y: 0
                Behavior on animatedX {
                    enabled: boardHost.animateX && root.mapped

                    NAnim {
                        duration: Appearance.animations.durations.expressiveDefaultSpatial
                        easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    }
                }

                Drawer {
                    id: board

                    // Flush to neither side: both top corners flare into the bar, both bottom
                    // corners stay rounded, so the board never ends in a square corner
                    alignment: Qt.AlignHCenter
                    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
                    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
                    attachedToShadowedBorder: root.screenBorder.topThickness > 0
                    color: GlobalStates.drawerColors
                    cornerRadius: Appearance.rounding.normal
                    depth: root.boardHeight
                    edge: Qt.TopEdge
                    filletRadius: 40
                    length: root.boardWidth
                    // Armed after initial creation so the drawer unrolls from depth 0 on
                    // open, and latched to `showing` so it animates closed while `mapped`
                    // keeps the surface alive until `hideTimer` finishes.
                    open: boardHost.openReady && root.showing
                    onWidthChanged: boardHost.armAnimations()

                    Loader {
                        active: root.showing || root.mapped || board.visible
                        anchors.fill: parent
                        sourceComponent: Item {
                            anchors.fill: parent

                            GridLayout {
                                columnSpacing: root.cellGap
                                columns: root.columns
                                rowSpacing: root.cellGap

                                anchors {
                                    left: parent.left
                                    margins: root.cardPadding
                                    right: parent.right
                                    top: parent.top
                                }

                                Repeater {
                                    model: root.shownCount
                                    delegate: PreviewCell {
                                        toplevel: root?.orderedToplevels[index]
                                    }
                                }
                            }

                            // Above every cell, so the hover grab can never be taken away.

                            MouseArea {
                                acceptedButtons: Qt.LeftButton
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                onClicked: mouse => root.activateCell(root.cellAt(mouse.x, mouse.y))
                                onContainsMouseChanged: {
                                    if (containsMouse) {
                                        root.pointerInside = true;
                                        root.grace         = false;
                                        closeTimer.stop();
                                    } else {
                                        root.hoveredIndex = -1;
                                        root.grace        = true;
                                        closeTimer.restart();
                                    }
                                }
                                onPositionChanged: mouse => root.hoveredIndex = root.cellAt(mouse.x, mouse.y)
                            }
                        }
                    }
                }
            }
        }
    }

    component PreviewCell: StyledRect {
        id: cell

        required property int index
        required property var toplevel

        property var          toplevelData: toplevel?.lastIpcObject
        property Toplevel     waylandHandle: toplevel?.wayland ?? null // qmllint disable

        border.color: Colours.m3Colors.m3OutlineVariant
        border.width: 1
        clip: true
        color: Colours.m3Colors.m3SurfaceContainerHigh
        implicitHeight: root.cellSize
        implicitWidth: root.cellSize
        radius: Appearance.rounding.small

        ScreencopyView {
            anchors.centerIn: parent
            captureSource: root.mapped ? cell.waylandHandle : null
            constraintSize: Qt.size(cell.width - Appearance.margin.small * 2, cell.height - Appearance.margin.small * 2)
            height: implicitHeight
            live: false
            opacity: 0.5
            width: implicitWidth
        }

        StyledRect {
            anchors.fill: parent
            color: Colours.m3Colors.m3Primary
            opacity: root.hoveredIndex === cell.index ? 0.16 : 0.0
            radius: parent.radius
            visible: opacity > 0
            Behavior on opacity {
                NAnim {
                    duration: Appearance.animations.durations.small
                }
            }

            Elevation {
                anchors.fill: parent
                level: 2
                radius: parent.radius
            }
        }

        ColumnLayout {

            function iconForToplevel(toplevel: var): string {
                const windowClass = toplevel?.lastIpcObject?.class;
                if (!windowClass)
                    return "";

                const entry = DesktopEntries.heuristicLookup(windowClass);
                if (!entry?.icon)
                    return "";

                return Quickshell.iconPath(entry.icon, true);
            }

            anchors {
                left: parent.left
                leftMargin: Appearance.margin.small
                right: parent.right
                rightMargin: Appearance.margin.small
                verticalCenter: parent.verticalCenter
            }

            spacing: 2

            IconImage {
                Layout.alignment: Qt.AlignCenter
                asynchronous: false
                backer.cache: true
                implicitSize: Math.round(Appearance.fonts.size.large * 1.5)
                source: parent.iconForToplevel(cell?.toplevelData)
                visible: source !== ""
            }

            StyledText {
                Layout.alignment: Qt.AlignCenter
                Layout.fillWidth: true
                color: Colours.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2
                text: cell?.toplevelData?.title ?? ""
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
            }
        }
    }
}
