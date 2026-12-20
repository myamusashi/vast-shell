pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Vast.Audio

import qs.Core.Configs

Singleton {
    id: root

    // Exposed so consumers (and our own signal handler) can observe a single
    // boolean even though the source of truth now lives on AudioProfilesWatcher.
    readonly property bool audioConnected: AudioProfilesWatcher.connected

    // Mirrors the AudioCardsModel backing object; values are AudioCard* instances.
    readonly property var  cards: AudioProfilesWatcher.cards

    // Pick the AudioCard that backs Pipewire's current default sink. Falls back
    // to the first card so the audio panel still has a profile to show
    // when the user hasn't selected anything yet.
    readonly property var  defaultSinkCard: {
        if (!cards)
            return null;
        const all = cards.count;
        if (all <= 0)
            return null;
        const sink = Pipewire.defaultAudioSink;
        if (sink) {
            for (let i = 0; i < all; i++) {
                const c = cards.card(i);
                if (c && c.deviceId === sink.id)
                    return c;
            }
        }
        return cards.card(0);
    }

    function               getIcon(node) {
        return node.isSink ? getSinkIcon(node) : getSourceIcon(node);
    }

    function               getSinkIcon(node) {
        if (node.audio.muted)
            return "volume_off";
        if (node.audio.volume > 0.5)
            return "volume_up";
        if (node.audio.volume > 0.01)
            return "volume_down";
        return "volume_mute";
    }

    function               getSourceIcon(node) {
        return node.audio.muted ? "mic_off" : "mic";
    }

    function               nodeDisplayName(node): string {
        if (!node)
            return "";
        if (node.isStream) {
            const props     = node.properties ?? {};
            const appName   = props["application.name"] || props["application.id"] || "";
            const mediaName = props["media.name"] || node.description || node.nickname || node.name || "";
            if (appName && mediaName && !mediaName.toLowerCase().includes(appName.toLowerCase()))
                return `${appName} — ${mediaName}`;
            return appName || mediaName;
        }
        return node.description || node.nickname || node.name || "";
    }

    function               selectCardProfile(card: AudioCard, profile: var): void {
        if (!card || !profile || profile.available !== "yes")
            return;

        AudioProfilesWatcher.setProfile(card.deviceId, profile.index);

        if (card.name) {
            const profiles             = Object.assign({}, Configs.audio.sinkProfiles || {});
            profiles[card.name]        = profile.index;
            Configs.audio.sinkProfiles = profiles;
        }
    }

    function               toggleMute(node) {
        node.audio.muted = !node.audio.muted;
    }

    function               wheelAction(event, node) {
        const delta       = event.angleDelta.y < 0 ? -0.01 : 0.01;
        node.audio.volume = Math.max(0.0, Math.min(1.3, node.audio.volume + delta));
    }

    AudioRestoreController {
        audioConnected: root.audioConnected
        cards: root.cards
    }

    IpcHandler {

        function deviceList(): string {
            const m = AudioDevicesWatcher.devices;
            const r = [];
            for (let i = 0; i < m.count; i++) {
                const d = m.get(i);
                r.push({
                    id: d.id,
                    name: d.name,
                    description: d.description,
                    mediaClass: d.mediaClass,
                    state: d.state,
                    isMonitor: d.isMonitor,
                    monitorOf: d.monitorOf
                });
            }
            return JSON.stringify(r);
        }

        function deviceSet(name: string): void {
            AudioDevicesWatcher.setDefaultSink(name);
        }

        function profileList(): string {
            const card = root.defaultSinkCard;
            if (!card)
                return JSON.stringify({
                    deviceId: 0,
                    deviceName: "",
                    activeIndex: -1,
                    profiles: []
                });

            const m     = card.profiles;
            const count = m.count;
            const r     = {
                deviceId: card.deviceId,
                deviceName: card.name,
                activeIndex: card.activeIndex,
                profiles: []
            };
            for (let i = 0; i < count; i++) {
                const p = m.get(i);
                r.profiles.push({
                    index: p.index,
                    name: p.name,
                    description: p.description,
                    available: p.available,
                    readable: p.readable
                });
            }
            return JSON.stringify(r);
        }

        function profileSet(name: string): void {
            const card = root.defaultSinkCard;
            if (!card)
                return;

            const match = card.profiles.find(p => p.name === name);
            if (!match)
                return;

            AudioProfilesWatcher.setProfile(card.deviceId, match.index);
        }

        target: "audio"
    }
}
