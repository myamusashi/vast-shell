pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Hyprland
import qs.Services.Theme

RowLayout {
    spacing: Appearance.spacing.normal

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurface
        text: qsTr("Night Light")
    }

    StyledSwitch {
        Accessible.name: qsTr("Night Light")
        Layout.preferredHeight: 32
        Layout.preferredWidth: 52
        checked: HyprsunsetService.isNightModeOn
        onToggled: {
            if (checked)
                HyprsunsetService.up();
            else
                HyprsunsetService.down();
        }
    }
}
