pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services
import qs.Services.Theme

RowLayout {
    id: root

    signal alternateClicked
    signal cancelClicked
    signal confirmClicked

    spacing: Appearance.spacing.small

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        text: qsTr("Press Esc to cancel")
        textFormat: Text.PlainText
        visible: PinentryService.promptMode === "notice"
    }

    Item {
        Layout.fillWidth: true
        visible: PinentryService.promptMode !== "notice"
    }

    ExtendedFloatingButton {
        color: "transparent"
        compact: true
        outlined: true
        text: PinentryService.cancelButtonText
        textColor: ColorsService.m3Colors.m3OnSurface
        visible: PinentryService.showCancelButton
        onClicked: root.cancelClicked()
    }

    ExtendedFloatingButton {
        color: ColorsService.m3Colors.m3SecondaryContainer
        compact: true
        text: PinentryService.alternateButtonText
        textColor: ColorsService.m3Colors.m3OnSecondaryContainer
        visible: PinentryService.showAlternateButton
        onClicked: root.alternateClicked()
    }

    ExtendedFloatingButton {
        id: confirmActionButton

        color: ColorsService.m3Colors.m3Primary
        compact: true
        text: PinentryService.confirmButtonText
        textColor: ColorsService.m3Colors.m3OnPrimary
        visible: PinentryService.showConfirmButton
        onClicked: root.confirmClicked()
    }
}
