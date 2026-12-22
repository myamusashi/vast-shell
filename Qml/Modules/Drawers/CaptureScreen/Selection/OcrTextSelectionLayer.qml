pragma ComponentBehavior: Bound

import QtQuick

import qs.Services.Theme

Item {
    id: root

    required property bool dragging
    required property int  offsetX
    required property int  offsetY
    required property var  words

    property bool          hoveringWord: false

    signal                 doubleClickedPoint(real localX, real localY)
    signal                 pointerLeft
    signal                 pointerMoved(real localX, real localY)
    signal                 pointerPressed(int button, real localX, real localY)
    signal                 pointerReleased(int button, real localX, real localY)
    signal                 rightClicked

    Repeater {
        model: root.words
        delegate: Rectangle {
            required property var  modelData

            readonly property bool selected: Boolean(modelData.selected)

            border.color: selected ? ColorsService.m3Colors.m3Primary : Qt.alpha(ColorsService.m3Colors.m3Primary, 0.35)
            border.width: 1
            color: selected ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.42) : Qt.alpha(ColorsService.m3Colors.m3Primary, 0.14)
            height: Math.max(4, Number(modelData.height) + 4)
            radius: 3
            width: Math.max(4, Number(modelData.width) + 4)
            x: Number(modelData.x) - 2
            y: Number(modelData.y) - 2
        }
    }

    MouseArea {
        id: textMouse

        acceptedButtons: Qt.LeftButton | Qt.RightButton
        anchors.fill: parent
        cursorShape: (root.dragging || root.hoveringWord) ? Qt.IBeamCursor : Qt.ArrowCursor
        hoverEnabled: true
        onDoubleClicked: event => {
            if (event.button === Qt.LeftButton)
                root.doubleClickedPoint(event.x, event.y);
        }
        onExited: {
            root.hoveringWord = false;
            root.pointerLeft();
        }
        onPositionChanged: event => root.pointerMoved(event.x, event.y)
        onPressed: event => {
            if (event.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            root.pointerPressed(event.button, event.x, event.y);
        }
        onReleased: event => root.pointerReleased(event.button, event.x, event.y)
    }
}
