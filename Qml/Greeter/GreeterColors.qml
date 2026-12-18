pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.Core.Utils
import qs.Greeter
import qs.Services.Theme

Scope {
    id: root

    // Contrast-safe semantic color tokens for Greeter surfaces & wallpaper overlays
    readonly property color cardBackground: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.94)
    readonly property color cardBorder: Qt.alpha(ColorsService.m3Colors.m3Outline, 0.45)
    readonly property color errorBackground: ColorsService.m3Colors.m3ErrorContainer
    readonly property color errorText: ColorsService.m3Colors.m3OnErrorContainer
    readonly property color infoBackground: ColorsService.m3Colors.m3SecondaryContainer
    readonly property color infoText: ColorsService.m3Colors.m3OnSecondaryContainer
    readonly property color inputBackground: ColorsService.m3Colors.m3SurfaceContainerHighest
    readonly property color inputBorder: Qt.alpha(ColorsService.m3Colors.m3Outline, 0.55)
    readonly property color overlaySubtext: Qt.rgba(1, 1, 1, 0.82)
    readonly property color overlayText: "#F5F5F5"
    readonly property color pillBackground: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.88)
    readonly property color pillBorder: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.65)
    readonly property color scrimBottom: Qt.rgba(0, 0, 0, 0.62)
    readonly property color scrimTop: Qt.rgba(0, 0, 0, 0.46)
    readonly property color warningBackground: ColorsService.m3Colors.m3TertiaryContainer
    readonly property color warningText: ColorsService.m3Colors.m3OnTertiaryContainer

    property var            dynamicPalette: ({})
    property var            fallbackPalette: ({})
    property bool           systemColorsLoaded: false
    property var            systemPalette: ({})

    function                applyActivePalette() {
        if (systemColorsLoaded && hasEntries(systemPalette))
            ColorsService.overridePalette = systemPalette;
        else if (hasEntries(dynamicPalette))
            ColorsService.overridePalette = dynamicPalette;
        else if (hasEntries(fallbackPalette))
            ColorsService.overridePalette = fallbackPalette;
    }

    function                hasEntries(palette) {
        return palette !== null && palette !== undefined && Object.keys(palette).length > 0;
    }

    function                parsePalette(rawText) {
        if (!rawText || rawText.trim() === "")
            return null;
        try {
            const parsed = JSON.parse(rawText);
            if (parsed && typeof parsed === "object" && !Array.isArray(parsed) && Object.keys(parsed).length > 0)
                return parsed;
        } catch (error) {
            console.warn("[GreeterColors] failed to parse palette:", error);
        }
        return null;
    }

    function                setDynamicPalette(palette) {
        if (!hasEntries(palette))
            return;
        dynamicPalette = palette;
        applyActivePalette();
    }

    FileView {
        id: bundledColorsFile

        path: Paths.projectRoot + "/Data/colors.json"
        onLoaded: {
            const parsed = root.parsePalette(text());
            if (!parsed)
                return;
            root.fallbackPalette = parsed;
            root.applyActivePalette();
        }
    }

    FileView {
        id: systemColorsFile

        path: GreeterWallpaper.colorsFilePath
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: {
            root.systemColorsLoaded = false;
            root.systemPalette      = ({});
            root.applyActivePalette();
        }
        onLoaded: {
            const parsed = root.parsePalette(text());
            if (!parsed) {
                root.systemColorsLoaded = false;
                root.systemPalette      = ({});
                root.applyActivePalette();
                return;
            }
            root.systemPalette      = parsed;
            root.systemColorsLoaded = true;
            root.applyActivePalette();
        }
    }
}
