import QtQuick
import Quickshell.Io

JsonObject {
    property string       audioCodec: ""
    property bool         lowPower: false
    property int          maxFps: 60
    property list<string> ocrLanguages: ["eng"]
    property string       quality: "very_high"
    property bool         showCursor: true
    property string       videoCodec: ""
}
