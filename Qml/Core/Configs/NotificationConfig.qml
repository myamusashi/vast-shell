import QtQuick
import Quickshell.Io

JsonObject {
    property int maximumNotification: 100
    property int maximumNotificationAge: 604800000 // 7 days
    property int popupTimeout: 5000
}
