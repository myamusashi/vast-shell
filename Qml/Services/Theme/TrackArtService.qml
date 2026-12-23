pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Vast.Color

import qs.Core.Configs
import qs.Services
import qs.Services.Theme

Singleton {
    id: root

    readonly property var fallbackColors: ({
            primary: ColorsService.m3Colors.m3Primary,
            onPrimary: ColorsService.m3Colors.m3OnPrimary,
            primaryContainer: ColorsService.m3Colors.m3PrimaryContainer,
            onPrimaryContainer: ColorsService.m3Colors.m3OnPrimaryContainer,
            secondary: ColorsService.m3Colors.m3Secondary,
            onSecondary: ColorsService.m3Colors.m3OnSecondary,
            tertiary: ColorsService.m3Colors.m3Tertiary,
            onTertiary: ColorsService.m3Colors.m3OnTertiary,
            surface: ColorsService.m3Colors.m3SurfaceContainerHighest,
            surfaceVariant: ColorsService.m3Colors.m3SurfaceVariant,
            onSurface: ColorsService.m3Colors.m3OnSurface,
            onSurfaceVariant: ColorsService.m3Colors.m3OnSurfaceVariant,
            outline: ColorsService.m3Colors.m3Outline
        })

    property string       cachedPath: ""
    property var          colors: fallbackColors

    function              refresh() {
        const url       = String(PlayersService.active?.trackArtUrl ?? "");
        root.cachedPath = "";
        if (url.startsWith("http"))
            downloader.download(url);
        else
            root.cachedPath = url;
    }

    Component.onCompleted: root.refresh()
    onCachedPathChanged: root.colors = root.fallbackColors

    Process {
        id: downloader

        property string targetPath: ""

        function        download(url) {
            const hash = Qt.md5(url);
            targetPath = `/tmp/qs_art_${hash}.jpg`;
            exec(["curl", "-sLz", targetPath, "-o", targetPath, url]);
        }

        onExited: function (exitCode, exitStatus) { // qmllint disable
            if (exitStatus === 0 && exitCode === 0 && targetPath === `/tmp/qs_art_${Qt.md5(PlayersService.active?.trackArtUrl ?? "")}.jpg`)
                root.cachedPath = targetPath;
        }
    }

    ColorMaterial {
        darkMode: ColorsService.isDarkMode
        scheme: ColorsService.schemeEnum(Configs.colors.scheme)
        source: root.cachedPath
        tintedSurfaces: Configs.colors.tintedSurfaces
        onColorsChanged: {
            if (ready)
                root.colors = colors;
        }
    }

    Connections {

        function onIndexChanged() {
            root.refresh();
        }

        target: PlayersService
    }

    Connections {

        function onPostTrackChanged() {
            root.refresh();
        }

        function onTrackArtUrlChanged() {
            root.refresh();
        }

        function onTrackChanged() {
            root.refresh();
        }

        target: PlayersService.active
    }
}
