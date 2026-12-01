pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.Core.Utils
import qs.Services

Scope {
    id: root

    property var  dynamicPalette: ({})
    property var  fallbackPalette: ({})
    property bool systemColorsLoaded: false
    property var  systemPalette: ({})

    function      applyActivePalette() {
        if (systemColorsLoaded && hasEntries(systemPalette))
            Colours.overridePalette = systemPalette;
        else if (hasEntries(dynamicPalette))
            Colours.overridePalette = dynamicPalette;
        else if (hasEntries(fallbackPalette))
            Colours.overridePalette = fallbackPalette;
    }

    function      hasEntries(palette) {
        return palette !== null && palette !== undefined && Object.keys(palette).length > 0;
    }

    function      parsePalette(rawText) {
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

    function      setDynamicPalette(palette) {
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
