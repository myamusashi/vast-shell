pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Hyprland
import qs.Services.Theme
import qs.Modules.Settings.Components

Rectangle {
    id: root

    required property int    index
    required property string modelData

    readonly property string categoryLabel: EnvSchema.categoryLabelForKey(root.entryKey)
    readonly property var    entry: EnvService.entryById(root.modelData)
    readonly property bool   entryDbus: root.entry?.dbus === true
    readonly property bool   entryEnabled: root.entry?.enabled ?? true
    readonly property string entryKey: typeof root.entry?.key === "string" ? root.entry.key.trim() : ""
    readonly property var    entryProblems: EnvService.problems[root.modelData] ?? []
    readonly property string entryValue: typeof root.entry?.value === "string" ? root.entry.value : ""
    readonly property var    entryWarnings: EnvService.warnings[root.modelData] ?? []
    readonly property bool   hasWarnings: root.entryWarnings.length > 0
    readonly property bool   invalid: root.entryProblems.length > 0
    readonly property var    preset: EnvSchema.presetByKey(root.entryKey)

    property int             entryCount: 0
    property int             entryOrderIndex: 0
    property bool            expanded: false
    property bool            reorderAllowed: true

    signal                   deleted(string entryId)
    signal                   duplicated(string newEntryId)
    signal                   expandToggled

    Layout.fillWidth: true
    border.color: {
        if (root.invalid)
            return ColorsService.m3Colors.m3Error;
        if (root.expanded)
            return ColorsService.m3Colors.m3Primary;
        return Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.55);
    }
    border.width: root.invalid ? 2 : 1
    color: ColorsService.m3Colors.m3SurfaceContainer
    implicitHeight: cardLayout.implicitHeight + (Appearance.margin.normal * 2)
    radius: Appearance.rounding.normal

    ColumnLayout {
        id: cardLayout

        anchors {
            left: parent.left
            margins: Appearance.margin.normal
            right: parent.right
            top: parent.top
        }

        spacing: Appearance.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            RuleSummaryChip {
                Layout.alignment: Qt.AlignVCenter
                backgroundColor: ColorsService.m3Colors.m3SurfaceContainerHighest
                contentColor: ColorsService.m3Colors.m3OnSurfaceVariant
                maximumWidth: 64
                monospace: true
                text: `#${root.entryOrderIndex + 1}`
                tooltipText: qsTr("Entry #%1 — variables apply top to bottom").arg(root.entryOrderIndex + 1)
            }

            SettingsSwitch {
                id: enabledSwitch

                Layout.alignment: Qt.AlignVCenter
                checked: root.entryEnabled
                onToggled: EnvService.setEntryField(root.modelData, "enabled", checked)

                Tooltip {
                    anchorItem: enabledSwitch
                    text: root.entryEnabled ? qsTr("Disable variable") : qsTr("Enable variable")
                }
            }

            Item {
                id: headerClickArea

                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                implicitHeight: Math.max(32, headerSummaryRow.implicitHeight)

                RowLayout {
                    id: headerSummaryRow

                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }

                    opacity: root.entryEnabled ? 1.0 : 0.58
                    spacing: Appearance.spacing.small

                    StyledText {
                        readonly property bool untitled: root.entryKey === ""

                        Layout.fillWidth: true
                        color: untitled ? ColorsService.m3Colors.m3OnSurfaceVariant : ColorsService.m3Colors.m3OnSurface
                        elide: Text.ElideRight
                        font.family: untitled ? Appearance.fonts.family.sans : Appearance.fonts.family.mono
                        font.italic: untitled
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        maximumLineCount: 1
                        text: untitled ? qsTr("Untitled variable") : root.entryKey
                    }

                    RuleSummaryChip {
                        Layout.alignment: Qt.AlignVCenter
                        backgroundColor: ColorsService.m3Colors.m3SurfaceContainerHighest
                        contentColor: ColorsService.m3Colors.m3OnSurfaceVariant
                        text: qsTr("Disabled")
                        visible: !root.entryEnabled && !root.expanded
                    }

                    RuleSummaryChip {
                        Layout.alignment: Qt.AlignVCenter
                        backgroundColor: ColorsService.m3Colors.m3SurfaceContainerHighest
                        contentColor: ColorsService.m3Colors.m3OnSurfaceVariant
                        iconName: "warning"
                        text: qsTr("Note")
                        tooltipText: root.entryWarnings.join("\n")
                        visible: root.hasWarnings && !root.invalid && !root.expanded
                    }

                    RuleSummaryChip {
                        Layout.alignment: Qt.AlignVCenter
                        backgroundColor: ColorsService.m3Colors.m3ErrorContainer
                        contentColor: ColorsService.m3Colors.m3OnErrorContainer
                        iconName: "error"
                        text: root.entryProblems.length === 1 ? qsTr("1 issue") : qsTr("%1 issues").arg(root.entryProblems.length)
                        tooltipText: root.entryProblems.join("\n")
                        visible: root.invalid && !root.expanded
                    }
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: root.expandToggled()
                }
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                buttonEnabled: root.reorderAllowed && root.entryOrderIndex > 0
                color: "transparent"
                disabledTooltipText: root.reorderAllowed ? qsTr("Already at top") : qsTr("Clear filter to reorder variables")
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "keyboard_arrow_up"
                size: "small"
                tooltipText: qsTr("Move variable up")
                onClicked: EnvService.moveEntry(root.modelData, -1)
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                buttonEnabled: root.reorderAllowed && root.entryOrderIndex < root.entryCount - 1
                color: "transparent"
                disabledTooltipText: root.reorderAllowed ? qsTr("Already at bottom") : qsTr("Clear filter to reorder variables")
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "keyboard_arrow_down"
                size: "small"
                tooltipText: qsTr("Move variable down")
                onClicked: EnvService.moveEntry(root.modelData, 1)
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                color: "transparent"
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "content_copy"
                size: "small"
                tooltipText: qsTr("Duplicate variable")
                onClicked: {
                    const createdId = EnvService.duplicateEntry(root.modelData);
                    if (createdId !== "")
                        root.duplicated(createdId);
                }
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                color: "transparent"
                icon.color: ColorsService.m3Colors.m3Error
                icon.name: "delete"
                size: "small"
                tooltipText: qsTr("Delete variable")
                onClicked: {
                    root.deleted(root.modelData);
                    EnvService.deleteEntry(root.modelData);
                }
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                color: root.expanded ? ColorsService.m3Colors.m3PrimaryContainer : "transparent"
                icon.color: root.expanded ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: root.expanded ? "expand_less" : "expand_more"
                size: "small"
                tooltipText: root.expanded ? qsTr("Collapse variable") : qsTr("Expand variable")
                onClicked: root.expandToggled()
            }
        }

        Item {
            id: summaryChipStrip

            Layout.fillWidth: true
            implicitHeight: summaryFlow.implicitHeight
            visible: !root.expanded

            Flow {
                id: summaryFlow

                opacity: root.entryEnabled ? 1.0 : 0.58
                spacing: Appearance.spacing.small
                width: parent.width

                RuleSummaryChip {
                    backgroundColor: ColorsService.m3Colors.m3SecondaryContainer
                    contentColor: ColorsService.m3Colors.m3OnSecondaryContainer
                    text: root.categoryLabel
                }

                RuleSummaryChip {
                    backgroundColor: ColorsService.m3Colors.m3PrimaryContainer
                    contentColor: ColorsService.m3Colors.m3OnPrimaryContainer
                    maximumWidth: 360
                    monospace: true
                    text: root.entryValue !== "" ? root.entryValue : qsTr("(empty)")
                }

                RuleSummaryChip {
                    backgroundColor: ColorsService.m3Colors.m3SurfaceContainerHighest
                    contentColor: ColorsService.m3Colors.m3OnSurfaceVariant
                    text: qsTr("D-Bus")
                    tooltipText: qsTr("Exported to systemd and D-Bus activation environments via hl.env(name, value, true)")
                    visible: root.entryDbus
                }
            }

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: root.expandToggled()
            }
        }

        Loader {
            id: editorLoader

            Layout.fillWidth: true
            active: root.expanded
            visible: active
            sourceComponent: EnvVarCardEditor {
                entry: root.entry
                entryId: root.modelData
                entryProblems: root.entryProblems
                entryWarnings: root.entryWarnings
                invalid: root.invalid
                preset: root.preset
            }
        }
    }
}
