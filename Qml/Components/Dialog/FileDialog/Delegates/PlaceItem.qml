pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

StyledRect {
    id: root

    required property string icon
    required property bool   isSelected
    required property string label

    property bool            keyboardFocusable: true

    signal                   clicked

    function                 requestKeyboardFocus() {
        root.forceActiveFocus();
    }

    clip: true
    color: isSelected ? ColorsService.m3Colors.m3SecondaryContainer : "transparent"
    implicitHeight: 48
    radius: Appearance.rounding.small
    Keys.onReturnPressed: event => {
        root.clicked();
        event.accepted = true;
    }
    Keys.onSpacePressed: event => {
        root.clicked();
        event.accepted = true;
    }

    ColorBlend {
        id: foregroundBlend

        target: root.isSelected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
    }

    RowLayout {
        spacing: Appearance.spacing.normal

        anchors {
            fill: parent
            leftMargin: Appearance.margin.normal
            rightMargin: Appearance.margin.small
        }

        Icon {
            color: foregroundBlend.value
            font.pixelSize: Appearance.fonts.size.large
            icon: root.icon
        }

        StyledText {
            Layout.fillWidth: true
            color: foregroundBlend.value
            elide: Text.ElideRight
            font.bold: root.isSelected
            font.pixelSize: Appearance.fonts.size.normal
            text: root.label
        }
    }

    RippleMouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }

    Rectangle {
        anchors.fill: parent
        border.color: ColorsService.m3Colors.m3Primary
        border.width: 2
        color: "transparent"
        radius: root.radius
        visible: root.activeFocus
    }
}
