pragma Singleton

import QtQuick
import Quickshell

import qs.Modules.Drawers.CaptureScreen
import qs.Services.Capture

Singleton {
    id: root

    property var recordOptions: ScriptModel {
        values: {
            let options = [
                {
                    "id": "record-portal",
                    "name": qsTr("Portal"),
                    "icon": "desktop_windows",
                    "action": () => {
                        if (ScreenRecorderService.isRecording)
                            ScreenRecorderService.stopRecording();
                        else
                            ScreenRecorderService.startRecording("");
                    }
                },
                {
                    "id": "record-selection",
                    "name": qsTr("Selection"),
                    "icon": "select",
                    "action": () => {
                        if (ScreenRecorderService.isRecording)
                            ScreenRecorderService.stopRecording();
                        else
                            select.open();
                    }
                }
            ];

            return options;
        }
    }
    property var screenshotOptions: ScriptModel {
        values: {
            let options = [
                {
                    "id": "all-monitors",
                    "name": qsTr("All monitors"),
                    "icon": "split_scene_right",
                    "action": () => ScreenshotService.screenshotAllOutputs("save+copy")
                },
                {
                    "id": "window",
                    "name": qsTr("Window"),
                    "icon": "select_window_2",
                    "action": () => ScreenshotService.screenshotWindow("save+copy")
                },
                {
                    "id": "selection",
                    "name": qsTr("Selection"),
                    "icon": "select",
                    "action": () => ScreenshotService.screenshotSelection("save+copy")
                },
                {
                    "id": "color-picker",
                    "name": qsTr("Color picker"),
                    "icon": "colorize",
                    "action": () => ColorPickerService.open("")
                }
            ];

            Quickshell.screens.forEach(screen => {
                options.push({
                    "id": `output-${screen.name}`,
                    "name": screen.name,
                    "icon": "monitor",
                    "action": () => ScreenshotService.screenshotOutput(screen.name, "save+copy")
                });
            });

            return options;
        }
    }

    function     openRegionSelector(): void {
        if (!ScreenRecorderService.isRecording)
            select.open();
    }

    function     startRecording(): void {
        ScreenRecorderService.startRecording("");
    }

    function     stopRecording(): void {
        ScreenRecorderService.stopRecording();
    }

    ScreenRegionSelector {
        id: select

        onCancelled: {}
        onGeometrySelected: geo => ScreenRecorderService.recordSelection(geo)
    }
}
