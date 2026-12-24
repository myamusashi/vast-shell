pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States

Scope {
    id: root

    required property rect hole
    required property bool isFocusedMonitor
    required property int  minimumVolumeWidth
    required property real preferredCaptureHeight
    required property real preferredSessionHeight
    required property real preferredSessionWidth
    required property real preferredVolumeWidth

    readonly property rect captureBounds: Qt.rect(mainBounds.x, holeBottom - captureHeight, mainWidth, captureHeight)
    readonly property int  captureHeight: {
        const reservedHeight = Math.max(standaloneSideHeight, Math.ceil(hole.height * 0.4 * weatherReveal));
        return Math.round(reveal(captureProgress) * Math.min(hole.height - reservedHeight, Math.max(0, animatedCaptureHeight)));
    }
    readonly property bool captureOpened: isFocusedMonitor && GlobalStates.isRecordingPanelOpen
    readonly property real filletRadius: 40
    readonly property real holeBottom: hole.y + hole.height
    readonly property real holeRight: hole.x + hole.width
    readonly property rect mainBounds: Qt.rect(holeRight - mainWidth, holeBottom - mainHeight, mainWidth, mainHeight)
    readonly property int  mainHeight: captureHeight + weatherHeight
    readonly property int  mainWidth: {
        const sideWidth = weatherReveal > 0 ? sessionWidth + visibleVolumeMinimumWidth : 0;
        return Math.max(0, Math.min(hole.width - sideWidth, Math.round(animatedMainWidth)));
    }
    readonly property real sectionCenter: sidesAttachedToMain ? mainBounds.y + mainHeight / 2 : Math.min(hole.y + hole.height / 2, mainBounds.y - standaloneSideHeight / 2)
    readonly property rect sessionBounds: sideBounds(sideAttachment.x, sessionWidth, sessionHeight)
    readonly property int  sessionHeight: Math.round(Math.min(sideHeightLimit, preferredSessionHeight))
    readonly property bool sessionOpened: isFocusedMonitor && GlobalStates.isSessionOpen
    readonly property real sessionReveal: reveal(sessionProgress)
    readonly property int  sessionWidth: Math.round(Math.min(hole.width, preferredSessionWidth * sessionReveal))
    readonly property rect sideAttachment: sidesAttachedToMain ? mainBounds : Qt.rect(holeRight, hole.y, 1, hole.height - captureHeight)
    readonly property real sideHeightLimit: Math.max(0, hole.height - 2 * filletRadius)
    readonly property bool sidesAttachedToMain: weatherReveal > 0 && mainWidth > 0 && mainHeight > 0
    readonly property int  standaloneSideHeight: weatherReveal > 0 ? 0 : Math.max(sessionWidth > 0 ? sessionHeight : 0, volumeReveal > 0 ? volumeHeight : 0)
    readonly property int  visibleVolumeMinimumWidth: Math.round(Math.min(hole.width - sessionWidth, minimumVolumeWidth * volumeReveal))
    readonly property rect volumeBounds: sideBounds(sessionBounds.x, volumeWidth, volumeHeight)
    readonly property int  volumeHeight: Math.round(Math.min(sideHeightLimit, 280))
    readonly property bool volumeOpened: isFocusedMonitor && GlobalStates.isOSDVisible("volume")
    readonly property real volumeReveal: reveal(volumeProgress)
    readonly property int  volumeWidth: {
        const availableWidth = sessionBounds.x - hole.x - 24;
        return Math.max(visibleVolumeMinimumWidth, Math.min(availableWidth, Math.round(volumeReveal * animatedVolumeWidth)));
    }
    readonly property rect weatherBounds: Qt.rect(mainBounds.x, mainBounds.y, mainWidth, weatherHeight)
    readonly property int  weatherHeight: Math.round((hole.height - captureHeight) * weatherReveal)
    readonly property bool weatherOpened: isFocusedMonitor && GlobalStates.isWeatherPanelOpen
    readonly property real weatherReveal: reveal(weatherProgress)
    readonly property rect windowEdge: Qt.rect(holeRight, hole.y, 1, hole.height)

    property real          animatedCaptureHeight: preferredCaptureHeight
    property real          animatedMainWidth: {
        if (!weatherOpened && !captureOpened)
            return 0;
        const preferredWidth = weatherOpened ? Math.max(380, Math.min(520, hole.width * 0.28)) : Math.max(300, Math.min(380, hole.width * 0.24));
        return Math.round(Math.min(hole.width, preferredWidth));
    }
    property real          animatedVolumeWidth: preferredVolumeWidth
    property real          captureProgress: captureOpened ? 1 : 0
    property real          sessionProgress: sessionOpened ? 1 : 0
    property real          volumeProgress: volumeOpened ? 1 : 0
    property real          weatherProgress: weatherOpened ? 1 : 0

    function               reveal(progress: real): real {
        return Math.min(1, Math.max(0, progress));
    }

    function               sideBounds(right: real, sectionWidth: real, sectionHeight: real): rect {
        const top = Math.max(hole.y, Math.min(holeBottom - sectionHeight, Math.round(sectionCenter - sectionHeight / 2)));
        return Qt.rect(right - sectionWidth, top, sectionWidth, sectionHeight);
    }

    Behavior on animatedCaptureHeight {
        SpatialAnim {}
    }
    Behavior on animatedMainWidth {
        SpatialAnim {}
    }
    Behavior on animatedVolumeWidth {
        SpatialAnim {}
    }
    Behavior on captureProgress {
        SpatialAnim {}
    }
    Behavior on sessionProgress {
        SpatialAnim {}
    }
    Behavior on volumeProgress {
        SpatialAnim {}
    }
    Behavior on weatherProgress {
        SpatialAnim {}
    }
    component SpatialAnim: NAnim {
        duration: Appearance.animations.durations.expressiveDefaultSpatial
        easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
    }
}
