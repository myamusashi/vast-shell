pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Base
import qs.Components.Base.DrawerComponents
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Bar

Scope {
    id: root

    required property ShellScreen  monitor
    required property ScreenBorder screenBorder
    required property real         targetX
    required property bool         triggerHovered

    readonly property real         barBottom: Math.round(root.screenBorder.topThickness)
    readonly property real         boardHeight: BarPanelSizing.mprisPreviewHeight(root.maxBoardHeight - root.shadowPadding)
    readonly property real         boardWidth: BarPanelSizing.mprisPreviewWidth((root.monitor ? root.monitor.width : 1280) - 96)
    readonly property real         maxBoardHeight: {
        const screenHeight = root.monitor ? root.monitor.height : 720;
        const maxAvailable = Math.max(180 + root.shadowPadding, Math.floor(screenHeight - root.barBottom - GlobalStates.reservedBottomSpace - 24));
        return Math.min(268 + root.shadowPadding, maxAvailable);
    }
    readonly property real         shadowPadding: root.screenBorder.shadowPadding
    readonly property bool         showing: Players.active !== null && (root.triggerHovered || root.pointerInside || root.grace)

    property bool                  grace: false
    property bool                  mapped: false
    property bool                  pointerInside: false

    onShowingChanged: {
        if (root.showing) {
            hideTimer.stop();
            root.mapped = true;
            Lyrics.syncPlayback();
        } else {
            hideTimer.restart();
        }
    }
    onTriggerHoveredChanged: {
        if (root.triggerHovered) {
            closeTimer.stop();
            root.grace = false;
        } else {
            closeTimer.restart();
            root.grace = true;
        }
    }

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
        onTriggered: root.mapped = false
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
            implicitHeight: root.maxBoardHeight
            margins.top: root.barBottom // qmllint disable
            mask: regionContent
            screen: root.monitor
            Component.onCompleted: {
                boardHost.armAnimations();
                root.screenBorder.setExternalShadowCutouts("mprisPreview", shadowCutouts);
            }
            Component.onDestruction: root.screenBorder.setExternalShadowCutouts("mprisPreview", [])
            onShadowCutoutsChanged: root.screenBorder.setExternalShadowCutouts("mprisPreview", shadowCutouts)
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

                property real          animatedX: Math.round(Math.max(0, Math.min(root.targetX - board.width / 2, Math.max(0, screenWidth - board.width))))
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
                    open: boardHost.openReady && root.showing
                    onWidthChanged: boardHost.armAnimations()

                    HoverHandler {
                        onHoveredChanged: {
                            root.pointerInside = hovered;
                            if (hovered) {
                                closeTimer.stop();
                                root.grace = false;
                            } else {
                                closeTimer.restart();
                                root.grace = true;
                            }
                        }
                    }

                    Loader {
                        active: root.showing || root.mapped || board.visible
                        anchors.fill: parent
                        sourceComponent: MprisPreviewContent {
                            active: root.showing
                            bottomCornerRadius: board.cornerRadius
                            height: root.boardHeight
                            width: root.boardWidth
                        }
                    }
                }
            }
        }
    }
}
