import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Components.Base
import qs.Components.Input
import qs.Services.Theme

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("Geographic Data")

        SettingRow {
            label: qsTr("Latitude")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 140
                placeholderText: "e.g., -6.200000"
                text: Configs.weather.latitude
                onTextChanged: Configs.weather.latitude = text
            }
        }

        SettingRow {
            label: qsTr("Longitude")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 140
                placeholderText: "e.g., 106.816666"
                text: Configs.weather.longitude
                onTextChanged: Configs.weather.longitude = text
            }
        }
    }

    SettingsCard {
        title: qsTr("Sync & Overview")

        SettingRow {
            searchKey: "Enable Quick Summary Widget"
            searchKeywords: ["Enable Quick Summary Widget"]
            label: qsTr("Show weather in quick settings")

            SettingsSwitch {
                checked: Configs.weather.enableQuickSummary
                onCheckedChanged: Configs.weather.enableQuickSummary = checked
            }
        }

        SettingRow {
            searchKey: "Weather Reload Time (s)"
            searchKeywords: ["Weather Reload Time (s)"]
            label: qsTr("Refresh interval (seconds)")

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.medium
                text: {
                    var secs = Configs.weather.reloadTime / 1000;
                    var mins = Math.round(secs / 60);
                    return qsTr("(%1 min)").arg(mins);
                }
            }

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 100
                text: (Configs.weather.reloadTime / 1000).toString()
                onTextChanged: {
                    var parsed = parseInt(text);
                    if (!isNaN(parsed) && parsed > 0) {
                        Configs.weather.reloadTime = parsed * 1000;
                    }
                }
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: Configs.weather.astronomyApiKey ? qsTr("Configured") : qsTr("No key")
        title: qsTr("Astronomy API")

        SettingRow {
            description: qsTr("API key from WeatherAPI.com for astronomy and forecast data.")
            label: qsTr("WeatherAPI.com Key")

            MaterialTextField {
                compact: true
                Layout.preferredWidth: 280
                placeholderText: qsTr("Enter your WeatherAPI.com API key")
                echoMode: TextInput.Password
                text: Configs.weather.astronomyApiKey
                onTextChanged: Configs.weather.astronomyApiKey = text
            }
        }
    }
}
