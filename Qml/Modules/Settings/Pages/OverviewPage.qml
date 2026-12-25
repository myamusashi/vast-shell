pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs
import qs.Core.States

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("Workspace behavior")

        SettingRow {
            searchKey: "Enable Workspace Overview"
            searchKeywords: ["Enable Workspace Overview"]
            label: qsTr("Workspace overview")

            SettingsSwitch {
                checked: Configs.overview.enabled
                onCheckedChanged: {
                    Configs.overview.enabled = checked;
                    if (!checked && GlobalStates.isOverviewOpen)
                        GlobalStates.closePanel("overview");
                }
            }
        }

        SettingRow {
            label: qsTr("Close on New Workspace")

            SettingsSwitch {
                checked: Configs.overview.closeOnNewWorkspace
                onCheckedChanged: Configs.overview.closeOnNewWorkspace = checked
            }
        }

        SettingRow {
            label: qsTr("Follow Active Workspace")

            SettingsSwitch {
                checked: Configs.overview.followActiveWorkspace
                onCheckedChanged: Configs.overview.followActiveWorkspace = checked
            }
        }

        SettingRow {
            description: qsTr("Show empty workspaces in the range up to the highest active or occupied workspace.")
            label: qsTr("Show Empty Workspaces")

            SettingsSwitch {
                checked: Configs.overview.showEmptyWorkspaces
                onCheckedChanged: Configs.overview.showEmptyWorkspaces = checked
            }
        }

        SettingRow {
            description: qsTr("Stream window contents instead of showing snapshots.")
            label: qsTr("Live Window Previews")

            SettingsSwitch {
                checked: Configs.overview.live
                onCheckedChanged: Configs.overview.live = checked
            }
        }

        SettingRow {
            searchKey: "Background Dimming Alpha"
            searchKeywords: ["Background Dimming Alpha"]
            label: qsTr("Background dimming")

            SettingsValueSlider {
                displayScale: 100
                suffix: "%"
                from: 0.1
                stepSize: 0.1
                to: 1.0
                value: Configs.overview.alpha
                onMoved: Configs.overview.alpha = Math.round(value * 10) / 10
            }
        }

        SettingRow {
            description: qsTr("Set to zero to disable blur.")
            label: qsTr("Blur Radius")

            SettingsValueSlider {
                suffix: " px"
                from: 0
                stepSize: 1
                to: 64
                value: Configs.overview.blurRadius
                onMoved: Configs.overview.blurRadius = value
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: qsTr("%1 passes · %2% scale").arg(Configs.overview.blurPasses).arg(Math.round(100 * Configs.overview.blurDownsampleScale))
        title: qsTr("Behavior & Appearance")

        SettingRow {
            description: qsTr("More passes produce a smoother blur.")
            label: qsTr("Blur Passes")

            SettingsValueSlider {
                enabled: Configs.overview.blurRadius > 0
                from: 1
                snapEnabled: true
                stepSize: 1
                to: 4
                value: Configs.overview.blurPasses
                onMoved: Configs.overview.blurPasses = value
            }
        }

        SettingRow {
            description: qsTr("Lower values improve performance.")
            label: qsTr("Blur Downsample Scale")

            SettingsValueSlider {
                displayScale: 100
                suffix: "%"
                enabled: Configs.overview.blurRadius > 0
                from: 0.1
                stepSize: 0.1
                to: 1.0
                value: Configs.overview.blurDownsampleScale
                onMoved: Configs.overview.blurDownsampleScale = Math.round(value * 10) / 10
            }
        }
    }
}
