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
        if (pendingAction === "copy")
            return qsTr("Copy");
        if (pendingAction === "save")
            return qsTr("Save");
        return qsTr("Capture");
    }

    signal                   cancelled
    signal                   confirmed(string action)
    signal                   resetRequested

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
                    themedIcon: IconMap.check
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
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: root.confirmed(root.pendingAction)
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.6)
            implicitHeight: 18
            implicitWidth: 1
        }

        ToolbarIconButton {
            icon.name: "content_copy"
            tooltipText: qsTr("Copy to clipboard")
            onClicked: root.confirmed("copy")
        }

        ToolbarIconButton {
            icon.name: "save"
            tooltipText: qsTr("Save to file")
            onClicked: root.confirmed("save")
        }

        ToolbarIconButton {
            icon.name: "restart_alt"
            tooltipText: qsTr("Reset selection")
            onClicked: root.resetRequested()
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
