import QtQuick

import qs.Core.Configs
import qs.Components.Button

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("Player Preferences")

        SettingRow {
            searchKey: "Enable lyrics in media player"
            searchKeywords: ["Enable lyrics in media player"]
            label: qsTr("Show synchronized lyrics")

            SettingsSwitch {
                checked: Configs.mediaPlayer.showLyrics
                onToggled: Configs.mediaPlayer.showLyrics = checked
            }
        }

        SettingRow {
            description: qsTr("Positive values show lyrics earlier. Negative values delay them.")
            label: qsTr("Lyrics timing offset (ms)")

            SettingsValueSlider {
                suffix: " ms"
                from: -1000
                stepSize: 10
                to: 1000
                value: Configs.mediaPlayer.lyricsOffsetMs
                onMoved: Configs.mediaPlayer.lyricsOffsetMs = Math.round(value)
            }
        }
    }

    SettingsCard {
        title: qsTr("Playback & colors")

        SettingRow {
            searchKey: "Enable dynamic colors from cover art"
            searchKeywords: ["Enable dynamic colors from cover art"]
            label: qsTr("Use album colors")

            SettingsSwitch {
                checked: Configs.mediaPlayer.dynamicColorsCover
                onToggled: Configs.mediaPlayer.dynamicColorsCover = checked
            }
        }

        SettingRow {
            searchKey: "Auto-switch to the active player"
            searchKeywords: ["Auto-switch to the active player"]
            label: qsTr("Follow the active player")

            SettingsSwitch {
                checked: Configs.mediaPlayer.autoSwitchActivePlayer
                onToggled: Configs.mediaPlayer.autoSwitchActivePlayer = checked
            }
        }

        SettingRow {
            searchKey: "Slider type"
            searchKeywords: ["Slider type"]
            label: qsTr("Playback slider")

            ConnectedButtonGroup {
                readonly property int selectedIndex: model.findIndex(entry => entry === Configs.mediaPlayer.sliderType)

                compact: true
                currentIndex: selectedIndex
                model: ["Wavy", "WaveForm"]
                onClicked: index => Configs.mediaPlayer.sliderType = model[index]
            }
        }
    }
}
