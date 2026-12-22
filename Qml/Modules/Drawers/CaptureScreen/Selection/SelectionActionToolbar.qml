pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services.Theme
import qs.Core.Utils

StyledRect {
    id: root

    required property string pendingAction

    readonly property bool   hovered: toolbarHover.hovered
    readonly property string primaryLabel: {
        if (ocrScanning)
            return qsTr("Scanning…");
        if (ocrActive)
            return ocrHasSelection ? qsTr("Copy Selected") : qsTr("Copy All");
        if (pendingAction === "ocr")
            return qsTr("Select Text");
        if (pendingAction === "copy")
            return qsTr("Copy");
        if (pendingAction === "save")
            return qsTr("Save");
        return qsTr("Capture");
    }

    property bool            ocrActive: false
    property bool            ocrHasSelection: false
    property bool            ocrScanning: false

    signal                   backToRegionRequested
    signal                   cancelled
    signal                   confirmed(string action)
    signal                   copyOcrRequested
    signal                   resetRequested
    signal                   selectAllOcrRequested

    border.color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.75)
    border.width: 1
    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.96)
    implicitHeight: contentRow.implicitHeight + Appearance.padding.small * 2
    implicitWidth: contentRow.implicitWidth + Appearance.padding.normal * 2
    radius: Appearance.rounding.full

    // Swallow pointer events so clicks on the toolbar container never pass through to the canvas
    MouseArea {
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        anchors.fill: parent
    }

    HoverHandler {
        id: toolbarHover
    }

    RowLayout {
        id: contentRow

        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        StyledRect {
            id: primaryButton

            Layout.alignment: Qt.AlignVCenter
            color: primaryMouse.containsMouse ? Qt.lighter(ColorsService.m3Colors.m3Primary, 1.08) : ColorsService.m3Colors.m3Primary
            implicitHeight: 30
            implicitWidth: primaryRow.implicitWidth + Appearance.padding.normal * 2
            radius: Appearance.rounding.full

            RowLayout {
                id: primaryRow

                anchors.centerIn: parent
                spacing: Appearance.spacing.smaller

                Icon {
                    Layout.alignment: Qt.AlignVCenter
                    color: ColorsService.m3Colors.m3OnPrimary
                    font.pixelSize: Appearance.fonts.size.normal
                    themedIcon: root.ocrActive ? IconMap.contentCopy : (root.pendingAction === "ocr" ? IconMap.documentScanner : IconMap.check)
                    type: Icon.Material
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    color: ColorsService.m3Colors.m3OnPrimary
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.DemiBold
                    text: root.primaryLabel
                }
            }

            RippleMouseArea {
                id: primaryMouse

                anchors.fill: parent
                cursorShape: root.ocrScanning ? Qt.BusyCursor : Qt.PointingHandCursor
                enabled: !root.ocrScanning
                hoverEnabled: true
                onClicked: {
                    if (root.ocrActive)
                        root.copyOcrRequested();
                    else
                        root.confirmed(root.pendingAction);
                }
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.6)
            implicitHeight: 18
            implicitWidth: 1
        }

        ToolbarIconButton {
            buttonEnabled: !root.ocrScanning
            icon.name: "content_copy"
            tooltipText: qsTr("Copy image to clipboard")
            visible: !root.ocrActive
            onClicked: root.confirmed("copy")
        }

        ToolbarIconButton {
            buttonEnabled: !root.ocrScanning
            icon.name: "document_scanner"
            tooltipText: qsTr("Select text (OCR)")
            visible: !root.ocrActive
            onClicked: root.confirmed("ocr")
        }

        ToolbarIconButton {
            buttonEnabled: !root.ocrScanning
            icon.name: "save"
            tooltipText: qsTr("Save to file")
            visible: !root.ocrActive
            onClicked: root.confirmed("save")
        }

        ToolbarIconButton {
            buttonEnabled: !root.ocrScanning
            icon.name: "restart_alt"
            tooltipText: qsTr("Reset selection")
            visible: !root.ocrActive
            onClicked: root.resetRequested()
        }

        ToolbarIconButton {
            icon.name: "select_all"
            tooltipText: qsTr("Select all text (Ctrl+A)")
            visible: root.ocrActive
            onClicked: root.selectAllOcrRequested()
        }

        ToolbarIconButton {
            icon.name: "crop"
            tooltipText: qsTr("Back to region selection")
            visible: root.ocrActive
            onClicked: root.backToRegionRequested()
        }

        ToolbarIconButton {
            icon.color: ColorsService.m3Colors.m3Error
            icon.name: "close"
            tooltipText: qsTr("Cancel (Esc)")
            onClicked: root.cancelled()
        }
    }

    component ToolbarIconButton: FloatingButton {
        Layout.alignment: Qt.AlignVCenter
        backgroundRadius: Appearance.rounding.full
        color: "transparent"
        elevated: false
        icon.color: ColorsService.m3Colors.m3OnSurface
        size: "compact"
    }
}
