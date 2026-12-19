import QtQuick

Item {
    id: root

    property real barHeight: 40
    readonly property real borderSize: enableOuterBorder ? outerBorderSize : 0
    property real bottomThickness: exclusiveBottom.zone
    required property color color
    readonly property real effectiveInnerRadius: Math.max(0, Math.min(innerRadius, holeWidth / 2, holeHeight / 2))
    property bool enableOuterBorder: false
    readonly property real holeBottom: height - bottomThickness
    readonly property real holeHeight: Math.max(0, height - topThickness - bottomThickness)
    readonly property real holeLeft: leftThickness
    readonly property real holeRight: width - rightThickness
    readonly property real holeTop: topThickness
    readonly property real holeWidth: Math.max(0, width - leftThickness - rightThickness)
    property real innerRadius: 24
    property bool isBarOpen: false
    required property bool isFocusedMonitor
    property real leftThickness: exclusiveLeft.zone
    property real outerBorderSize: 0
    property real rightThickness: exclusiveRight.zone
    property real topThickness: exclusiveTop.zone
    required property ShellScreen window
}
