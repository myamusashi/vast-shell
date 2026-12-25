pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Menu
import qs.Core.Configs
import qs.Services.Hyprland
import qs.Components.Input
import qs.Services.Theme
import qs.Core.Utils
import qs.Modules.Settings.Components

ColumnLayout {
    id: root

    required property var    entry
    required property string entryId
    required property var    entryProblems
    required property var    entryWarnings
    required property bool   invalid
    required property var    preset

    readonly property bool   entryDbus: root.entry?.dbus === true
    readonly property var    suggestions: root.preset?.suggestions ?? []

    function                 syncFields(): void {
        if (!keyField.activeFocus)
            keyField.text = typeof root.entry?.key === "string" ? root.entry.key : "";
        if (!valueField.activeFocus)
            valueField.text = typeof root.entry?.value === "string" ? root.entry.value : "";
    }

    spacing: Appearance.spacing.normal
    Component.onCompleted: root.syncFields()
    onEntryChanged: root.syncFields()

    Rectangle {
        Layout.fillWidth: true
        color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.35)
        implicitHeight: 1
    }

    Rectangle {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3ErrorContainer
        implicitHeight: errorBannerRow.implicitHeight + (Appearance.margin.normal * 2)
        radius: Appearance.rounding.normal
        visible: root.invalid

        RowLayout {
            id: errorBannerRow

            anchors {
                left: parent.left
                margins: Appearance.margin.normal
                right: parent.right
                top: parent.top
            }

            spacing: Appearance.spacing.small

            Icon {
                Layout.alignment: Qt.AlignTop
                color: ColorsService.m3Colors.m3OnErrorContainer
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.error
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnErrorContainer
                font.pixelSize: Appearance.fonts.size.small
                text: root.entryProblems.join("\n")
                wrapMode: Text.Wrap
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3SurfaceContainerHighest
        implicitHeight: warningBannerRow.implicitHeight + (Appearance.margin.normal * 2)
        radius: Appearance.rounding.normal
        visible: root.entryWarnings.length > 0

        RowLayout {
            id: warningBannerRow

            anchors {
                left: parent.left
                margins: Appearance.margin.normal
                right: parent.right
                top: parent.top
            }

            spacing: Appearance.spacing.small

            Icon {
                Layout.alignment: Qt.AlignTop
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.warning
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: root.entryWarnings.join("\n")
                wrapMode: Text.Wrap
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        text: root.preset ? String(root.preset.description ?? "") : ""
        visible: text !== ""
        wrapMode: Text.Wrap
    }

    GridLayout {
        Layout.fillWidth: true
        columnSpacing: Appearance.spacing.normal
        columns: 2
        rowSpacing: Appearance.spacing.small

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            text: qsTr("Variable name")
        }

        MaterialTextField {
            id: keyField

            Layout.fillWidth: true
            compact: true
            placeholderText: qsTr("e.g. QT_QPA_PLATFORM")
            onAccepted: {
                const trimmed = text.trim();
                text          = trimmed;
                if (trimmed !== (root.entry?.key ?? ""))
                    EnvService.setEntryField(root.entryId, "key", trimmed);
            }
            onActiveFocusChanged: {
                if (!activeFocus) {
                    const trimmed = text.trim();
                    text          = trimmed;
                    if (trimmed !== (root.entry?.key ?? ""))
                        EnvService.setEntryField(root.entryId, "key", trimmed);
                }
            }
            onTextEdited: EnvService.setEntryField(root.entryId, "key", text)
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            text: qsTr("Value")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            MaterialTextField {
                id: valueField

                Layout.fillWidth: true
                compact: true
                placeholderText: qsTr("Raw value without surrounding quotes")
                onAccepted: {
                    if (text !== (root.entry?.value ?? ""))
                        EnvService.setEntryField(root.entryId, "value", text);
                }
                onActiveFocusChanged: {
                    if (!activeFocus && text !== (root.entry?.value ?? ""))
                        EnvService.setEntryField(root.entryId, "value", text);
                }
                onTextEdited: EnvService.setEntryField(root.entryId, "value", text)
            }

            Item {
                id: suggestionAnchor

                Layout.alignment: Qt.AlignVCenter
                implicitHeight: suggestionButton.implicitHeight
                implicitWidth: suggestionButton.implicitWidth
                visible: root.suggestions.length > 0

                FloatingButton {
                    id: suggestionButton

                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3SecondaryContainer
                    icon.color: ColorsService.m3Colors.m3OnSecondaryContainer
                    icon.name: "list_alt"
                    size: "small"
                    tooltipText: qsTr("Suggested values")
                    onClicked: suggestionMenu.open()
                }

                DropdownMenu {
                    id: suggestionMenu

                    anchorItem: suggestionButton
                    maxWidth: 280
                    model: root.suggestions
                    popupParent: suggestionAnchor
                    showScrollBar: true
                    width: 220
                    onActivated: index => {
                        if (index >= 0 && index < root.suggestions.length) {
                            const chosen    = String(root.suggestions[index]);
                            valueField.text = chosen;
                            EnvService.setEntryField(root.entryId, "value", chosen);
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.Medium
                text: qsTr("Export to systemd and D-Bus")
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Calls hl.env(name, value, true) so systemd user services and D-Bus portals inherit this variable.")
                wrapMode: Text.Wrap
            }
        }

        SettingsSwitch {
            Layout.alignment: Qt.AlignVCenter
            checked: root.entryDbus
            onToggled: EnvService.setEntryField(root.entryId, "dbus", checked)
        }
    }
}
