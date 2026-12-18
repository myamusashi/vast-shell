import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs

import "../Components"

SettingsPageBase {
    pageTitle: qsTr("Top Bar Configuration")

    SettingsCard {
        title: qsTr("Layout & Behavior")

        SettingRow {
            description: qsTr("Keep the top bar visible.")
            label: qsTr("Always Open Bar:")

            StyledSwitch {
                checked: Configs.bar.alwaysOpenBar
                onCheckedChanged: Configs.bar.alwaysOpenBar = checked
            }
        }

        SettingRow {
            description: qsTr("Automatically close the top bar when a window is open on the workspace and reveal it on top-edge hover. Does not reserve screen space.")
            label: qsTr("Auto-Hide Bar:")

            StyledSwitch {
                checked: Configs.bar.autoHideBar
                onCheckedChanged: Configs.bar.autoHideBar = checked
            }
        }

        SettingRow {
            description: qsTr("Use a centered iPhone-style notch for the top bar and host drawers and previews inside it.")
            label: qsTr("Compact Notch Style:")

            StyledSwitch {
                checked: Configs.bar.compactNotch
                onCheckedChanged: Configs.bar.compactNotch = checked
            }
        }

        SettingRow {
            description: qsTr("Height of the top bar in pixels.")
            label: qsTr("Bar Height:")

            StyledSlider {
                Layout.preferredWidth: 200
                from: 20
                stepSize: 1
                to: 100
                value: Configs.bar.barHeight
                onMoved: Configs.bar.barHeight = value
            }
        }
    }

    SettingsCard {
        title: qsTr("Workspace Display")

        SettingRow {
            description: qsTr("How many workspace indicators are shown on the bar.")
            label: qsTr("Number of Visible Workspaces:")

            StyledSlider {
                Layout.preferredWidth: 200
                from: 1
                showValuePopup: true
                snapEnabled: true
                stepSize: 1
                to: 15
                value: Configs.bar.visibleWorkspace
                onMoved: Configs.bar.visibleWorkspace = value
            }
        }
    }
}
