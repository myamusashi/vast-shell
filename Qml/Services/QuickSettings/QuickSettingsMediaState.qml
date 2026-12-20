pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.Utils
import qs.Services
import qs.Services.Theme

Scope {
    id: root

    required property bool   active

    readonly property string artworkSource: TrackArtService.cachedPath.startsWith("/") ? "file://" + TrackArtService.cachedPath : TrackArtService.cachedPath
    readonly property string elapsedTime: FormatTimeUtils.formatDuration(PlayersService.boundedPosition(PlayersService.active))
    readonly property string playbackTime: PlayersService.active?.lengthSupported && PlayersService.active.length > 0 ? qsTr("%1 / %2").arg(elapsedTime).arg(FormatTimeUtils.formatDuration(PlayersService.active.length)) : elapsedTime

    Timer {
        interval: 1000
        repeat: true
        running: root.active && (PlayersService.active?.isPlaying ?? false) && PlayersService.active.positionSupported
        triggeredOnStart: true
        onTriggered: PlayersService.active?.positionChanged()
    }
}
