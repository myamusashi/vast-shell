pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Services.Capture

Scope {
    id: root

    readonly property var hoveredEntry: hoveredIndex >= 0 && hoveredIndex < ColorPickerService.history.length ? ColorPickerService.history[hoveredIndex] : null

    property int          expandedIndex: -1
    property int          hoveredIndex: -1

    function              copyConversion(index: int, formatKey: string): void {
        ColorPickerService.copyHistoryColorAsFormat(index, formatKey);
        expandedIndex = 0;
    }

    function              reset(): void {
        hoveredIndex  = -1;
        expandedIndex = -1;
    }

    function              setHovered(index: int, hovered: bool): void {
        if (hovered)
            hoveredIndex = index;
        else if (hoveredIndex === index)
            hoveredIndex = -1;
    }

    function              toggleExpanded(index: int): void {
        expandedIndex = expandedIndex === index ? -1 : index;
    }
}
