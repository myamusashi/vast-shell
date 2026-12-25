pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog.FileDialog
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Hyprland
import qs.Components.Input
import qs.Services.Theme

import "../../Components"

Rectangle {
    id: root

    required property string modelData

    readonly property var    availableModes: MonitorService.liveMonitorFor(modelData)?.lastIpcObject?.availableModes ?? []
    readonly property var    cmValues: ["auto", "srgb", "dcip3", "dp3", "adobe", "wide", "edid", "hdr", "hdredid"]
    readonly property var    entry: item.entry ?? {}
    readonly property var    item: MonitorService.monitorItemForKey(modelData) ?? ({
            entry: {},
            live: false
        })
    readonly property bool   modified: MonitorService.isMonitorModified(modelData)
    readonly property var    transformLabels: [qsTr("Normal"), qsTr("90°"), qsTr("180°"), qsTr("270°"), qsTr("Flipped"), qsTr("Flipped 90°"), qsTr("Flipped 180°"), qsTr("Flipped 270°")]

    function                 applyMode(mode: string): void {
        const parsed = MonitorService.parseModeString(mode);
        if (parsed === null)
            return;
        setField("width", parsed.width);
        setField("height", parsed.height);
        setField("refreshRate", parsed.refreshRate);
    }

    function                 commitFloat(field: string, text: string, min: real, max: real): void {
        const parsed = parseFloat(text);
        if (isNaN(parsed))
            return;
        setField(field, Math.min(Math.max(parsed, min), max));
    }

    function                 currentModeIndex(): int {
        return availableModes.findIndex(mode => {
            const parsed = MonitorService.parseModeString(mode);
            return parsed !== null && parsed.width === (entry.width ?? -1) && parsed.height === (entry.height ?? -1) && Math.abs(parsed.refreshRate - (entry.refreshRate ?? 0)) < 0.01;
        });
    }

    function                 currentModeText(): string {
        const index = currentModeIndex();
        if (index >= 0)
            return availableModes[index];
        return `${entry.width ?? "?"}x${entry.height ?? "?"}@${entry.refreshRate ?? "?"}`;
    }

    function                 setField(field: string, value: var): void {
        MonitorService.setField(modelData, field, value);
    }

    Layout.fillWidth: true
    color: ColorsService.m3Colors.m3SurfaceContainerHighest
    implicitHeight: contentColumn.implicitHeight + Appearance.margin.normal * 2
    radius: Appearance.rounding.normal
    component EditorField: MaterialTextField {
        compact: true
        placeholderText: ""
    }

    ColumnLayout {
        id: contentColumn

        spacing: Appearance.spacing.small

        anchors {
            left: parent.left
            margins: Appearance.margin.normal
            right: parent.right
            top: parent.top
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: (root.entry.model ?? "") !== "" ? root.entry.model : root.modelData
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    text: (root.item.live ? qsTr("connected") : qsTr("not connected")) + (root.entry.lastConnector ? ` · ${root.entry.lastConnector}` : "") + (root.entry.primary === true ? ` · ${qsTr("primary")}` : "")
                }
            }

            Rectangle {
                id: modifiedDot

                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 6
                Layout.preferredWidth: 6
                color: ColorsService.m3Colors.m3Primary
                radius: 3
                visible: root.modified

                Tooltip {
                    anchorItem: modifiedDot
                    text: qsTr("Modified — will be written on Apply")
                }
            }

            ExtendedFloatingButton {
                compact: true
                enabled: root.modified
                outlined: true
                text: qsTr("Revert")
                textColor: ColorsService.m3Colors.m3OnSurface
                onClicked: MonitorService.revertMonitor(root.modelData)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("Mode:")

            SplitButton {
                id: modeButton

                compact: true
                text: root.currentModeText()
                model: root.availableModes.map(mode => {
                    return {
                        text: mode
                    };
                })
                currentIndex: root.currentModeIndex()
                showScrollBar: true
                visible: root.item.live && root.availableModes.length > 0
                onClicked: modeButton.openMenu()
                onMenuItemActivated: index => root.applyMode(root.availableModes[index])
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                text: `${root.entry.width ?? "?"}x${root.entry.height ?? "?"}@${root.entry.refreshRate ?? "?"}`
                visible: !(root.item.live && root.availableModes.length > 0)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("Scale:")

            EditorField {
                id: scaleField

                implicitWidth: 90
                onAccepted: root.commitFloat("scale", text, 0.25, 10)
                onActiveFocusChanged: {
                    if (!activeFocus)
                        root.commitFloat("scale", text, 0.25, 10);
                }

                Binding {
                    target: scaleField
                    property: "text"
                    value: String(root.entry.scale ?? 1)
                    when: !scaleField.activeFocus
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("Transform:")

            SplitButton {
                id: transformButton

                compact: true
                text: root.transformLabels[root.entry.transform ?? 0] ?? qsTr("Normal")
                model: root.transformLabels.map(label => {
                    return {
                        text: label
                    };
                })
                currentIndex: root.entry.transform ?? 0
                showScrollBar: true
                onClicked: transformButton.openMenu()
                onMenuItemActivated: index => root.setField("transform", index)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("Bit depth:")

            SplitButton {
                id: bitdepthButton

                compact: true
                text: (root.entry.bitdepth ?? 8) === 10 ? qsTr("10-bit") : qsTr("8-bit")
                model: [
                    {
                        text: qsTr("8-bit")
                    },
                    {
                        text: qsTr("10-bit")
                    }
                ]
                currentIndex: (root.entry.bitdepth ?? 8) === 10 ? 1 : 0
                onClicked: bitdepthButton.openMenu()
                onMenuItemActivated: index => root.setField("bitdepth", index === 1 ? 10 : 8)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("Color preset:")

            SplitButton {
                id: cmButton

                compact: true
                text: root.entry.cm ?? "srgb"
                model: root.cmValues.map(value => {
                    return {
                        text: value
                    };
                })
                currentIndex: root.cmValues.indexOf(String(root.entry.cm ?? "srgb"))
                showScrollBar: true
                onClicked: cmButton.openMenu()
                onMenuItemActivated: index => root.setField("cm", root.cmValues[index])
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("SDR brightness:")

            EditorField {
                id: sdrBrightnessField

                implicitWidth: 90
                onAccepted: root.commitFloat("sdrbrightness", text, 0.0, 10.0)
                onActiveFocusChanged: {
                    if (!activeFocus)
                        root.commitFloat("sdrbrightness", text, 0.0, 10.0);
                }

                Binding {
                    target: sdrBrightnessField
                    property: "text"
                    value: String(root.entry.sdrbrightness ?? 1.0)
                    when: !sdrBrightnessField.activeFocus
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("SDR saturation:")

            EditorField {
                id: sdrSaturationField

                implicitWidth: 90
                onAccepted: root.commitFloat("sdrsaturation", text, 0.0, 10.0)
                onActiveFocusChanged: {
                    if (!activeFocus)
                        root.commitFloat("sdrsaturation", text, 0.0, 10.0);
                }

                Binding {
                    target: sdrSaturationField
                    property: "text"
                    value: String(root.entry.sdrsaturation ?? 1.0)
                    when: !sdrSaturationField.activeFocus
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            label: qsTr("ICC profile:")

            EditorField {
                id: iccField

                implicitWidth: 190
                placeholderText: qsTr("None")
                onAccepted: root.setField("icc", text)
                onActiveFocusChanged: {
                    if (!activeFocus)
                        root.setField("icc", text);
                }

                Binding {
                    target: iccField
                    property: "text"
                    value: String(root.entry.icc ?? "")
                    when: !iccField.activeFocus
                }
            }

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.small
                icon.name: "folder_open"
                tooltipText: qsTr("Browse ICC profile")
                onClicked: iccFileDialog.openFileDialog()
            }
        }

        SettingRow {
            Layout.fillWidth: true
            description: qsTr("Keep the bar, dock, volume, OSD, and shell drawers focused on this monitor on Apply. Only one monitor can be primary.")
            label: qsTr("Primary:")

            SettingsSwitch {
                checked: root.entry.primary === true
                onToggled: MonitorService.setPrimary(root.modelData, checked)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            description: qsTr("Removes the monitor from the layout on Apply.")
            label: qsTr("Disabled:")

            SettingsSwitch {
                checked: root.entry.disabled === true
                onToggled: root.setField("disabled", checked)
            }
        }
    }

    FileDialog {
        id: iccFileDialog

        nameFilters: ["*.icc", "*.icm"]
        onFileSelected: path => root.setField("icc", path)
    }
}
