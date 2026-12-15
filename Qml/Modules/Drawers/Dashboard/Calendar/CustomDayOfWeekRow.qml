pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    readonly property int cellWidth: Math.floor(width / 7)
    readonly property int gridOffsetX: Math.floor((width - cellWidth * 7) / 2)

    property Component    delegate: null
    property int          firstDayOfWeek: Qt.locale().firstDayOfWeek

    function              dayOfWeekAt(columnIndex: int): int {
        return (firstDayOfWeek + columnIndex) % 7;
    }

    implicitHeight: 28

    Row {
        id: rowLayout

        height: parent.height
        x: root.gridOffsetX
        y: 0

        Repeater {
            delegate: root.delegate
            model: 7
        }
    }
}
