import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

ShellRoot {
    property string shellName: "quickshell"

    PanelWindow {
        property string panelLabel: "panel"

        anchors {
            top: true
            left: true
            right: true
        }
    }

    FloatingWindow {
        property string floatingLabel: "floating"
    }

    PopupWindow {
        property string popupLabel: "popup"
    }

    Scope {
        property bool visible: true
    }

    LazyLoader {
        active: true
    }

    Variants {
        model: 3
    }

    IpcHandler {
        target: "root"

        function onActivated(): void {
            console.log("activated");
        }
    }

    Process {
        command: ["echo", "hello"]
        running: false
    }

    SystemClock {
        precision: SystemClock.Seconds
        enabled: true
    }
}