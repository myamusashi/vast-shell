pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.Core.Utils
import qs.Services
import qs.Services.Hyprland

Singleton {
    id: root

    readonly property bool   dirty: root.canonical(root.entries) !== root.storedCanonical
    readonly property bool   loaded: envFile.loaded
    readonly property var    problems: {
        const map              = {};
        const enabledKeyCounts = {};
        for (const entry of root.entries) {
            const key = typeof entry.key === "string" ? entry.key.trim() : "";
            if (entry.enabled !== false && key !== "")
                enabledKeyCounts[key] = (enabledKeyCounts[key] ?? 0) + 1;
        }
        for (const entry of root.entries)
            map[entry.id] = root.entryProblems(entry, enabledKeyCounts);
        return map;
    }
    readonly property string storedCanonical: root.canonical(root.stored)
    readonly property bool   valid: root.entries.every(entry => (root.problems[entry.id] ?? []).length === 0)
    readonly property var    warnings: {
        const map = {};
        for (const entry of root.entries)
            map[entry.id] = root.entryWarnings(entry);
        return map;
    }

    property var             entries: []
    property bool            initialLoadFinished: false
    property var             stored: []

    function                 addCustomEntry(): string {
        return root.addEntry("", "", false);
    }

    function                 addEntry(key: string, value: string, dbus: bool): string {
        const next    = root.entries.slice();
        const created = {
            dbus: dbus,
            enabled: true,
            id: root.newEntryId(),
            key: key,
            value: value
        };
        next.push(created);
        root.setEntries(next);
        return created.id;
    }

    function                 addPreset(presetKey: string): string {
        const preset = HyprlandEnvSchema.presetByKey(presetKey);
        if (!preset)
            return root.addEntry(presetKey, "", false);
        return root.addEntry(String(preset.key), String(preset.defaultValue ?? ""), preset.dbusRecommended === true);
    }

    function                 apply(): void {
        if (!root.initialLoadFinished || !root.valid)
            return;
        root.stored  = root.deepCopy(root.entries);
        adapter.envs = root.deepCopy(root.entries);
        envFile.writeAdapter();
    }

    function                 canonical(value: var): string {
        if (value === null || value === undefined)
            return "null";
        if (Array.isArray(value))
            return `[${value.map(item => root.canonical(item)).join(",")}]`;
        if (typeof value === "object") {
            const keys = Object.keys(value).sort();
            return `{${keys.map(key => `${JSON.stringify(key)}:${root.canonical(value[key])}`).join(",")}}`;
        }
        return JSON.stringify(value);
    }

    function                 deepCopy(value: var): var {
        return JSON.parse(JSON.stringify(value ?? []));
    }

    function                 deleteEntry(id: string): void {
        root.setEntries(root.entries.filter(entry => entry.id !== id));
    }

    function                 discardAll(): void {
        root.setEntries(root.deepCopy(root.stored));
    }

    function                 duplicateEntry(id: string): string {
        const index = root.entryIndex(id);
        if (index < 0)
            return "";
        const copy   = root.deepCopy(root.entries[index]);
        copy.id      = root.newEntryId();
        // Start disabled so duplicating an active variable does not immediately trip the duplicate check.
        copy.enabled = false;
        const next   = root.entries.slice();
        next.splice(index + 1, 0, copy);
        root.setEntries(next);
        return copy.id;
    }

    function                 entryById(id: string): var {
        const snapshot = root.entries;
        return snapshot.find(entry => entry.id === id) ?? null;
    }

    function                 entryIndex(id: string): int {
        const snapshot = root.entries;
        return snapshot.findIndex(entry => entry.id === id);
    }

    function                 entryProblems(entry: var, enabledKeyCounts: var): var {
        const found = [];
        const key   = typeof entry.key === "string" ? entry.key.trim() : "";
        const value = typeof entry.value === "string" ? entry.value : "";

        if (key === "")
            found.push(qsTr("Variable name is required."));
        else if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(key))
            found.push(qsTr("Name must start with a letter or underscore and contain only letters, digits, and underscores."));
        else if (entry.enabled !== false && (enabledKeyCounts[key] ?? 0) > 1)
            found.push(qsTr("This variable is enabled more than once; later entries overwrite earlier ones."));

        if (/\r|\n/.test(value))
            found.push(qsTr("Value cannot contain line breaks."));

        return found;
    }

    function                 entryWarnings(entry: var): var {
        const found  = [];
        const key    = typeof entry.key === "string" ? entry.key.trim() : "";
        const value  = typeof entry.value === "string" ? entry.value.trim() : "";
        const preset = HyprlandEnvSchema.presetByKey(key);

        if (value.length >= 2 && ((value.startsWith("\"") && value.endsWith("\"")) || (value.startsWith("'") && value.endsWith("'"))))
            found.push(qsTr("Hyprland reads values as raw strings; surrounding quotes are kept literally."));

        if (preset?.requiresRestart === true || key.startsWith("HYPRLAND_") || key.startsWith("AQ_"))
            found.push(qsTr("Read on compositor startup; restart Hyprland (or configure via UWSM) for changes to take effect."));

        if (preset?.discouraged === true)
            found.push(qsTr("Heavily discouraged by Hyprland; use for debugging only."));

        return found;
    }

    function                 findEntryByKey(key: string): var {
        const trimmed = key.trim();
        if (trimmed === "")
            return null;
        return root.entries.find(entry => String(entry.key ?? "").trim() === trimmed) ?? null;
    }

    function                 moveEntry(id: string, delta: int): void {
        const from = root.entryIndex(id);
        const to   = from + delta;
        if (from < 0 || to < 0 || to >= root.entries.length)
            return;
        const next  = root.entries.slice();
        const moved = next.splice(from, 1)[0];
        next.splice(to, 0, moved);
        root.setEntries(next);
    }

    function                 newEntryId(): string {
        return `e-${Date.now().toString(36)}-${Math.floor(Math.random() * 1679616).toString(36)}`;
    }

    function                 resetFromDisk(): void {
        const loaded             = root.sanitizeLoadedEntries(root.deepCopy(adapter.envs));
        root.initialLoadFinished = true;
        root.setEntries(loaded);
        root.stored = root.deepCopy(loaded);
    }

    function                 sanitizeLoadedEntries(rawEntries: var): var {
        if (!Array.isArray(rawEntries))
            return [];
        const sanitized = [];
        for (const item of rawEntries) {
            if (item === null || typeof item !== "object" || Array.isArray(item))
                continue;
            const id = typeof item.id === "string" && item.id !== "" ? item.id : root.newEntryId();
            sanitized.push({
                dbus: item.dbus === true,
                enabled: item.enabled !== false,
                id: id,
                key: typeof item.key === "string" ? item.key : "",
                value: item.value === null || item.value === undefined ? "" : String(item.value)
            });
        }
        return sanitized;
    }

    function                 setEntries(next: var): void {
        root.entries = root.deepCopy(next);
        adapter.envs = root.deepCopy(next);
    }

    function                 setEntryField(id: string, field: string, value: var): void {
        root.updateEntry(id, {
            [field]: value
        });
    }

    function                 updateEntry(id: string, update: var): void {
        const index = root.entryIndex(id);
        if (index < 0)
            return;
        const current = root.entries[index];
        let changed   = false;
        for (const key of Object.keys(update ?? {})) {
            if (current[key] !== update[key]) {
                changed = true;
                break;
            }
        }
        if (!changed)
            return;
        const next  = root.entries.slice();
        next[index] = Object.assign({}, current, update);
        root.setEntries(next);
    }

    FileView {
        id: envFile

        atomicWrites: true
        path: Paths.shellDir + "/env.json"
        watchChanges: false
        onLoaded: root.resetFromDisk()
        onLoadFailed: errorCode => {
            if (errorCode === FileViewError.FileNotFound)
                root.initialLoadFinished = true;
            else
                ToastService.show(qsTr("Failed to read environment variables: %1").arg(FileViewError.toString(errorCode)), qsTr("Hyprland"), "warning", 3000);
        }
        onSaveFailed: errorCode => ToastService.show(qsTr("Failed to save environment variables: %1").arg(FileViewError.toString(errorCode)), qsTr("Hyprland"), "warning", 3000)
        onSaved: {
            HyprlandSetupServices.reloadHyprland();
            ToastService.show(qsTr("Environment variables saved"), qsTr("Hyprland"), "dialog-information", 3000);
        }

        JsonAdapter {
            id: adapter

            property var envs: []
        }
    }
}
