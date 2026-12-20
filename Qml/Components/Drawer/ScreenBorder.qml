pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    required property color      color
    required property bool       isFocusedMonitor

    readonly property list<Item> borderBlurItems: [topBorderArea, bottomBorderArea, leftBorderArea, rightBorderArea]
    readonly property list<Item> borderMaskItems: [topBorderArea, bottomBorderArea, leftBorderArea, rightBorderArea, topLeftCornerArea, topRightCornerArea, bottomLeftCornerArea, bottomRightCornerArea]
    readonly property real       cornerAreaSize: Math.floor(frame.effectiveInnerRadius)
    readonly property var        edgeShadowCutouts: {
        const edges        = {
            top: [],
            bottom: [],
            left: [],
            right: []
        };
        const pushCutouts  = cutouts => {
            if (!cutouts)
                return;
            for (let cutoutIndex = 0; cutoutIndex < cutouts.length; cutoutIndex++) {
                const entry = cutouts[cutoutIndex];
                if (entry.edge === Qt.TopEdge)
                    edges.top.push(entry);
                else if (entry.edge === Qt.BottomEdge)
                    edges.bottom.push(entry);
                else if (entry.edge === Qt.LeftEdge)
                    edges.left.push(entry);
                else if (entry.edge === Qt.RightEdge)
                    edges.right.push(entry);
            }
        };
        const holeChildren = holeItem.children;
        for (let index = 0; index < holeChildren.length; index++) {
            const child = holeChildren[index];
            pushCutouts(child.borderShadowCutouts); // qmllint disable missing-property
        }
        const externalKeys = Object.keys(externalShadowCutouts);
        for (let keyIndex = 0; keyIndex < externalKeys.length; keyIndex++)
            pushCutouts(externalShadowCutouts[externalKeys[keyIndex]]);
        return edges;
    }
    readonly property rect       holeBounds: Qt.rect(frame.holeLeft, frame.holeTop, frame.holeWidth, frame.holeHeight)
    readonly property real       shadowPadding: frame.shadowQuadExtent

    property real                barHeight: 30
    property alias               bottomThickness: frame.bottomThickness
    default property alias       content: holeItem.data
    property real                dockHeight: 0
    property bool                enableOuterBorder: false
    property var                 externalShadowCutouts: ({})
    property alias               innerRadius: frame.innerRadius
    property alias               isAutoHideBar: frame.isAutoHideBar
    property bool                isBarOpen: false
    property alias               isCompactNotch: frame.isCompactNotch
    property bool                isDockVisible: false
    property alias               leftThickness: frame.leftThickness
    property real                outerBorderSize: 0
    property alias               rightThickness: frame.rightThickness
    property alias               shadowBlur: frame.shadowBlur
    property alias               shadowColor: frame.shadowColor
    property alias               shadowSolidity: frame.shadowSolidity
    property alias               topThickness: frame.topThickness
    property alias               window: frame.window

    function                     collectBlurMaskItems() {
        const items        = borderBlurItems.slice();
        const holeChildren = holeItem.children;
        for (let index = 0; index < holeChildren.length; index++) {
            const child = holeChildren[index];
            if (child.blurMaskItems !== undefined) {
                for (let maskIndex = 0; maskIndex < child.blurMaskItems.length; maskIndex++)
                    items.push(child.blurMaskItems[maskIndex]);
            } else if (child.maskItems !== undefined) {
                for (let maskIndex = 0; maskIndex < child.maskItems.length; maskIndex++)
                    items.push(child.maskItems[maskIndex]);
            } else {
                items.push(child);
            }
        }
        return items;
    }

    function                     collectMaskItems() {
        const items        = borderMaskItems.slice();
        const holeChildren = holeItem.children;
        for (let index = 0; index < holeChildren.length; index++) {
            const child = holeChildren[index];
            if (child.maskItems !== undefined) {
                for (let maskIndex = 0; maskIndex < child.maskItems.length; maskIndex++)
                    items.push(child.maskItems[maskIndex]);
            } else {
                items.push(child);
            }
        }
        return items;
    }

    function                     collectVisibleMaskItems() {
        const items        = borderMaskItems.concat(frame.shadowMaskItems);
        const holeChildren = holeItem.children;
        for (let index = 0; index < holeChildren.length; index++) {
            const child = holeChildren[index];
            if (child.visibleMaskItems !== undefined) {
                for (let maskIndex = 0; maskIndex < child.visibleMaskItems.length; maskIndex++)
                    items.push(child.visibleMaskItems[maskIndex]);
            } else if (child.maskItems !== undefined) {
                for (let maskIndex = 0; maskIndex < child.maskItems.length; maskIndex++)
                    items.push(child.maskItems[maskIndex]);
            } else {
                items.push(child);
            }
        }
        return items;
    }

    function                     setExternalShadowCutouts(key: string, cutouts: var): void {
        const next = Object.assign({}, externalShadowCutouts);
        if (!cutouts || cutouts.length === 0) {
            if (next[key] === undefined)
                return;
            delete next[key];
        } else {
            next[key] = cutouts;
        }
        externalShadowCutouts = next;
    }

    anchors.fill: parent

    BorderFrame {
        id: frame

        anchors.fill: parent
        barHeight: root.barHeight
        bottomCutouts: root.edgeShadowCutouts.bottom
        color: root.color
        dockHeight: root.dockHeight
        enableOuterBorder: root.enableOuterBorder
        isBarOpen: root.isBarOpen
        isDockVisible: root.isDockVisible
        isFocusedMonitor: root.isFocusedMonitor
        leftCutouts: root.edgeShadowCutouts.left
        outerBorderSize: root.outerBorderSize
        rightCutouts: root.edgeShadowCutouts.right
        topCutouts: root.edgeShadowCutouts.top
        window: root.window
    }

    Item {
        id: topBorderArea

        height: frame.snappedTopThickness
        visible: height > 0 && width > 0
        width: frame.holeWidth
        x: frame.snappedLeftThickness
    }

    Item {
        id: bottomBorderArea

        height: frame.snappedBottomThickness
        visible: height > 0 && width > 0
        width: frame.holeWidth
        x: frame.snappedLeftThickness
        y: root.height - height
    }

    Item {
        id: leftBorderArea

        height: root.height
        visible: height > 0 && width > 0
        width: frame.snappedLeftThickness
    }

    Item {
        id: rightBorderArea

        height: root.height
        visible: height > 0 && width > 0
        width: frame.snappedRightThickness
        x: root.width - width
    }

    Item {
        id: topLeftCornerArea

        height: root.cornerAreaSize
        visible: root.cornerAreaSize > 0
        width: root.cornerAreaSize
        x: frame.snappedLeftThickness
        y: frame.snappedTopThickness
    }

    Item {
        id: topRightCornerArea

        height: root.cornerAreaSize
        visible: root.cornerAreaSize > 0
        width: root.cornerAreaSize
        x: Math.round(root.width - frame.snappedRightThickness - root.cornerAreaSize)
        y: frame.snappedTopThickness
    }

    Item {
        id: bottomLeftCornerArea

        height: root.cornerAreaSize
        visible: root.cornerAreaSize > 0
        width: root.cornerAreaSize
        x: frame.snappedLeftThickness
        y: Math.round(root.height - frame.snappedBottomThickness - root.cornerAreaSize)
    }

    Item {
        id: bottomRightCornerArea

        height: root.cornerAreaSize
        visible: root.cornerAreaSize > 0
        width: root.cornerAreaSize
        x: Math.round(root.width - frame.snappedRightThickness - root.cornerAreaSize)
        y: Math.round(root.height - frame.snappedBottomThickness - root.cornerAreaSize)
    }

    // Declared last so drawers draw above the frame

    Item {
        id: holeItem

        readonly property real bottomInset: frame.snappedBottomThickness
        readonly property real holeHeight: frame.holeHeight
        readonly property real holeWidth: frame.holeWidth
        readonly property real leftInset: frame.snappedLeftThickness
        readonly property real rightInset: frame.snappedRightThickness
        readonly property real topInset: frame.snappedTopThickness

        anchors.fill: parent
    }
}
