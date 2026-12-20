pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Services

Scope {
    id: root

    property int wheelDelta: 0
    property int wheelTarget: 0

    function     adjust(angleDelta: int): void {
        root.wheelDelta += angleDelta;
        const steps = Math.trunc(root.wheelDelta / 120);
        root.wheelDelta %= 120;
        if (steps === 0)
            return;
        const brightness = wheelBurst.running ? root.wheelTarget : BrightnessService.value;
        root.wheelTarget = Math.max(0, Math.min(BrightnessService.maxValue, brightness + steps * 5));
        BrightnessService.setBrightnessPercent(root.wheelTarget);
        wheelBurst.restart();
    }

    function     reset(): void {
        root.wheelDelta = 0;
        wheelBurst.stop();
    }

    Connections {

        function onPrimaryIdChanged(): void {
            root.reset();
        }

        target: BrightnessService
    }

    Timer {
        id: wheelBurst

        // Hardware writes are asynchronous. Accumulate rapid wheel steps while they settle.
        interval: 1000
    }
}
