pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Scope {
    id: root

    required property RightDrawerLayout layout
    required property RightDrawerRegion mainRegion
    required property RightDrawerRegion sessionRegion
    required property real              shadowPadding
    required property RightDrawerRegion volumeRegion

    readonly property list<Item>        blurMaskItems: [mainRegion.blurMask, sessionRegion.blurMask, volumeRegion.blurMask]
    readonly property var               borderShadowCutouts: {
        const cutouts   = [];
        const edgeSpans = [[Qt.RightEdge, rightCutout], [Qt.RightEdge, sideCutout], [Qt.TopEdge, topCutout], [Qt.BottomEdge, bottomCutout]];
        for (const [edge, span] of edgeSpans) {
            if (span.y > span.x)
                cutouts.push({
                    edge: edge,
                    start: span.x,
                    end: span.y
                });
        }
        return cutouts;
    }
    readonly property vector2d          bottomCutout: horizontalCutout(false)
    readonly property bool              hasDrawers: mainRegion.visible || sessionRegion.visible || volumeRegion.visible
    readonly property list<RightDrawerRegion> maskItems: [mainRegion, sessionRegion, volumeRegion]
    readonly property rect              paintBounds: {
        let left   = layout.holeRight;
        let top    = layout.holeBottom;
        let bottom = layout.hole.y;
        for (const region of maskItems) {
            if (!region.visible)
                continue;
            left   = Math.min(left, region.x);
            top    = Math.min(top, region.y);
            bottom = Math.max(bottom, region.y + region.height);
        }
        const paintLeft   = Math.max(layout.hole.x, left - shadowPadding);
        const paintTop    = Math.max(layout.hole.y - 1, top - shadowPadding);
        const paintBottom = Math.min(layout.holeBottom + 1, bottom + shadowPadding);
        return Qt.rect(paintLeft, paintTop, layout.holeRight + 1 - paintLeft, Math.max(0, paintBottom - paintTop));
    }
    readonly property vector2d          rightCutout: rightSpan(mainRegion)
    readonly property vector2d          sideCutout: layout.sidesAttachedToMain ? Qt.vector2d(0, 0) : rightSpan(sessionRegion.visible ? sessionRegion : volumeRegion)
    readonly property vector2d          topCutout: horizontalCutout(true)
    readonly property list<Item>        visibleMaskItems: [mainRegion.visibleMask, sessionRegion.visibleMask, volumeRegion.visibleMask]

    function                            horizontalCutout(atTop: bool): vector2d {
        let start = layout.holeRight;
        let end   = layout.hole.x;
        for (const region of maskItems) {
            if (region.visible && (atTop ? region.body.y === layout.hole.y : region.bodyBottom === layout.holeBottom)) {
                start = Math.min(start, region.x - 1);
                end   = Math.max(end, region.x + region.width + 1);
            }
        }
        return Qt.vector2d(start, end);
    }

    function                            rightSpan(region: RightDrawerRegion): vector2d {
        return region.visible ? Qt.vector2d(Math.floor(region.y - 1), Math.ceil(region.y + region.height + 1)) : Qt.vector2d(0, 0);
    }
}
