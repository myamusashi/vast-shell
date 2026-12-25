pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Button
import qs.Components.Base
import qs.Core.Configs
import qs.Components.Input
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: root

    property ListModel timeoutsModel: ListModel {}

    function           addTimeout() {
        timeoutsModel.append({
            timeoutSeconds: 60,
            timeoutCommand: "notify-send 'Idle' 'Timeout reached'",
            resumeCommand: ""
        });
        flushToConfig();
    }

    function           flushToConfig() {
        const arr = [];
        for (let i = 0; i < timeoutsModel.count; i++) {
            const e = timeoutsModel.get(i);
            arr.push({
                timeoutMonitor: e.timeoutSeconds,
                "on-timeout": e.timeoutCommand,
                "on-resume": e.resumeCommand
            });
        }
        Configs.idle.timeouts = arr;
    }

    function           removeTimeout(i) {
        timeoutsModel.remove(i);
        flushToConfig();
    }

    function           seedFromConfig() {
        timeoutsModel.clear();
        for (const e of Configs.idle.timeouts)
            timeoutsModel.append({
                timeoutSeconds: e.timeoutMonitor ?? 60,
                timeoutCommand: e["on-timeout"] ?? "",
                resumeCommand: e["on-resume"] ?? ""
            });
    }

    fillViewport: true
    Component.onCompleted: seedFromConfig()

    SettingsCard {
        title: qsTr("Idle Management")

        SettingRow {
            description: qsTr("Run actions after a period of inactivity.")
            searchKey: "Enable Idle Detection"
            searchKeywords: ["Enable Idle Detection"]
            label: qsTr("Idle detection")

            SettingsSwitch {
                checked: Configs.idle.enabled
                onCheckedChanged: Configs.idle.enabled = checked
            }
        }
    }

    SettingsCard {
        Layout.fillHeight: true
        searchKeywords: ["Timeout (seconds)", "Command on Timeout", "Command on Resume", "resume"]
        title: qsTr("Timeouts")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.medium
                text: qsTr("No timeouts yet. Add a timeout to run a command when idle.")
                visible: timeoutRepeater.count === 0
                wrapMode: Text.Wrap
            }

            Repeater {
                id: timeoutRepeater

                model: root.timeoutsModel
                delegate: SettingsEntryCard {
                    id: rootDelegate

                    required property int index
                    required property var modelData

                    headingText: qsTr("After %1 s").arg(rootDelegate.modelData.timeoutSeconds)
                    summary: rootDelegate.modelData.timeoutCommand

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.normal
                            text: qsTr("Timeout (seconds):")
                        }

                        MaterialTextField {
                            id: timeoutField

                            compact: true
                            Layout.preferredWidth: 80
                            font.bold: true
                            inputMethodHints: Qt.ImhDigitsOnly
                            text: rootDelegate.modelData.timeoutSeconds
                            onEditingFinished: {
                                let val = parseInt(text, 10);
                                if (isNaN(val) || val < 1)
                                    val = 5;
                                text = val;
                                root.timeoutsModel.setProperty(rootDelegate.index, "timeoutSeconds", val);
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.normal
                            text: qsTr("Command on Timeout:")
                        }

                        MaterialTextField {
                            id: onTimeoutField

                            compact: true
                            Layout.fillWidth: true
                            placeholderText: qsTr("Command that runs when the timeout is reached")
                            text: rootDelegate.modelData.timeoutCommand
                            onEditingFinished: root.timeoutsModel.setProperty(rootDelegate.index, "timeoutCommand", text)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.normal
                            text: qsTr("Command on Resume:")
                        }

                        MaterialTextField {
                            id: onResumeField

                            compact: true
                            Layout.fillWidth: true
                            placeholderText: qsTr("Command that runs when the session resumes")
                            text: rootDelegate.modelData.resumeCommand
                            onEditingFinished: root.timeoutsModel.setProperty(rootDelegate.index, "resumeCommand", text)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        Item {
                            Layout.fillWidth: true
                        }

                        ExtendedFloatingButton {
                            compact: true
                            text: qsTr("Apply")
                            onClicked: root.flushToConfig()
                        }

                        ExtendedFloatingButton {
                            compact: true
                            text: qsTr("Remove")
                            onClicked: root.removeTimeout(rootDelegate.index)
                        }
                    }
                }
            }
        }
    }

    footer: [
        Item {
            Layout.fillWidth: true
        },
        ExtendedFloatingButton {
            compact: true
            outlined: true
            text: qsTr("Add Timeout")
            textColor: ColorsService.m3Colors.m3OnSurface
            onClicked: {
                root.addTimeout();
                root.revealItem(timeoutRepeater, timeoutRepeater.count - 1);
            }
        }
    ]
}
