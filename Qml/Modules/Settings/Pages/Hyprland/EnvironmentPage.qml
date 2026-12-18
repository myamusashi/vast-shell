pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Services.Hyprland
import qs.Components.Input
import qs.Services.Theme

import "../../Components"

SettingsPageBase {
    id: root

    readonly property bool allVisibleExpanded: root.visibleEntryIds.length > 0 && root.visibleEntryIds.every(entryId => root.expandedEntryIds[entryId] === true)
    readonly property bool filterActive: root.searchQuery.trim() !== "" || root.statusFilterIndex !== 0
    readonly property int  invalidCount: EnvService.entries.filter(entry => (EnvService.problems[entry.id] ?? []).length > 0).length
    readonly property var  presetPickerItems: EnvSchema.presets.map(preset => {
        const categoryLabel = EnvSchema.categoryLabel(String(preset.category));
        const alreadyAdded  = EnvService.findEntryByKey(String(preset.key)) !== null;
        const suffix        = alreadyAdded ? qsTr(" (added)") : "";
        return {
            item: preset,
            searchText: `${preset.key} ${categoryLabel} ${preset.description}`,
            text: `${preset.key} — ${categoryLabel}${suffix}`
        };
    })
    readonly property var  statusFilterModel: {
        if (root.invalidCount > 0)
            return [qsTr("All"), qsTr("Enabled"), qsTr("Disabled"), qsTr("Issues (%1)").arg(root.invalidCount)];
        return [qsTr("All"), qsTr("Enabled"), qsTr("Disabled")];
    }
    readonly property int  totalCount: EnvService.entries.length

    property var           expandedEntryIds: ({})
    property string        searchQuery: ""
    property int           statusFilterIndex: 0
    property string        visibleEntryIdCache: ""
    property var           visibleEntryIds: []

    function               clearFilters(): void {
        searchField.text       = "";
        root.searchQuery       = "";
        root.statusFilterIndex = 0;
    }

    function               computeVisibleEntryIds(): var {
        return EnvService.entries.filter(entry => root.entryMatchesFilter(entry)).map(entry => entry.id);
    }

    function               entryMatchesFilter(entry: var): bool {
        if (!entry)
            return false;
        if (root.statusFilterIndex === 1 && entry.enabled === false)
            return false;
        if (root.statusFilterIndex === 2 && entry.enabled !== false)
            return false;
        if (root.statusFilterIndex === 3 && (EnvService.problems[entry.id] ?? []).length === 0)
            return false;

        const query = root.searchQuery.trim().toLowerCase();
        if (query === "")
            return true;

        const key      = String(entry.key ?? "");
        const value    = String(entry.value ?? "");
        const category = EnvSchema.categoryLabelForKey(key);
        const preset   = EnvSchema.presetByKey(key.trim());
        const desc     = preset ? String(preset.description ?? "") : "";

        return key.toLowerCase().includes(query) || value.toLowerCase().includes(query) || category.toLowerCase().includes(query) || desc.toLowerCase().includes(query) || (entry.dbus === true && "dbus".includes(query));
    }

    function               pruneExpandedIds(): void {
        const existing = {};
        for (const entry of EnvService.entries)
            existing[entry.id] = true;

        const next = {};
        for (const entryId of Object.keys(root.expandedEntryIds)) {
            if (existing[entryId] && root.expandedEntryIds[entryId] === true)
                next[entryId] = true;
        }
        root.expandedEntryIds = next;
    }

    function               refreshVisibleEntryIds(): void {
        const snapshot = root.computeVisibleEntryIds();
        const joined   = snapshot.join("\u0002");
        if (joined === root.visibleEntryIdCache)
            return;
        root.visibleEntryIdCache = joined;
        root.visibleEntryIds     = snapshot;
    }

    function               revealEntryById(entryId: string): void {
        root.refreshVisibleEntryIds();
        const visibleIndex = root.visibleEntryIds.indexOf(entryId);
        if (visibleIndex >= 0)
            root.revealItem(entryRepeater, visibleIndex);
    }

    function               setEntryExpanded(entryId: string, expanded: bool): void {
        const next = Object.assign({}, root.expandedEntryIds);
        if (expanded)
            next[entryId] = true;
        else
            delete next[entryId];
        root.expandedEntryIds = next;
    }

    function               toggleEntryExpanded(entryId: string): void {
        root.setEntryExpanded(entryId, root.expandedEntryIds[entryId] !== true);
    }

    function               toggleExpandAll(): void {
        const next   = Object.assign({}, root.expandedEntryIds);
        const expand = !root.allVisibleExpanded;
        for (const entryId of root.visibleEntryIds) {
            if (expand)
                next[entryId] = true;
            else
                delete next[entryId];
        }
        root.expandedEntryIds = next;
    }

    pageTitle: qsTr("Hyprland Environment")
    Component.onCompleted: {
        SetupService.ensureEnvLuaFile();
        root.refreshVisibleEntryIds();
    }
    onInvalidCountChanged: {
        if (root.statusFilterIndex === 3 && root.invalidCount === 0)
            root.statusFilterIndex = 0;
    }
    onSearchQueryChanged: root.refreshVisibleEntryIds()
    onStatusFilterIndexChanged: root.refreshVisibleEntryIds()

    Connections {

        function onEntriesChanged(): void {
            root.refreshVisibleEntryIds();
        }

        function onProblemsChanged(): void {
            if (root.statusFilterIndex === 3)
                root.refreshVisibleEntryIds();
        }

        target: EnvService
    }

    HyprlandNoticeCard {
        icon: "warning"
        visible: !SetupService.onHyprland
        warning: true

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnErrorContainer
            text: qsTr("Hyprland with Lua configuration was not detected. Environment variables are saved, but only Hyprland applies them.")
            wrapMode: Text.Wrap
        }
    }

    HyprlandNoticeCard {
        icon: "info"

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            text: qsTr("Values are passed to hl.env() as raw strings without quotes. Compositor startup variables (HYPRLAND_*, AQ_*) and running apps require restarting Hyprland to take full effect. If you use UWSM, the Hyprland wiki recommends ~/.config/uwsm/env instead.")
            wrapMode: Text.Wrap
        }
    }

    SettingsCard {
        title: qsTr("Environment Variables")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                text: qsTr("Entries apply top to bottom via hl.env(). Enable D-Bus export for variables needed by systemd user services and desktop portals.")
                wrapMode: Text.Wrap
            }

            RuleSummaryChip {
                Layout.alignment: Qt.AlignTop
                backgroundColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                contentColor: ColorsService.m3Colors.m3OnSurfaceVariant
                monospace: true
                text: {
                    if (root.filterActive)
                        return qsTr("%1 / %2").arg(root.visibleEntryIds.length).arg(root.totalCount);
                    if (root.totalCount === 1)
                        return qsTr("1 variable");
                    return qsTr("%1 variables").arg(root.totalCount);
                }
                visible: root.totalCount > 0
            }

            RuleSummaryChip {
                Layout.alignment: Qt.AlignTop
                backgroundColor: ColorsService.m3Colors.m3ErrorContainer
                contentColor: ColorsService.m3Colors.m3OnErrorContainer
                iconName: "error"
                text: root.invalidCount === 1 ? qsTr("1 invalid") : qsTr("%1 invalid").arg(root.invalidCount)
                visible: root.invalidCount > 0
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            RulePickerField {
                id: presetPicker

                Layout.fillWidth: true
                items: root.presetPickerItems
                placeholderText: qsTr("Add from Hyprland wiki preset...")
                showScrollBar: true
                onItemActivated: preset => {
                    if (root.filterActive)
                        root.clearFilters();
                    const key      = String(preset.key ?? "");
                    const existing = EnvService.findEntryByKey(key);
                    const targetId = existing ? String(existing.id) : EnvService.addPreset(key);
                    root.setEntryExpanded(targetId, true);
                    root.revealEntryById(targetId);
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            visible: root.totalCount > 0

            MaterialTextField {
                id: searchField

                Layout.fillWidth: true
                compact: true
                leadingIcon.name: "search"
                placeholderText: qsTr("Filter by variable name, value, or category...")
                trailingIcon.name: text !== "" ? "close" : ""
                onTextChanged: root.searchQuery = text
                onTrailingIconClicked: {
                    text             = "";
                    root.searchQuery = "";
                }
            }

            ConnectedButtonGroup {
                Layout.alignment: Qt.AlignVCenter
                currentIndex: root.statusFilterIndex
                model: root.statusFilterModel
                onClicked: index => root.statusFilterIndex = index
            }

            FloatingButton {
                Layout.alignment: Qt.AlignVCenter
                buttonEnabled: root.visibleEntryIds.length > 0
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: root.allVisibleExpanded ? "expand_less" : "expand_more"
                size: "small"
                tooltipText: root.allVisibleExpanded ? qsTr("Collapse all shown variables") : qsTr("Expand all shown variables")
                onClicked: root.toggleExpandAll()
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            text: qsTr("No environment variables yet. Pick a preset from the Hyprland wiki above or add a custom variable below.")
            visible: root.totalCount === 0
            wrapMode: Text.Wrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal
            visible: root.totalCount > 0 && root.visibleEntryIds.length === 0

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                text: qsTr("No environment variables match the current filter.")
                wrapMode: Text.Wrap
            }

            ExtendedFloatingButton {
                outlined: true
                text: qsTr("Clear filter")
                textColor: ColorsService.m3Colors.m3OnSurface
                onClicked: root.clearFilters()
            }
        }

        Repeater {
            id: entryRepeater

            model: root.visibleEntryIds
            delegate: EnvVarCard {
                id: entryDelegate

                Layout.fillWidth: true
                entryCount: root.totalCount
                entryOrderIndex: EnvService.entryIndex(entryDelegate.modelData)
                expanded: root.expandedEntryIds[entryDelegate.modelData] === true
                reorderAllowed: !root.filterActive
                onDeleted: entryId => root.setEntryExpanded(entryId, false)
                onDuplicated: newEntryId => {
                    root.setEntryExpanded(newEntryId, true);
                    root.revealEntryById(newEntryId);
                }
                onExpandToggled: root.toggleEntryExpanded(entryDelegate.modelData)
            }
        }
    }

    footer: [
        FloatingButton {
            buttonEnabled: root.canScroll && !root.atTop
            color: ColorsService.m3Colors.m3SurfaceContainerHigh
            disabledTooltipText: qsTr("Already at top")
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.name: "vertical_align_top"
            size: "small"
            tooltipPosition: Edges.Top
            tooltipText: qsTr("Scroll to top")
            onClicked: root.scrollToTop()
        },
        FloatingButton {
            buttonEnabled: root.canScroll && !root.atBottom
            color: ColorsService.m3Colors.m3SurfaceContainerHigh
            disabledTooltipText: qsTr("Already at bottom")
            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
            icon.name: "vertical_align_bottom"
            size: "small"
            tooltipPosition: Edges.Top
            tooltipText: qsTr("Scroll to bottom")
            onClicked: root.scrollToBottom()
        },
        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            elide: Text.ElideRight
            text: qsTr("Fix the marked variables to apply.")
            visible: EnvService.dirty && !EnvService.valid
        },
        Item {
            Layout.fillWidth: true
        },
        ExtendedFloatingButton {
            enabled: EnvService.dirty
            outlined: true
            text: qsTr("Revert")
            textColor: ColorsService.m3Colors.m3OnSurface
            onClicked: {
                EnvService.discardAll();
                root.pruneExpandedIds();
            }
        },
        ExtendedFloatingButton {
            enabled: EnvService.dirty && EnvService.valid
            text: qsTr("Apply")
            onClicked: EnvService.apply()
        },
        ExtendedFloatingButton {
            color: ColorsService.m3Colors.m3SecondaryContainer
            icon.name: "add"
            text: qsTr("Add variable")
            textColor: ColorsService.m3Colors.m3OnSecondaryContainer
            onClicked: {
                if (root.filterActive)
                    root.clearFilters();
                const createdId = EnvService.addCustomEntry();
                root.setEntryExpanded(createdId, true);
                root.revealEntryById(createdId);
            }
        }
    ]
}
