pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    function sendNotification(summary, body, urgency, icon, app, actions) {
        const args = ["notify-send", "-a", app || "screengrab"];
        if (urgency && urgency !== "normal")
            args.push("-u", urgency);
        if (icon)
            args.push("-i", icon);
        const hasActions = actions && actions.length > 0;
        if (hasActions) {
            args.push("--wait");
            for (let i = 0; i < actions.length; i++)
                args.push("--action=" + actions[i].id + "=" + actions[i].label);
        }
        args.push(summary, body);
        if (!hasActions) {
            Quickshell.execDetached({
                command: args
            });
            return;
        }

        const dirPath = body.substring(0, Math.max(body.lastIndexOf("/"), 0)) || "/";
        actionProcessComponent.createObject(root, {
            command: args,
            directoryPath: dirPath,
            filePath: body,
            running: true
        });
    }

    Component {
        id: actionProcessComponent

        Process {
            id: actionProcess

            property string directoryPath: ""
            property bool   exited: false
            property string filePath: ""
            property bool   streamFinished: false

            function        cleanupIfDone() {
                if (exited && streamFinished)
                    actionProcess.destroy();
            }

            stdout: StdioCollector {
                onStreamFinished: {
                    const action = text.trim();
                    const target = action === "folder" ? actionProcess.directoryPath : actionProcess.filePath;
                    if ((action === "open" || action === "folder" || action === "default") && target)
                        Quickshell.execDetached({
                            command: ["xdg-open", target]
                        });
                    actionProcess.streamFinished = true;
                    actionProcess.cleanupIfDone();
                }
            }

            // qmllint disable
            onExited: (code, status) => {
                // qmllint enable
                actionProcess.exited = true;
                actionProcess.cleanupIfDone();
            }
        }
    }
}
