import QtQuick

import qs.Core.Configs

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("Layout & Behavior")

        SettingRow {
            description: qsTr("Right-click a pinned app to unpin it.")
            searchKey: "Enable Dock"
            searchKeywords: ["Enable Dock"]
            label: qsTr("Show dock")

            SettingsSwitch {
                checked: Configs.dock.enabled
                onCheckedChanged: Configs.dock.enabled = checked
            }
        }

        SettingRow {
            description: qsTr("Include windows from other workspaces.")
            label: qsTr("Show All Workspaces")

            SettingsSwitch {
                checked: Configs.dock.showAllWorkspaces
                onCheckedChanged: Configs.dock.showAllWorkspaces = checked
            }
        }

        SettingRow {
            label: qsTr("Dock Height")

            SettingsValueSlider {
                suffix: " px"
                from: 48
                stepSize: 1
                to: 100
                value: Configs.dock.dockHeight
                onMoved: Configs.dock.dockHeight = value
            }
        }

        SettingRow {
            label: qsTr("Icon Size")

            SettingsValueSlider {
                suffix: " px"
                from: 28
                stepSize: 1
                to: 64
                value: Configs.dock.iconSlot
                onMoved: Configs.dock.iconSlot = value
            }
        }
    }
}
