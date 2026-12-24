pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Wifi

ColumnLayout {
    id: root

    Layout.alignment: Qt.AlignCenter
    Layout.fillWidth: true
    spacing: Appearance.spacing.small

    Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(titleText.implicitHeight, settingsBtn.implicitHeight)

        StyledText {
            id: titleText

            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Math.round(Appearance.fonts.size.large * 1.5)
            font.weight: Font.DemiBold
            text: qsTr("Wi-Fi")
        }

        FloatingButton {
            id: settingsBtn

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            backgroundRadius: Appearance.rounding.small
            color: "transparent"
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.size: 18
            icon.themedIcon: IconMap.settings
            implicitHeight: 28
            implicitWidth: 28
            tooltipText: qsTr("Network settings")
            onClicked: {
                GlobalStates.closePanel("quickSettings");
                GlobalStates.openSettingsPage("Network & Internet");
            }
        }
    }

    StyledText {
        Layout.alignment: Qt.AlignCenter
        Layout.fillWidth: true
        color: {
            if (!WifiService.hasAdapter || !WifiService.wifiHardwareEnabled || !WifiService.nmManaged || WifiService.hasConnectivityIssue)
                return ColorsService.m3Colors.m3Error;
            if (WifiService.connectedNetwork)
                return ColorsService.m3Colors.m3Primary;
            return ColorsService.m3Colors.m3OnSurfaceVariant;
        }
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        text: WifiService.headerSubtitle
        wrapMode: Text.WordWrap
    }
}
