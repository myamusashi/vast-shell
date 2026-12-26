pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    signal   copied
    signal   failed(string reason)

    function copy(text: string): void {
        if (!text || text.length === 0)
            return;
        internal.queue.push(text);
        internal.startNext();
    }

    QtObject {
        id: internal

        property string activeText: ""
        property var    queue: []

        function        startNext(): void {
            if (wlCopy.running || queue.length === 0)
                return;
            activeText          = queue.shift();
            wlCopy.stdinEnabled = true;
            wlCopy.running      = true;
        }
    }

    Process {
        id: wlCopy

        command: ["wl-copy", "--type", "text/plain;charset=utf-8"]
        running: false
        stdinEnabled: false
        onStarted: {
            write(internal.activeText);
            stdinEnabled = false;
        }

        // qmllint disable
        onExited: (code, status) => {
            // qmllint enable
            internal.activeText = "";
            if (code === 0)
                root.copied();
            else
                root.failed(qsTr("wl-copy exited with code %1").arg(code));
            internal.startNext();
        }
    }
}
