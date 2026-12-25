pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Components.Input
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: root

    property ListModel privacyBlockListModel: ListModel {}

    function           addEntry() {
        privacyBlockListModel.append({
            key: "",
            value: ""
        });
    }

    function           flushToConfig() {
        const obj = {};
        for (let i = 0; i < privacyBlockListModel.count; i++) {
            const e = privacyBlockListModel.get(i);
            if (e.key === "")
                continue;
            obj[e.key] = e.value;
        }
        Configs.privacy.blockPrivacyListNodesName = obj;
    }

    function           removeEntry(i) {
        privacyBlockListModel.remove(i);
        flushToConfig();
    }

    function           seedFromConfig() {
        privacyBlockListModel.clear();
        const map = Configs.privacy.blockPrivacyListNodesName;
        for (const k of Object.keys(map)) {
            privacyBlockListModel.append({
                key: k,
                value: String(map[k])
            });
        }
    }

    fillViewport: true
    Component.onCompleted: seedFromConfig()

    SettingsCard {
        title: qsTr("Privacy nodes")

        SettingRow {
            searchKey: "Enable privacy indicator"
            searchKeywords: ["Enable privacy indicator"]
            label: qsTr("Show privacy indicator")

            SettingsSwitch {
                checked: Configs.privacy.enablePrivacyIndicator
                onToggled: Configs.privacy.enablePrivacyIndicator = checked
            }
        }

        SettingRow {
            searchKey: "Privacy indicator in Dynamic Island"
            searchKeywords: ["Privacy indicator in Dynamic Island"]
            label: qsTr("Show in Dynamic Island")

            SettingsSwitch {
                checked: Configs.privacy.enablePrivacyIndicatorOnDynamicIsland
                onToggled: Configs.privacy.enablePrivacyIndicatorOnDynamicIsland = checked
            }
        }

        SettingRow {
            searchKey: "Show icon for privacy indicator"
            searchKeywords: ["Show icon for privacy indicator"]
            label: qsTr("Show privacy icons")

            SettingsSwitch {
                checked: Configs.privacy.enablePrivacyIcon
                onToggled: Configs.privacy.enablePrivacyIcon = checked
            }
        }
    }

    SettingsCard {
        Layout.fillHeight: true
        searchKey: "Privacy nodes block title"
        searchKeywords: ["Privacy nodes block title", "Name", "Value"]
        title: qsTr("Blocked titles")

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.medium
            text: qsTr("No titles blocked.")
            visible: blockedTitles.count === 0
        }

        Repeater {
            id: blockedTitles

            model: root.privacyBlockListModel
            delegate: SettingsEntryCard {
                id: rootDelegate

                required property int    index
                required property string key
                required property string value

                headingText: rootDelegate.key || qsTr("New title")
                summary: rootDelegate.value

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    MaterialTextField {
                        compact: true
                        Layout.topMargin: 8
                        outlined: true
                        surfaceColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        label: qsTr("Name")
                        text: rootDelegate.key
                        onEditingFinished: {
                            root.privacyBlockListModel.setProperty(rootDelegate.index, "key", text);
                            root.flushToConfig();
                        }
                    }

                    MaterialTextField {
                        compact: true
                        Layout.topMargin: 8
                        outlined: true
                        surfaceColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        label: qsTr("Value")
                        text: rootDelegate.value
                        onEditingFinished: {
                            root.privacyBlockListModel.setProperty(rootDelegate.index, "value", text);
                            root.flushToConfig();
                        }
                    }
                }

                ExtendedFloatingButton {
                    compact: true
                    Layout.alignment: Qt.AlignRight | Qt.AlignBottom
                    icon.color: ColorsService.m3Colors.m3Surface
                    icon.name: "delete"
                    text: qsTr("Remove")
                    textColor: ColorsService.m3Colors.m3Surface
                    onClicked: root.removeEntry(rootDelegate.index)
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
            text: qsTr("Add title")
            textColor: ColorsService.m3Colors.m3OnSurface
            onClicked: {
                root.addEntry();
                root.revealItem(blockedTitles, blockedTitles.count - 1);
            }
        }
    ]
}
