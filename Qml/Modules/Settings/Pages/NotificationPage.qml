import QtQuick

import qs.Core.Configs

import "../Components"

SettingsPageBase {

    SettingsCard {
        title: qsTr("Notification Limits")

        SettingRow {
            description: qsTr("Maximum number of notifications to keep.")
            searchKey: "Maximum Notifications"
            searchKeywords: ["Maximum Notifications"]
            label: qsTr("History limit")

            SettingsValueSlider {
                from: 10
                stepSize: 10
                to: 500
                value: Configs.notification.maximumNotification
                onMoved: Configs.notification.maximumNotification = value
            }
        }

        SettingRow {
            description: qsTr("Older notifications are removed automatically.")
            searchKey: "Maximum Notification Age (Days)"
            searchKeywords: ["Maximum Notification Age (Days)"]
            label: qsTr("Keep history for")

            SettingsValueSlider {
                suffix: value === 1 ? qsTr(" day") : qsTr(" days")
                from: 1
                stepSize: 1
                to: 30
                value: Configs.notification.maximumNotificationAge / 86400000
                onMoved: Configs.notification.maximumNotificationAge = value * 86400000
            }
        }

        SettingRow {
            searchKey: "Popup Timeout (Seconds)"
            searchKeywords: ["Popup Timeout (Seconds)"]
            label: qsTr("Popup duration")

            SettingsValueSlider {
                suffix: " s"
                from: 2
                stepSize: 1
                to: 15
                value: Math.round(Configs.notification.popupTimeout / 1000)
                onMoved: Configs.notification.popupTimeout = value * 1000
            }
        }
    }
}
