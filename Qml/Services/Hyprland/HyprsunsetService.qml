pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int defaultTemperature: 3000
    readonly property int maxTemperature: 10000
    readonly property int minTemperature: 1000
    readonly property int temperatureStep: 100

    property int          appliedTemperature: -1
    property bool         isNightModeOn: false
    property bool         restartPending: false
    property int          temperature: defaultTemperature
    property bool         temperatureUpdatePending: false

    function              applyTemperatureNow(): void {
        if (!root.isNightModeOn || root.temperature === root.appliedTemperature)
            return;
        if (killHyprsunset.running) {
            root.restartPending = true;
            return;
        }
        if (setTemperatureProcess.running) {
            root.temperatureUpdatePending = true;
            return;
        }
        setTemperatureProcess.targetTemperature = root.temperature;
        setTemperatureProcess.command           = ["hyprctl", "hyprsunset", "temperature", String(root.temperature)];
        setTemperatureProcess.running           = true;
    }

    function              down(): void {
        root.isNightModeOn            = false;
        root.restartPending           = false;
        root.temperatureUpdatePending = false;
        root.appliedTemperature       = -1;
        applyTemperatureTimer.stop();
        if (hyprsunset.running)
            hyprsunset.running = false;
        killHyprsunset.running = true;
    }

    function              setTemperature(value: int): void {
        const clamped = Math.max(root.minTemperature, Math.min(root.maxTemperature, Math.round(value)));
        if (clamped === root.temperature)
            return;
        root.temperature = clamped;
        if (root.isNightModeOn)
            applyTemperatureTimer.restart();
    }

    function              startHyprsunset(): void {
        root.temperatureUpdatePending = false;
        root.appliedTemperature       = root.temperature;
        hyprsunset.command            = ["hyprsunset", "-t", String(root.temperature)];
        hyprsunset.running            = true;
    }

    function              up(): void {
        root.isNightModeOn = true;
        applyTemperatureTimer.stop();
        if (killHyprsunset.running) {
            root.restartPending = true;
            return;
        }
        if (hyprsunset.running) {
            root.applyTemperatureNow();
            return;
        }
        root.startHyprsunset();
    }

    Timer {
        id: applyTemperatureTimer

        interval: 40
        repeat: false
        onTriggered: root.applyTemperatureNow()
    }

    Process {
        id: hyprsunset

        command: ["hyprsunset", "-t", String(root.defaultTemperature)]
        onExited: { // qmllint disable signal-handler-parameters
            if (root.restartPending && root.isNightModeOn) {
                if (killHyprsunset.running)
                    return;
                root.restartPending = false;
                root.startHyprsunset();
                return;
            }
            if (root.isNightModeOn) {
                root.isNightModeOn            = false;
                root.appliedTemperature       = -1;
                root.temperatureUpdatePending = false;
            }
        }
    }

    Process {
        id: setTemperatureProcess

        property int targetTemperature: root.defaultTemperature

        command: ["hyprctl", "hyprsunset", "temperature", String(root.defaultTemperature)]
        onExited: code => { // qmllint disable signal-handler-parameters
            if (!root.isNightModeOn)
                return;
            if (code === 0) {
                root.appliedTemperature = setTemperatureProcess.targetTemperature;
                if (root.temperatureUpdatePending || root.temperature !== root.appliedTemperature) {
                    root.temperatureUpdatePending = false;
                    root.applyTemperatureNow();
                }
                return;
            }
            if (hyprsunset.running) {
                root.restartPending = true;
                hyprsunset.running  = false;
            }
        }
    }

    Process {
        id: killHyprsunset

        command: ["sh", "-c", "pkill -x hyprsunset 2>/dev/null || kill $(pgrep hyprsunset) 2>/dev/null || true"]
        onExited: { // qmllint disable signal-handler-parameters
            if (root.restartPending && root.isNightModeOn && !hyprsunset.running) {
                root.restartPending = false;
                root.startHyprsunset();
            }
        }
    }
}
