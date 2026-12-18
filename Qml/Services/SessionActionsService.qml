pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    function executeAction(action: string): void {
        const commands = {
            "shutdown": ["shutdown", "now"],
            "reboot": ["systemctl", "reboot"],
            "suspend": ["systemctl", "suspend"],
            "logout": ["hyprctl", "dispatch", "hl.dsp.exit()"],
            "lockscreen": ["vastctl", "lock", "lock"]
        };
        const command  = commands[action];
        if (command)
            Quickshell.execDetached({
                command: command
            });
    }
}
