import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Components.Input

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("General Settings")

        SettingsGrid {

            SettingRow {
                searchKey: "Enable Clipboard"
                searchKeywords: ["Enable Clipboard"]
                label: qsTr("Clipboard history")

                SettingsSwitch {
                    checked: Configs.clipboard.enabled
                    onCheckedChanged: Configs.clipboard.enabled = checked
                }
            }

            SettingRow {
                searchKey: "Enable Previews"
                searchKeywords: ["Enable Previews"]
                label: qsTr("Show previews")

                SettingsSwitch {
                    checked: Configs.clipboard.enablePreview
                    onCheckedChanged: Configs.clipboard.enablePreview = checked
                }
            }

            SettingRow {
                searchKey: "Enable Vim Keybinds"
                searchKeywords: ["Enable Vim Keybinds"]
                label: qsTr("Vim navigation")

                SettingsSwitch {
                    checked: Configs.clipboard.enableVimKeybinds
                    onCheckedChanged: Configs.clipboard.enableVimKeybinds = checked
                }
            }

            SettingRow {
                searchKey: "Keep Clipboard Open After Copy"
                searchKeywords: ["Keep Clipboard Open After Copy"]
                label: qsTr("Stay open after copying")

                SettingsSwitch {
                    checked: Configs.clipboard.keepOpenAfterCopy
                    onCheckedChanged: Configs.clipboard.keepOpenAfterCopy = checked
                }
            }
        }

        SettingRow {
            searchKey: "List entries"
            searchKeywords: ["List entries"]
            label: qsTr("Entries per page")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 120
                text: Configs.clipboard.listEntries
                onTextChanged: {
                    var parsed = parseInt(text);
                    if (!isNaN(parsed) && parsed > 0)
                        Configs.clipboard.listEntries = parsed;
                }
            }
        }

        SettingRow {
            searchKey: "Max Entries"
            searchKeywords: ["Max Entries"]
            label: qsTr("History limit")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 120
                text: Configs.clipboard.maxEntries
                onTextChanged: {
                    var parsed = parseInt(text);
                    if (!isNaN(parsed) && parsed > 0)
                        Configs.clipboard.maxEntries = parsed;
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Window size")

        SettingRow {
            label: qsTr("Width")

            SettingsValueSlider {
                suffix: " px"
                from: 100
                stepSize: 10
                to: 1000
                value: Configs.clipboard.width
                onMoved: Configs.clipboard.width = value
            }
        }

        SettingRow {
            label: qsTr("Height")

            SettingsValueSlider {
                suffix: " px"
                from: 100
                stepSize: 10
                to: 1000
                value: Configs.clipboard.height
                onMoved: Configs.clipboard.height = value
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: Configs.clipboard.enablePreview ? Configs.clipboard.preview.sourceWidth + " px" : qsTr("Previews off")
        title: qsTr("Preview Settings")

        SettingRow {
            enabled: Configs.clipboard.enablePreview
            description: qsTr("Show a notice when preview text is cut short.")
            label: qsTr("Show Truncated Notice")

            SettingsSwitch {
                checked: Configs.clipboard.showTruncatedText
                onCheckedChanged: {
                    Configs.clipboard.showTruncatedText = checked;
                    Configs.clipboard.preview.showTruncatedText = checked;
                }
            }
        }

        SettingRow {
            enabled: Configs.clipboard.enablePreview
            label: qsTr("Preview Width")

            SettingsValueSlider {
                suffix: " px"
                from: 100
                stepSize: 10
                to: 1000
                value: Configs.clipboard.preview.sourceWidth
                onMoved: Configs.clipboard.preview.sourceWidth = value
            }
        }
    }
}
