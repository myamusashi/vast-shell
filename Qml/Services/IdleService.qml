pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.Core.Configs

Singleton {
    id: root

    readonly property bool enabled: Configs.idle.enabled

    IpcHandler {

        function off(): void {
            Configs.idle.enabled = false;
        }

        function on(): void {
            Configs.idle.enabled = true;
        }

        function status(): bool {
            return Configs.idle.enabled;
        }

        target: "idle"
    }

    Instantiator {
        model: Configs.idle.timeouts
        delegate: IdleMonitor {
            required property var    modelData

            readonly property string onResume: modelData["on-resume"] ?? ""
            readonly property string onTimeout: modelData["on-timeout"] ?? ""
            readonly property int    timeoutMonitor: modelData.timeoutMonitor ?? 60

            property bool            fired: false

            enabled: Configs.idle.enabled
            respectInhibitors: true
            timeout: timeoutMonitor
            onIsIdleChanged: {
                if (isIdle && !fired) {
                    fired = true;
                    if (onTimeout)
                        Quickshell.execDetached({
                            command: ["sh", "-c", onTimeout]
                        });
                } else if (!isIdle && fired) {
                    fired = false;
                    if (onResume)
                        Quickshell.execDetached({
                            command: ["sh", "-c", onResume]
                        });
                }
            }
        }
    }
}
