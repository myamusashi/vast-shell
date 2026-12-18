import QtQuick

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

StyledRect {
    id: root

    color: "transparent"
    implicitHeight: osIcon.contentHeight
    implicitWidth: osIcon.contentWidth
    radius: Appearance.rounding.small

    Icon {
        id: osIcon

        anchors.centerIn: parent
        color: ColorsService.m3Colors.m3Primary
        font.pixelSize: Appearance.fonts.size.larger * 1.3
        icon: Distro.icon(SystemUsageService.osId, SystemUsageService.osIdLike)
        type: Icon.Nerd
    }

    MouseArea {
        anchors.fill: parent
        onClicked: GlobalStates.isSettingsOpen = true
    }

    Tooltip {
        anchorItem: root
        text: SystemUsageService.osPrettyName ? qsTr("%1 · Settings").arg(SystemUsageService.osPrettyName) : qsTr("Settings")
    }
}
