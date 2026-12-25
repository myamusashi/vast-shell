import QtQuick

import qs.Core.Configs

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("Layout & Behavior")

        SettingRow {
            searchKey: "Always Open Bar"
            searchKeywords: ["Always Open Bar"]
            label: qsTr("Always show the bar")

            SettingsSwitch {
                checked: Configs.bar.alwaysOpenBar
                onCheckedChanged: Configs.bar.alwaysOpenBar = checked
            }
        }

        SettingRow {
            description: qsTr("Move the pointer to the top edge to show the bar.")
            searchKey: "Auto-Hide Bar"
            searchKeywords: ["Auto-Hide Bar"]
            label: qsTr("Auto-hide the bar")

            SettingsSwitch {
                checked: Configs.bar.autoHideBar
                onCheckedChanged: Configs.bar.autoHideBar = checked
            }
        }

        SettingRow {
            description: qsTr("Center the bar controls and drawers in a notch.")
            searchKey: "Compact Notch Style"
            searchKeywords: ["Compact Notch Style"]
            label: qsTr("Compact notch")

            SettingsSwitch {
                checked: Configs.bar.compactNotch
                onCheckedChanged: Configs.bar.compactNotch = checked
            }
        }

        SettingRow {
            label: qsTr("Bar Height")

            SettingsValueSlider {
                suffix: " px"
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
            searchKey: "Number of Visible Workspaces"
            searchKeywords: ["Number of Visible Workspaces"]
            label: qsTr("Visible workspaces")

            SettingsValueSlider {
                from: 1
                snapEnabled: true
                stepSize: 1
                to: 15
                value: Configs.bar.visibleWorkspace
                onMoved: Configs.bar.visibleWorkspace = value
            }
        }
    }
}
