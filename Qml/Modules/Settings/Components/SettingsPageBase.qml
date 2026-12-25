pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import qs.Core.Configs
import qs.Components.Base
import qs.Services.Theme

import "../Components"

Item {
    id: root

    readonly property bool atBottom: pageFlickable.contentY >= Math.max(0, pageFlickable.contentHeight - pageFlickable.height) - 1
    readonly property bool atTop: pageFlickable.contentY <= 1
    readonly property bool canScroll: pageFlickable.contentHeight > pageFlickable.height + 1
    readonly property real viewportHeight: pageFlickable.height

    default property alias content: contentLayout.data
    property bool          fillViewport: false
    property alias         footer: footerLayout.data
    property string        pageTitle
    property alias         revealer: cardRevealer
    property alias         toolbar: toolbarLayout.data

    function               revealCard(cardTitle: string): bool {
        return cardRevealer.reveal(cardTitle);
    }

    function               revealItem(view, index): void {
        cardRevealer.revealItem(view, index);
    }

    function               revealTarget(cardTitle: string, optionLabel: string, cardKey: string, optionKey: string): bool {
        return cardRevealer.revealTarget(cardTitle, optionLabel, cardKey, optionKey);
    }

    function               scrollToBottom(): void {
        cardRevealer.scrollToBottom();
    }

    function               scrollToTop(): void {
        cardRevealer.scrollToTop();
    }

    Layout.fillHeight: true
    Layout.fillWidth: true

    CardRevealer {
        id: cardRevealer

        container: contentLayout
        target: pageFlickable
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.normal

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            font.bold: true
            font.pixelSize: Math.round(22 * Appearance.fonts.size.scale)
            text: root.pageTitle
            visible: text !== ""
            wrapMode: Text.Wrap
        }

        RowLayout {
            id: toolbarLayout

            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: children.length > 0
        }

        Flickable {
            id: pageFlickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: root.fillViewport ? Math.max(height, contentLayout.implicitHeight) : contentLayout.implicitHeight
            contentWidth: width
            interactive: contentHeight > height
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: contentLayout

                height: pageFlickable.contentHeight
                spacing: Appearance.spacing.normal
                width: pageFlickable.width
            }
        }

        RowLayout {
            id: footerLayout

            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: children.length > 0
        }
    }
}
