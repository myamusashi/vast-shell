import QtQuick
import Quickshell

import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    required property color      color
    required property int        edge

    readonly property real       activeAttachedFillet: metrics.activeAttachedFilletRadius
    readonly property real       activeFillet: metrics.activeFilletRadius
    readonly property list<Item> blurMaskItems: [contentItem]
    readonly property real       bodyInsetX: contentItem.x
    readonly property alias      bodyItem: contentItem
    readonly property var        borderShadowCutouts: {
        if (!inScreenBorder || !visible || metrics.snappedDepth <= 0 || edgeOffset > 0 || !parent)
            return [];

        const cutouts   = [];
        const bodyStart = isHorizontalEdge ? (x + metrics.startPadding) : (y + metrics.startPadding);
        const bodyEnd   = bodyStart + metrics.snappedLength;

        cutouts.push({
            edge: edge,
            start: Math.floor(touchesStartBorder ? (bodyStart - 1) : (bodyStart - metrics.activeAttachedFilletRadius)),
            end: Math.ceil(touchesEndBorder ? (bodyEnd + 1) : (bodyEnd + metrics.activeAttachedFilletRadius))
        });

        if (touchesStartBorder) {
            const startSpan = Math.ceil(metrics.snappedDepth + (isFlushToStart ? metrics.activeFilletRadius : 0));
            if (edge === Qt.TopEdge) {
                cutouts.push({
                    edge: Qt.LeftEdge,
                    start: Math.floor(y - 1),
                    end: Math.ceil(y + startSpan)
                });
            } else if (edge === Qt.BottomEdge) {
                cutouts.push({
                    edge: Qt.LeftEdge,
                    start: Math.floor(y + height - startSpan),
                    end: Math.ceil(y + height + 1)
                });
            } else if (edge === Qt.LeftEdge) {
                cutouts.push({
                    edge: Qt.TopEdge,
                    start: Math.floor(x - 1),
                    end: Math.ceil(x + startSpan)
                });
            } else {
                cutouts.push({
                    edge: Qt.TopEdge,
                    start: Math.floor(x + width - startSpan),
                    end: Math.ceil(x + width + 1)
                });
            }
        }

        if (touchesEndBorder) {
            const endSpan = Math.ceil(metrics.snappedDepth + (isFlushToEnd ? metrics.activeFilletRadius : 0));
            if (edge === Qt.TopEdge) {
                cutouts.push({
                    edge: Qt.RightEdge,
                    start: Math.floor(y - 1),
                    end: Math.ceil(y + endSpan)
                });
            } else if (edge === Qt.BottomEdge) {
                cutouts.push({
                    edge: Qt.RightEdge,
                    start: Math.floor(y + height - endSpan),
                    end: Math.ceil(y + height + 1)
                });
            } else if (edge === Qt.LeftEdge) {
                cutouts.push({
                    edge: Qt.BottomEdge,
                    start: Math.floor(x - 1),
                    end: Math.ceil(x + endSpan)
                });
            } else {
                cutouts.push({
                    edge: Qt.BottomEdge,
                    start: Math.floor(x + width - endSpan),
                    end: Math.ceil(x + width + 1)
                });
            }
        }

        return cutouts;
    }
    readonly property real       edgeMode: edge === Qt.BottomEdge ? 0 : edge === Qt.TopEdge ? 1 : edge === Qt.RightEdge ? 2 : 3
    readonly property string     edgeName: edge === Qt.TopEdge ? "top" : edge === Qt.BottomEdge ? "bottom" : edge === Qt.LeftEdge ? "left" : "right"
    readonly property bool       inScreenBorder: parent?.holeWidth !== undefined // qmllint disable missing-property
    readonly property bool       isFlushToEnd: isHorizontalEdge ? !!(alignment & Qt.AlignRight) : !!(alignment & Qt.AlignBottom)
    readonly property bool       isFlushToStart: isHorizontalEdge ? !!(alignment & Qt.AlignLeft) : !!(alignment & Qt.AlignTop)
    readonly property bool       isHorizontalEdge: edge === Qt.TopEdge || edge === Qt.BottomEdge
    readonly property bool       isReflectedEdge: edge === Qt.TopEdge || edge === Qt.RightEdge
    readonly property real       parentBottomInset: parent?.bottomInset ?? 0 // qmllint disable missing-property
    readonly property real       parentHoleHeight: parent?.holeHeight ?? (parent ? parent.height : 0) // qmllint disable missing-property
    readonly property real       parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real       parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property real       parentRightInset: parent?.rightInset ?? 0 // qmllint disable missing-property
    readonly property real       parentTopInset: parent?.topInset ?? 0 // qmllint disable missing-property
    readonly property alias      shadowItem: shape
    readonly property real       snappedDepth: metrics.snappedDepth
    readonly property real       snappedLength: metrics.snappedLength
    readonly property bool       touchesEndBorder: isFlushToEnd || (inScreenBorder && parent !== null && (isHorizontalEdge ? (x + width) >= (parent.width - parentRightInset - 1) : (y + height) >= (parent.height - parentBottomInset - 1)))
    readonly property bool       touchesStartBorder: isFlushToStart || (inScreenBorder && parent !== null && (isHorizontalEdge ? x <= parentLeftInset + 1 : y <= parentTopInset + 1))
    readonly property list<Item> visibleMaskItems: [shape]

    property int                 alignment: 0  // 0 = centered; Qt.AlignLeft/Right (top/bottom edges), Qt.AlignTop/Bottom (left/right edges)
    property real                animatedDepth: open ? depth : 0
    property bool                animateDepth: true
    property int                 animationDuration: 300
    property list<real>          animationEasingCurve: []
    property int                 animationEasingType: Easing.OutCubic
    property real                attachedFilletRadius: filletRadius
    property bool                attachedToShadowedBorder: false
    property real                borderOverlap: 1
    property real                bottomMargin: 0
    property bool                clampToHole: true
    property bool                clipContent: true
    default property alias       content: contentItem.data
    property real                cornerRadius: 30
    property real                depth: 300
    property real                edgeOffset: 0
    property bool                endAttachedToShadowedBorder: false
    property real                filletRadius: 40
    property real                length: 400
    property bool                open: false
    property real                shadowBlur: Configs.generals.screenBorderShadow.enabled ? Math.max(0, Configs.generals.screenBorderShadow.blur) : 0
    property color               shadowColor: Qt.alpha(ColorsService.m3Colors.m3Shadow, Configs.generals.screenBorderShadow.enabled ? Math.max(0, Math.min(1, Configs.generals.screenBorderShadow.opacity)) : 0)
    property real                shadowSolidity: Math.max(0, Math.min(1, Configs.generals.screenBorderShadow.solidity))
    property real                xOffset: 0
    property real                yOffset: 0

    height: isHorizontalEdge ? metrics.acrossEdgeExtent : metrics.alongEdgeExtent
    visible: metrics.snappedDepth > 0
    width: isHorizontalEdge ? metrics.alongEdgeExtent : metrics.acrossEdgeExtent
    x: Math.round((isHorizontalEdge ? parentLeftInset + (isFlushToStart ? 0 : isFlushToEnd ? parentHoleWidth - width : (parentHoleWidth - width) / 2) : (edge === Qt.LeftEdge ? parentLeftInset + edgeOffset : parent.width - parentRightInset - width - edgeOffset)) + xOffset)
    y: Math.round((isHorizontalEdge ? (edge === Qt.TopEdge ? parentTopInset + edgeOffset : parent.height - parentBottomInset - height - edgeOffset) : parentTopInset + (isFlushToStart ? 0 : isFlushToEnd ? parentHoleHeight - height - bottomMargin : (parentHoleHeight - height) / 2)) + yOffset)
    Behavior on animatedDepth {
        enabled: root.animateDepth

        NumberAnimation {
            duration: root.animationDuration
            easing.bezierCurve: root.animationEasingCurve
            easing.type: root.animationEasingCurve.length > 0 ? Easing.BezierSpline : root.animationEasingType
        }
    }

    Scope {
        id: metrics

        readonly property real acrossEdgeExtent: snappedDepth + freeSidePadding
        readonly property real activeAttachedFilletRadius: Math.min(snappedAttachedFilletRadius, snappedDepth / 2)
        readonly property real activeCornerRadius: Math.min(root.cornerRadius, snappedLength / 2, snappedDepth / 2)
        readonly property real activeFilletRadius: Math.min(snappedFilletRadius, snappedDepth / 2)
        readonly property real alongEdgeExtent: snappedLength + startPadding + endPadding
        readonly property real endPadding: root.isFlushToEnd ? 0 : snappedFilletRadius
        readonly property real freeSidePadding: (root.isFlushToStart || root.isFlushToEnd) ? snappedFilletRadius : 0
        readonly property real maxHoleDepth: Math.max(0, Math.floor((root.isHorizontalEdge ? root.parentHoleHeight : root.parentHoleWidth) - freeSidePadding - Math.max(0, root.edgeOffset)))
        readonly property real maxHoleLength: Math.max(0, Math.floor((root.isHorizontalEdge ? root.parentHoleWidth : root.parentHoleHeight) - startPadding - endPadding - (root.isHorizontalEdge ? 0 : Math.max(0, root.bottomMargin))))
        readonly property real rawDepth: Math.max(0, Math.round(root.animatedDepth))
        readonly property real rawLength: Math.max(0, Math.round(root.length))
        readonly property real shadowEndPadding: root.touchesEndBorder ? 0 : shadowQuadExtent
        readonly property real shadowExtent: (root.shadowBlur > 0 && root.shadowColor.a > 0) ? root.shadowBlur : 0
        readonly property real shadowFreeSidePadding: shadowQuadExtent
        readonly property real shadowGuardPadding: 2
        readonly property real shadowQuadExtent: shadowExtent > 0 ? Math.ceil(shadowExtent) + shadowGuardPadding : 0
        readonly property real shadowStartPadding: root.touchesStartBorder ? 0 : shadowQuadExtent
        readonly property real snappedAttachedFilletRadius: Math.max(0, Math.round(root.attachedFilletRadius))
        readonly property real snappedDepth: (root.inScreenBorder && root.clampToHole) ? Math.min(rawDepth, maxHoleDepth) : rawDepth
        readonly property real snappedFilletRadius: Math.max(0, Math.round(root.filletRadius))
        readonly property real snappedLength: (root.inScreenBorder && root.clampToHole) ? Math.min(rawLength, maxHoleLength) : rawLength

        // bounds include the fillet tips so Region { item: drawer } covers everything painted
        readonly property real startPadding: root.isFlushToStart ? 0 : snappedFilletRadius
    }

    DrawerShape {
        id: shape

        attachedFilletRadius: metrics.activeAttachedFilletRadius
        borderOverlap: root.borderOverlap
        color: root.color
        cornerRadius: metrics.activeCornerRadius
        drawerDepth: metrics.snappedDepth
        drawerLength: metrics.snappedLength
        edgeMode: root.edgeMode
        filletRadius: metrics.activeFilletRadius
        freeSidePadding: metrics.freeSidePadding + metrics.shadowFreeSidePadding
        hasAttachedShadow: {
            if (root.attachedToShadowedBorder)
                return 1.0;
            if (root.edge === Qt.TopEdge)
                return root.parentTopInset > 0 ? 1.0 : 0.0;
            if (root.edge === Qt.BottomEdge)
                return root.parentBottomInset > 0 ? 1.0 : 0.0;
            if (root.edge === Qt.LeftEdge)
                return root.parentLeftInset > 0 ? 1.0 : 0.0;
            return (root.parentRightInset > 0 || root.edgeOffset > 0) ? 1.0 : 0.0;
        }
        hasEndBorderShadow: (root.endAttachedToShadowedBorder || (root.touchesEndBorder && (root.isHorizontalEdge ? root.parentRightInset > 0 : root.parentBottomInset > 0))) ? 1.0 : 0.0
        hasStartBorderShadow: root.touchesStartBorder && (root.isHorizontalEdge ? root.parentLeftInset > 0 : root.parentTopInset > 0) ? 1.0 : 0.0
        height: root.isHorizontalEdge ? root.height + metrics.shadowFreeSidePadding : root.height + metrics.shadowStartPadding + metrics.shadowEndPadding
        isFlushToEnd: root.isFlushToEnd
        isFlushToStart: root.isFlushToStart
        shadowBlur: metrics.shadowExtent
        shadowColor: root.shadowColor
        shadowSolidity: root.shadowSolidity
        startPadding: metrics.startPadding + metrics.shadowStartPadding
        width: root.isHorizontalEdge ? root.width + metrics.shadowStartPadding + metrics.shadowEndPadding : root.width + metrics.shadowFreeSidePadding
        x: root.isHorizontalEdge ? -metrics.shadowStartPadding : (root.edge === Qt.LeftEdge ? 0 : -metrics.shadowFreeSidePadding)
        y: root.isHorizontalEdge ? (root.edge === Qt.TopEdge ? 0 : -metrics.shadowFreeSidePadding) : -metrics.shadowStartPadding
    }

    Item {
        id: contentItem

        clip: root.clipContent
        height: root.isHorizontalEdge ? metrics.snappedDepth : metrics.snappedLength
        width: root.isHorizontalEdge ? metrics.snappedLength : metrics.snappedDepth
        x: root.isHorizontalEdge ? metrics.startPadding : (root.edge === Qt.LeftEdge ? 0 : metrics.freeSidePadding)
        y: root.isHorizontalEdge ? (root.edge === Qt.TopEdge ? 0 : metrics.freeSidePadding) : metrics.startPadding
    }
}
