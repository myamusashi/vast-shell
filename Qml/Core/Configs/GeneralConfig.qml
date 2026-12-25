import QtQuick
import Quickshell.Io

JsonObject {
    property real               alpha: 1.0
    property Apps               apps: Apps {}
    property Battery            battery: Battery {}
    property int                chargingGlowSpread: 10
    property int                coverBlurRadius: 16
    property bool               enableOuterBorder: false
    property bool               followFocusMonitor: true
    property int                osdTimer: 1500
    property int                outerBorderSize: 10
    property ScreenBorderShadow screenBorderShadow: ScreenBorderShadow {}
    property bool               showHolidays: true
    property bool               transparent: false
    property string             trayIconStyle: "duotone"

    component Apps: JsonObject {
        property string fileExplorer: "pcmanfm-qt"
        property string imageViewer: "lximage-qt"
        property string terminal: "foot"
        property string videoViewer: "mpv"
    }
    component Battery: JsonObject {
        property int       criticalLevel: 3
        property list<var> warnLevels: [
            {
                level: 20,
                title: qsTr("Low battery"),
                message: qsTr("You might want to plug in a charger"),
                icon: "battery-020"
            },
            {
                level: 10,
                title: qsTr("Did you see the previous message?"),
                message: qsTr("You should probably plug in a charger <b>now</b>"),
                icon: "battery-010"
            },
            {
                level: 5,
                title: qsTr("Critical battery level"),
                message: qsTr("PLUG THE CHARGER RIGHT NOW!!"),
                icon: "battery-000"
            },
        ]
    }
    component ScreenBorderShadow: JsonObject {
        property int  blur: 12
        property bool enabled: true
        property real opacity: 0.7
        property real solidity: 0.0
    }
}
