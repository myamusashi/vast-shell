pragma ComponentBehavior: Bound

import QtQuick
import Vast.Lyrics

import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

LyricsCanvas {
    id: root

    active: visible
    onActiveChanged: LyricsService.setPositionConsumerActive(root, root.active)
    activeColor: ColorsService.m3Colors.m3Primary
    activeFontSize: Appearance.fonts.size.large
    currentLineIndex: LyricsService.currentLineIndex
    font.family: Fonts.sans
    horizontalAlignment: Text.AlignLeft
    inactiveColor: ColorsService.m3Colors.m3Secondary
    inactiveFontSize: Appearance.fonts.size.normal
    lines: LyricsService.lines
    positionMs: LyricsService.positionMs
    raised: true
    spacing: Appearance.spacing.larger
    styleColor: Qt.alpha(ColorsService.m3Colors.m3Scrim, 0.5)
    synced: LyricsService.synced
    Component.onCompleted: LyricsService.setPositionConsumerActive(root, root.active)
    Component.onDestruction: LyricsService.setPositionConsumerActive(root, false)
}
