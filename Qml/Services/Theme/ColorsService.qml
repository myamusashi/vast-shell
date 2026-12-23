pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Vast.Color

import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Theme
import qs.Services.Wallpaper

Singleton {
    id: root

    readonly property alias                  animatedMaterialColors: paletteAnimator.currentPalette
    readonly property string                 configuredMode: {
        const mode = Configs.colors.colorMode;
        if (mode === "dark" || mode === "light" || mode === "auto")
            return mode;
        return Configs.colors.isDarkMode ? "dark" : "light";
    }
    readonly property bool                   hasOverridePalette: overridePalette !== null && overridePalette !== undefined && Object.keys(overridePalette).length > 0
    readonly property bool                   isDarkMode: configuredMode === "auto" ? materialColor.resolvedDarkMode : configuredMode === "dark"
    readonly property var                    m3Colors: hasOverridePalette ? overrideColors : (Configs.colors.useStaticColors ? staticColors : materialColors)
    readonly property GeneratedTemplateColors m3GeneratedColors: GeneratedTemplateColors {
        isDarkMode: root.isDarkMode
        materialTemplateColors: root.materialTemplateColors
    }
    readonly property MaterialTemplateColors materialColors: MaterialTemplateColors {
        source: root.animatedMaterialColors
    }
    readonly property var                    materialPaletteSource: materialColor.ready ? materialColor.colors : lastValidPalette
    readonly property bool                   materialReady: materialColor.ready
    readonly property var                    materialTemplateColors: animatedMaterialColors
    readonly property MaterialTemplateColors overrideColors: MaterialTemplateColors {
        source: root.overridePalette
    }
    readonly property MaterialTemplateColors staticColors: MaterialTemplateColors {
        source: root.staticTemplateColors
    }
    readonly property var                    staticTemplateColors: {
        const raw = staticColorFile.text();
        if (!raw || raw.trim() === "")
            return {};
        try {
            return JSON.parse(raw);
        } catch (error) {
            return {};
        }
    }
    readonly property string                 staticWallpaperSource: {
        const wp = GlobalStates.previewWallpaper !== "" ? GlobalStates.previewWallpaper : Paths.currentWallpaper;
        if (!wp || MediaKindUtils.isVideo(wp))
            return "";
        return wp;
    }
    readonly property string                 videoWallpaperThumbnail: {
        const wp = GlobalStates.previewWallpaper !== "" ? GlobalStates.previewWallpaper : Paths.currentWallpaper;
        if (!MediaKindUtils.isVideo(wp))
            return "";
        return `${MediaKindUtils.videoThumbnailPathFor(wp)}?v=${WallpaperService.thumbnailVersion}`;
    }
    readonly property string                 wallpaperSource: staticWallpaperSource !== "" ? staticWallpaperSource : videoWallpaperThumbnail

    property var                             lastValidPalette: ({})
    property var                             overridePalette: ({})

    function                                 clamp01(x) {
        return Math.min(1, Math.max(0, x));
    }

    function                                 modeEnum(name) {
        switch (name) {
        case "light":
            return ColorMaterial.Light;
        case "auto":
            return ColorMaterial.Auto;
        default:
            return ColorMaterial.Dark;
        }
    }

    function                                 overlayColor(baseColor, targetColor, overlayOpacity) {
        if (overlayOpacity <= 0)
            // Impossible to influence the base
            return Qt.rgba(0, 0, 0, 0);

        let invA = 1.0 - overlayOpacity;

        let r    = (targetColor.r - baseColor.r * invA) / overlayOpacity;
        let g    = (targetColor.g - baseColor.g * invA) / overlayOpacity;
        let b    = (targetColor.b - baseColor.b * invA) / overlayOpacity;

        return Qt.rgba(clamp01(r), clamp01(g), clamp01(b), 1.0);
    }

    function                                 schemeEnum(name) {
        switch (name) {
        case "vibrant":
            return ColorMaterial.Vibrant;
        case "expressive":
            return ColorMaterial.Expressive;
        case "monochrome":
            return ColorMaterial.Monochrome;
        case "rainbow":
            return ColorMaterial.Rainbow;
        case "fruit-salad":
            return ColorMaterial.FruitSalad;
        case "neutral":
            return ColorMaterial.Neutral;
        case "fidelity":
            return ColorMaterial.Fidelity;
        case "content":
            return ColorMaterial.Content;
        default:
            return ColorMaterial.TonalSpot;
        }
    }

    Component.onCompleted: {
        if (materialPaletteSource && Object.keys(materialPaletteSource).length > 0)
            paletteAnimator.transitionTo(materialPaletteSource);
    }
    onMaterialPaletteSourceChanged: {
        if (!materialPaletteSource || Object.keys(materialPaletteSource).length === 0)
            return;
        lastValidPalette = materialPaletteSource;
        paletteAnimator.transitionTo(materialPaletteSource);
    }

    FileView {
        id: staticColorFile

        path: Configs.colors.staticColorsPath
        watchChanges: true
        onFileChanged: reload()
    }

    ColorMaterial {
        id: materialColor

        colorMode: root.modeEnum(root.configuredMode)
        scheme: root.schemeEnum(Configs.colors.scheme)
        source: root.wallpaperSource !== "" ? `file://${root.wallpaperSource}` : ""
        tintedSurfaces: Configs.colors.tintedSurfaces
    }

    IpcHandler {

        function generate(imagePath: string, mode: string, scheme: string): string {
            return ColorPreview.generate(imagePath, mode, scheme, false);
        }

        function generateFromColor(colorHex: string, mode: string, scheme: string): string {
            return ColorPreview.generateFromColor(colorHex, mode, scheme, false);
        }

        function generateFromColorTinted(colorHex: string, mode: string, scheme: string): string {
            return ColorPreview.generateFromColor(colorHex, mode, scheme, true);
        }

        function generateTinted(imagePath: string, mode: string, scheme: string): string {
            return ColorPreview.generate(imagePath, mode, scheme, true);
        }

        target: "color"
    }

    PaletteAnimator {
        id: paletteAnimator

        duration: Appearance.animations.durations.expressiveDefaultSpatial
    }
}
