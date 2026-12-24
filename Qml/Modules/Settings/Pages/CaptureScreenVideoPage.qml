pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Vast.Capture

import qs.Core.Configs
import qs.Core.Utils // qmllint disable unused-imports
import qs.Components.Base
import qs.Components.Button
import qs.Services.Capture
import qs.Services.Notifications
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: root

    function activeOcrLanguageList(): var {
        const raw = Configs.captureScreenVideo.ocrLanguages;
        return raw && raw.length > 0 ? Array.from(raw) : ["eng"];
    }

    function isOcrLanguageEnabled(code: string): bool {
        return activeOcrLanguageList().indexOf(code) >= 0;
    }

    function removeOcrLanguage(code: string): void {
        if (!OcrLanguageManager.removeLanguage(code))
            return;
        let next = activeOcrLanguageList().filter(entry => entry !== code);
        if (next.length === 0) {
            const installed = OcrLanguageManager.installedLanguages;
            next            = installed.length > 0 ? [installed[0]] : ["eng"];
        }
        Configs.captureScreenVideo.ocrLanguages = next;
    }

    function toggleOcrLanguage(code: string, enabled: bool): void {
        let next = activeOcrLanguageList();
        if (enabled) {
            if (next.indexOf(code) < 0)
                next.push(code);
        } else {
            if (next.length <= 1) {
                ToastService.show(qsTr("At least one OCR language must remain enabled."), qsTr("OCR"), "dialog-warning", 2500);
                return;
            }
            next = next.filter(entry => entry !== code);
        }
        Configs.captureScreenVideo.ocrLanguages = next;
    }

    pageTitle: qsTr("Screen Recorder")

    SettingsCard {
        title: qsTr("Recording")

        GridLayout {
            columns: 2

            SettingRow {
                description: qsTr("Target frames per second for screen recordings.")
                label: qsTr("Frame Rate")

                SplitButton {
                    readonly property int selectedIndex: model.findIndex(entry => entry.value === Configs.captureScreenVideo.maxFps)

                    currentIndex: selectedIndex
                    icon.name: "autofps_select"
                    model: [
                        {
                            display: "30 FPS",
                            value: 30
                        },
                        {
                            display: "60 FPS",
                            value: 60
                        },
                        {
                            display: "120 FPS",
                            value: 120
                        }
                    ]
                    text: model[selectedIndex]?.display ?? ""
                    textRole: "display"
                    onMenuItemActivated: index => {
                        Configs.captureScreenVideo.maxFps = model[index].value;
                        ScreenRecorderService.maxFps      = model[index].value;
                    }
                }
            }

            SettingRow {
                description: qsTr("Encoding quality preset for recordings. Higher presets increase sharpness and file size.")
                label: qsTr("Quality")

                SplitButton {
                    readonly property int selectedIndex: model.findIndex(entry => entry.value === Configs.captureScreenVideo.quality)

                    currentIndex: selectedIndex
                    icon.name: "shutter_speed"
                    model: [
                        {
                            display: qsTr("Medium"),
                            value: "medium"
                        },
                        {
                            display: qsTr("High"),
                            value: "high"
                        },
                        {
                            display: qsTr("Very High"),
                            value: "very_high"
                        },
                        {
                            display: qsTr("Ultra"),
                            value: "ultra"
                        }
                    ]
                    text: model[selectedIndex]?.display ?? ""
                    textRole: "display"
                    onMenuItemActivated: index => {
                        Configs.captureScreenVideo.quality = model[index].value;
                        ScreenRecorderService.quality      = model[index].value;
                    }
                }
            }

            SettingRow {
                description: qsTr("Encoder for the video stream.")
                label: qsTr("Video Codec")

                SplitButton {
                    readonly property int selectedIndex: model.findIndex(entry => entry.value === Configs.captureScreenVideo.videoCodec)

                    currentIndex: selectedIndex
                    icon.name: "hd"
                    model: [
                        {
                            display: "Auto",
                            value: ""
                        },
                        {
                            display: "H.264",
                            value: "h264"
                        },
                        {
                            display: "HEVC",
                            value: "hevc"
                        },
                        {
                            display: "VP8",
                            value: "vp8"
                        },
                        {
                            display: "VP9",
                            value: "vp9"
                        },
                        {
                            display: "AV1",
                            value: "av1"
                        }
                    ]
                    text: model[selectedIndex]?.display ?? ""
                    textRole: "display"
                    onMenuItemActivated: index => {
                        Configs.captureScreenVideo.videoCodec = model[index].value;
                        ScreenRecorderService.videoCodec      = model[index].value;
                    }
                }
            }

            SettingRow {
                description: qsTr("Encoder for the audio stream.")
                label: qsTr("Audio Codec")

                SplitButton {
                    readonly property int selectedIndex: model.findIndex(entry => entry.value === Configs.captureScreenVideo.audioCodec)

                    currentIndex: selectedIndex
                    icon.name: "hd"
                    model: [
                        {
                            display: "Auto",
                            value: ""
                        },
                        {
                            display: "AAC",
                            value: "aac"
                        },
                        {
                            display: "MP3",
                            value: "mp3"
                        },
                        {
                            display: "Opus",
                            value: "opus"
                        }
                    ]
                    text: model[selectedIndex]?.display ?? ""
                    textRole: "display"
                    onMenuItemActivated: index => {
                        Configs.captureScreenVideo.audioCodec = model[index].value;
                        ScreenRecorderService.audioCodec      = model[index].value;
                    }
                }
            }
        }

        SettingRow {
            description: qsTr("Include the mouse cursor in the recording.")
            label: qsTr("Show Cursor")

            StyledSwitch {
                checked: Configs.captureScreenVideo.showCursor
                onCheckedChanged: {
                    Configs.captureScreenVideo.showCursor = checked;
                    ScreenRecorderService.showCursor      = checked;
                }
            }
        }

        SettingRow {
            description: qsTr("Allow the GPU to enter a lower power state while recording (AMD only).")
            label: qsTr("Low Power Mode")

            StyledSwitch {
                checked: Configs.captureScreenVideo.lowPower
                onCheckedChanged: {
                    Configs.captureScreenVideo.lowPower = checked;
                    ScreenRecorderService.lowPower      = checked;
                }
            }
        }
    }

    SettingsCard {
        searchKeywords: ["ocr", "text", "tesseract", "language", "screenshot"]
        title: qsTr("OCR (Text Recognition)")

        Connections {

            function onDownloadFailed(code: string, reason: string): void {
                ToastService.show(qsTr("Failed to download %1: %2").arg(code).arg(reason), qsTr("OCR"), "dialog-error", 4000);
            }

            function onDownloadFinished(code: string): void {
                ToastService.show(qsTr("Installed OCR language pack: %1").arg(code), qsTr("OCR"), "dialog-information", 2500);
            }

            target: OcrLanguageManager
        }

        SettingRow {
            description: qsTr("Active: %1 • Downloaded packs are stored in %2").arg(root.activeOcrLanguageList().join(" + ")).arg(OcrLanguageManager.userTessdataDir)
            label: qsTr("Recognition Languages")

            FloatingButton {
                color: "transparent"
                elevated: false
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "refresh"
                size: "compact"
                tooltipText: qsTr("Rescan installed languages")
                onClicked: OcrLanguageManager.refresh()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Repeater {
                model: OcrLanguageManager.languages
                delegate: SettingRow {
                    id: languageRow

                    required property var    modelData

                    readonly property bool   downloading: Boolean(modelData.downloading)
                    readonly property bool   installed: Boolean(modelData.installed)
                    readonly property string languageCode: String(modelData.code)
                    readonly property bool   removable: Boolean(modelData.removable)

                    description: {
                        if (downloading) {
                            const percent = Math.round(Number(modelData.progress || 0) * 100);
                            return percent > 0 ? qsTr("Downloading… %1%").arg(percent) : qsTr("Downloading…");
                        }
                        if (modelData.bundled)
                            return qsTr("%1 • Bundled").arg(languageCode);
                        if (installed)
                            return qsTr("%1 • Downloaded").arg(languageCode);
                        return qsTr("%1 • Not installed").arg(languageCode);
                    }
                    label: String(modelData.name)

                    FloatingButton {
                        color: "transparent"
                        elevated: false
                        icon.color: ColorsService.m3Colors.m3Error
                        icon.name: "delete"
                        size: "compact"
                        tooltipText: qsTr("Remove downloaded language pack")
                        visible: languageRow.removable && !languageRow.downloading
                        onClicked: root.removeOcrLanguage(languageRow.languageCode)
                    }

                    FloatingButton {
                        color: "transparent"
                        elevated: false
                        icon.color: ColorsService.m3Colors.m3Error
                        icon.name: "close"
                        size: "compact"
                        tooltipText: qsTr("Cancel download")
                        visible: languageRow.downloading
                        onClicked: OcrLanguageManager.cancelDownload(languageRow.languageCode)
                    }

                    FloatingButton {
                        color: "transparent"
                        elevated: false
                        icon.color: ColorsService.m3Colors.m3Primary
                        icon.name: "download"
                        size: "compact"
                        tooltipText: qsTr("Download language pack")
                        visible: !languageRow.installed && !languageRow.downloading
                        onClicked: OcrLanguageManager.downloadLanguage(languageRow.languageCode)
                    }

                    StyledSwitch {
                        checked: root.isOcrLanguageEnabled(languageRow.languageCode)
                        enabled: !checked || root.activeOcrLanguageList().length > 1
                        visible: languageRow.installed
                        onToggled: root.toggleOcrLanguage(languageRow.languageCode, checked)
                    }
                }
            }
        }
    }
}
