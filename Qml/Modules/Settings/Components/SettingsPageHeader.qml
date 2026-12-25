pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    required property var    pageDescriptors
    required property string title
    required property real   viewportHeight

    readonly property real   lineHeight: title === "" ? search.implicitHeight : Math.max(36, heading.implicitHeight, search.implicitHeight)
    readonly property bool   stacked: title !== "" && heading.implicitWidth + Appearance.spacing.normal + 240 > width

    signal                   activated(int page, string cardKey, string cardTitle, string optionKey, string optionLabel)

    function                 focusSearch(): void {
        search.focusSearch();
    }

    implicitHeight: stacked ? lineHeight + Appearance.spacing.small + search.implicitHeight : lineHeight

    StyledText {
        id: heading

        anchors.left: parent.left
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Math.round(22 * Appearance.fonts.size.scale)
        font.weight: Font.DemiBold
        height: root.lineHeight
        text: root.title
        visible: text !== ""
        width: root.stacked ? root.width : implicitWidth
        wrapMode: Text.Wrap
    }

    SettingsSearchField {
        id: search

        anchors.right: parent.right
        maxPopupHeight: root.viewportHeight - root.height - Appearance.spacing.small
        pageDescriptors: root.pageDescriptors
        popupWidth: root.width
        width: root.stacked || root.title === "" ? root.width : Math.min(320, root.width - heading.implicitWidth - Appearance.spacing.normal)
        y: root.stacked ? root.height - height : (root.height - height) / 2
        onActivated: (page, cardKey, cardTitle, optionKey, optionLabel) => root.activated(page, cardKey, cardTitle, optionKey, optionLabel)
    }
}
