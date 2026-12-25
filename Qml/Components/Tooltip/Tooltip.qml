pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Scope {
    id: root

    required property Item anchorItem

    readonly property bool active: root.alive && root.enabled && root.anchorItem !== null && root.anchorItem.visible && (root.text.length > 0 || (root.rich && root.title.length > 0))
    readonly property int  gap: 4
    readonly property bool isHorizontal: root.position === Edges.Left || root.position === Edges.Right

    property string        actionText: ""
    property bool          alive: true
    property bool          enabled: true
    property Item          latchedAnchor: null
    property string        latchedText: ""
    property string        latchedTitle: ""
    property bool          mapped: false
    property real          maxWidth: 320
    property int           position: Edges.Bottom
    property bool          rich: false
    property bool          richHovered: false
    property Item          sensor: null
    property int           showDelay: 500
    property bool          shown: false
    property string        text: ""
    property string        title: ""

    signal                 actionClicked

    function               close(): void {
        if (!root.shown && !root.mapped)
            return;
        if (root.rich && root.richHovered)
            return;

        root.shown = false;
        if (root.mapped)
            hideTimer.restart();
    }

    function               destroySensors(): void {
        if (root.sensor) {
            root.sensor.visible = false;
            root.sensor.parent  = null;
            root.sensor.destroy();
            root.sensor = null;
        }
    }

    function               open(): void {
        if (!root.active || root.shown)
            return;

        root.latchedAnchor = root.anchorItem;
        root.latchedText   = root.text;
        root.latchedTitle  = root.title;
        root.shown         = true;
    }

    function               syncSensors(): void {
        root.destroySensors();
        if (!root.alive || !root.anchorItem)
            return;

        root.sensor = sensorComponent.createObject(root.anchorItem, {
            parent: root.anchorItem
        });
    }

    Component.onCompleted: {
        if (root.alive)
            syncTimer.restart();
    }
    Component.onDestruction: {
        syncTimer.stop();
        showTimer.stop();
        hideTimer.stop();
        unmapTimer.stop();
        root.mapped = false;
        root.shown  = false;
        root.alive  = false;
        root.destroySensors();
    }
    onActiveChanged: {
        if (!root.active) {
            showTimer.stop();
            root.close();
        }
    }
    onAnchorItemChanged: {
        showTimer.stop();
        root.close();
        if (root.alive)
            syncTimer.restart();
    }
    onMappedChanged: {
        if (!root.mapped) {
            unmapTimer.stop();
            hideTimer.stop();
            root.latchedAnchor = null;
            root.latchedText   = "";
            root.latchedTitle  = "";
            root.richHovered   = false;
        }
    }
    onShownChanged: {
        if (root.shown && root.active) {
            unmapTimer.stop();
            hideTimer.stop();
            root.mapped = true;
        } else if (root.mapped) {
            hideTimer.restart();
        }
    }
    onTextChanged: {
        if (root.shown && root.text.length > 0)
            root.latchedText = root.text;
    }
    onTitleChanged: {
        if (root.shown && root.title.length > 0)
            root.latchedTitle = root.title;
    }

    Timer {
        id: hideTimer

        interval: Appearance.animations.durations.expressiveFastEffects + 60
        onTriggered: root.mapped = false
    }

    Timer {
        id: unmapTimer

        interval: 16
        onTriggered: {
            if (!root.shown)
                root.mapped = false;
        }
    }

    Timer {
        id: showTimer

        interval: root.showDelay
        onTriggered: root.open()
    }

    // Coalesce initial anchorItemChanged + Component.onCompleted and cancel
    // automatically when root is destroyed (unlike Qt.callLater).
    Timer {
        id: syncTimer

        interval: 0
        onTriggered: root.syncSensors()
    }

    Component {
        id: sensorComponent

        Item {
            anchors.fill: parent

            HoverHandler {
                enabled: root.active
                onHoveredChanged: {
                    if (hovered) {
                        showTimer.restart();
                    } else {
                        showTimer.stop();
                        root.close();
                    }
                }
            }

            PointHandler {
                acceptedButtons: Qt.AllButtons
                enabled: root.active
                onActiveChanged: {
                    if (active) {
                        showTimer.stop();
                        root.close();
                    }
                }
            }
        }
    }

    LazyLoader {
        active: root.mapped
        component: PopupWindow {
            id: tooltipWindow

            readonly property int surfacePad: root.rich ? 12 : 6

            property bool         appeared: false

            anchor {
                // qmllint disable incompatible-type
                adjustment: root.isHorizontal ? (PopupAdjustment.Flip | PopupAdjustment.SlideY) : (PopupAdjustment.Flip | PopupAdjustment.SlideX)
                edges: root.position
                gravity: root.position
                // qmllint enable incompatible-type
                item: root.latchedAnchor ?? root.anchorItem

                margins {
                    bottom: Math.max(0, root.gap - surfacePad)
                    left: Math.max(0, root.gap - surfacePad)
                    right: Math.max(0, root.gap - surfacePad)
                    top: Math.max(0, root.gap - surfacePad)
                }
            }

            BackgroundEffect.blurRegion: Region {
                item: container
                radius: container.radius
            }
            HyprlandWindow.visibleMask: Region {
                item: tooltipWindow.contentItem
            }
            color: "transparent"
            grabFocus: false
            implicitHeight: container.implicitHeight + surfacePad * 2
            implicitWidth: container.implicitWidth + surfacePad * 2
            mask: root.rich ? richMaskRegion : emptyMaskRegion
            visible: root.mapped
            Component.onCompleted: appeared = true

            Region {
                id: emptyMaskRegion
            }

            Region {
                id: richMaskRegion

                item: container
            }

            Item {
                id: containerHost

                readonly property bool isVisibleState: root.shown && tooltipWindow.appeared
                readonly property real slideX: root.position === Edges.Right ? -4 : (root.position === Edges.Left ? 4 : 0)
                readonly property real slideY: root.position === Edges.Bottom ? -4 : (root.position === Edges.Top ? 4 : 0)

                height: container.implicitHeight
                opacity: isVisibleState ? 1 : 0
                scale: isVisibleState ? 1 : 0.92
                visible: opacity > 0.001
                width: container.implicitWidth
                x: tooltipWindow.surfacePad + (isVisibleState ? 0 : slideX)
                y: tooltipWindow.surfacePad + (isVisibleState ? 0 : slideY)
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
                Behavior on x {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
                Behavior on y {
                    SpatialAnim {
                        speed: SpatialAnim.Fast
                    }
                }
                onOpacityChanged: {
                    if (!root.shown && opacity === 0)
                        unmapTimer.restart();
                }

                Elevation {
                    anchors.fill: container
                    level: 2
                    radius: container.radius
                    visible: root.rich
                }

                StyledRect {
                    id: container

                    readonly property real effectiveMaxWidth: root.maxWidth

                    anchors.fill: parent
                    color: root.rich ? ColorsService.m3Colors.m3SurfaceContainer : ColorsService.m3Colors.m3InverseSurface
                    implicitHeight: root.rich ? Math.ceil(richColumn.implicitHeight + 24) : Math.ceil(Math.max(24, plainLabel.implicitHeight + 8))
                    implicitWidth: root.rich ? Math.ceil(Math.min(effectiveMaxWidth, Math.max(120, richColumn.implicitWidth + 32))) : Math.ceil(Math.min(effectiveMaxWidth, Math.max(40, plainLabel.implicitWidth + 16)))
                    radius: root.rich ? Appearance.rounding.medium : Appearance.rounding.extraSmall

                    HoverHandler {
                        enabled: root.rich
                        onHoveredChanged: {
                            root.richHovered = hovered;
                            if (!hovered)
                                root.close();
                        }
                    }

                    StyledText {
                        id: plainLabel

                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3InverseOnSurface
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.small
                        maximumLineCount: 1
                        text: root.latchedText.length > 0 ? root.latchedText : root.text
                        visible: !root.rich
                        width: Math.min(Math.ceil(implicitWidth), Math.max(0, container.effectiveMaxWidth - 16))
                    }

                    ColumnLayout {
                        id: richColumn

                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        visible: root.rich

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.normal
                            font.weight: Font.DemiBold
                            text: root.latchedTitle.length > 0 ? root.latchedTitle : root.title
                            visible: text.length > 0
                            wrapMode: Text.WordWrap
                        }

                        StyledText {
                            Layout.fillWidth: true
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: root.latchedText.length > 0 ? root.latchedText : root.text
                            visible: text.length > 0
                            wrapMode: Text.WordWrap
                        }

                        Item {
                            Layout.alignment: Qt.AlignLeft
                            implicitHeight: actionTextLabel.implicitHeight + 8
                            implicitWidth: actionTextLabel.implicitWidth + 16
                            visible: root.actionText.length > 0

                            StateLayer {
                                anchors.fill: parent
                                color: ColorsService.m3Colors.m3Primary
                                layerEnabled: true
                                layerHovered: actionHover.hovered
                                layerPressed: actionTap.pressed
                                radius: Appearance.rounding.full
                            }

                            StyledText {
                                id: actionTextLabel

                                anchors.centerIn: parent
                                color: ColorsService.m3Colors.m3Primary
                                font.pixelSize: Appearance.fonts.size.small
                                font.weight: Font.DemiBold
                                text: root.actionText
                            }

                            HoverHandler {
                                id: actionHover

                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                id: actionTap

                                onTapped: {
                                    root.actionClicked();
                                    root.richHovered = false;
                                    root.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
