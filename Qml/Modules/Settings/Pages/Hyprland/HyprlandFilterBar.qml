pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Button
import qs.Components.Input
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

GridLayout {
    id: root

    required property bool expanded
    required property bool hasResults

    readonly property real buttonGroupWidth: statusFilters.segmentWidth * statusFilters.model.length + 2 * (statusFilters.model.length - 1)

    property alias         currentIndex: statusFilters.currentIndex
    property alias         expandTooltip: expandButton.tooltipText
    property alias         model: statusFilters.model
    property alias         placeholderText: searchField.placeholderText
    property alias         text: searchField.text

    signal                 expansionToggled
    signal                 statusSelected(int index)

    Layout.fillWidth: true
    columnSpacing: Appearance.spacing.small
    columns: width >= searchField.implicitWidth + buttonGroupWidth + expandButton.implicitWidth + 2 * columnSpacing ? 3 : 2
    rowSpacing: Appearance.spacing.small

    MaterialTextField {
        id: searchField

        Layout.columnSpan: root.columns === 2 ? 2 : 1
        Layout.fillWidth: true
        compact: true
        leadingIcon.size: Appearance.fonts.size.large
        leadingIcon.themedIcon: IconMap.search
        trailingIcon.themedIcon: text !== "" ? IconMap.close : null
        onTrailingIconClicked: clear()
    }

    ConnectedButtonGroup {
        id: statusFilters

        Layout.alignment: Qt.AlignVCenter
        Layout.fillWidth: root.columns === 2
        Layout.preferredWidth: root.buttonGroupWidth
        compact: true
        fillWidth: root.columns === 2
        onClicked: index => root.statusSelected(index)
    }

    FloatingButton {
        id: expandButton

        Layout.alignment: Qt.AlignVCenter
        buttonEnabled: root.hasResults
        color: ColorsService.m3Colors.m3SurfaceContainerHigh
        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
        icon.themedIcon: root.expanded ? IconMap.expandLess : IconMap.expandMore
        size: "small"
        onClicked: root.expansionToggled()
    }
}
