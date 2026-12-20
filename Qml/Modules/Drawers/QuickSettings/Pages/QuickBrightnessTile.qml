pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Utils
import qs.Services
import qs.Services.QuickSettings

QuickTileCard {
    id: root

    glyph: IconMap.brightnessHigh
    statusText: BrightnessService.available ? qsTr("%1%").arg(BrightnessService.value) : qsTr("Unavailable")
    statusVisible: true
    text: qsTr("Brightness")
    valueText: BrightnessService.available ? statusText : "—"
    onHoveredChanged: {
        if (!hovered)
            wheelState.reset();
    }

    BrightnessWheelState {
        id: wheelState
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: BrightnessService.available
        onWheel: event => wheelState.adjust(event.angleDelta.y)
    }
}
