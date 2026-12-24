pragma Singleton

import QtQuick
import Quickshell
import Vast.Color
import Vast.ImageCache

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

    function              activeArtUrl(): string {
        const player = PlayersService.active;
        if (!player)
            return "";
        return String(player.trackArtUrl || player.metadata["mpris:artUrl"] || "");
    }

    function              activeTrackKey(): string {
        const player = PlayersService.active;
        if (!player)
            return "";
        const title  = String(player.trackTitle ?? "").trim();
        const artist = String(player.trackArtist ?? "").trim();
        const album  = String(player.trackAlbum ?? "").trim();
        if (title === "" && artist === "" && album === "")
            return "";
        return `${title}\0${artist}\0${album}`;
    }

    function              refresh(): void {
        const url      = root.activeArtUrl();
        const trackKey = root.activeTrackKey();
        if (url === "" && trackKey === "") {
            root.cachedPath = "";
            return;
        }
        root.cachedPath = ImageCache.resolvePersistentSource(url, trackKey);
    }

    Component.onCompleted: root.refresh()
    onCachedPathChanged: {
        if (root.cachedPath === "")
            root.colors = root.fallbackColors;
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
        onErrorChanged: {
            if (error !== "")
                root.colors = root.fallbackColors;
        }
    }

    Connections {

        function onPersistentSourceReady(source: string, fallbackKey: string, fileUrl: string): void {
            if (fileUrl === "")
                return;
            const currentUrl = root.activeArtUrl();
            const currentKey = root.activeTrackKey();
            if ((source !== "" && source === currentUrl) || (fallbackKey !== "" && fallbackKey === currentKey))
                root.cachedPath = fileUrl;
        }

        target: ImageCache
    }

    Connections {

        function onActiveChanged(): void {
            root.refresh();
        }

        function onIndexChanged(): void {
            root.refresh();
        }

        target: PlayersService
    }

    Connections {

        function onMetadataChanged(): void {
            root.refresh();
        }

        function onPostTrackChanged(): void {
            root.refresh();
        }

        function onReady(): void {
            root.refresh();
        }

        function onTrackAlbumChanged(): void {
            root.refresh();
        }

        function onTrackArtistChanged(): void {
            root.refresh();
        }

        function onTrackArtUrlChanged(): void {
            root.refresh();
        }

        function onTrackChanged(): void {
            root.refresh();
        }

        function onTrackTitleChanged(): void {
            root.refresh();
        }

        target: PlayersService.active
    }
}
