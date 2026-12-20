pragma ComponentBehavior: Bound

import QtQuick
import Vast.Color

import qs.Core.Configs

QtObject {
    id: root

    required property var   materialTemplateColors

    readonly property color m3Background: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 6 : 98)
    readonly property color m3Blue: "#2196F3"
    readonly property color m3Error: ColorUtils.createTonalColor(m3ErrorSource, Configs.colors.isDarkMode ? 80 : 40)
    readonly property color m3ErrorContainer: ColorUtils.createTonalColor(m3ErrorSource, Configs.colors.isDarkMode ? 30 : 90)
    readonly property color m3ErrorSource: ColorUtils.hctToRgb(25, 84, 40)
    readonly property color m3Green: "#4CAF50"
    readonly property color m3InverseOnSurface: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 20 : 95)
    readonly property color m3InversePrimary: ColorUtils.createTonalColor(m3SourceColor, Configs.colors.isDarkMode ? 40 : 80)
    readonly property color m3InverseSurface: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 90 : 20)
    readonly property color m3Maroon: "#B71C1C"
    readonly property color m3NeutralSource: {
        const hct = ColorUtils.rgbToHct(m3SourceColor);
        return ColorUtils.hctToRgb(hct.h, 4, hct.t);
    }
    readonly property color m3NeutralVariantSource: {
        const hct = ColorUtils.rgbToHct(m3SourceColor);
        return ColorUtils.hctToRgb(hct.h, 8, hct.t);
    }
    readonly property color m3OnBackground: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 90 : 10)
    readonly property color m3OnError: ColorUtils.createTonalColor(m3ErrorSource, Configs.colors.isDarkMode ? 20 : 100)
    readonly property color m3OnErrorContainer: ColorUtils.createTonalColor(m3ErrorSource, Configs.colors.isDarkMode ? 90 : 10)
    readonly property color m3OnPrimary: ColorUtils.createTonalColor(m3SourceColor, Configs.colors.isDarkMode ? 20 : 100)
    readonly property color m3OnPrimaryContainer: ColorUtils.createTonalColor(m3SourceColor, Configs.colors.isDarkMode ? 90 : 10)
    readonly property color m3OnPrimaryFixed: ColorUtils.createTonalColor(m3SourceColor, 10)
    readonly property color m3OnPrimaryFixedVariant: ColorUtils.createTonalColor(m3SourceColor, 30)
    readonly property color m3OnSecondary: ColorUtils.createTonalColor(m3SecondarySource, Configs.colors.isDarkMode ? 20 : 100)
    readonly property color m3OnSecondaryContainer: ColorUtils.createTonalColor(m3SecondarySource, Configs.colors.isDarkMode ? 90 : 10)
    readonly property color m3OnSecondaryFixed: ColorUtils.createTonalColor(m3SecondarySource, 10)
    readonly property color m3OnSecondaryFixedVariant: ColorUtils.createTonalColor(m3SecondarySource, 30)
    readonly property color m3OnSurface: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 90 : 10)
    readonly property color m3OnSurfaceVariant: ColorUtils.createTonalColor(m3NeutralVariantSource, Configs.colors.isDarkMode ? 80 : 30)
    readonly property color m3OnTertiary: ColorUtils.createTonalColor(m3TertiarySource, Configs.colors.isDarkMode ? 20 : 100)
    readonly property color m3OnTertiaryContainer: ColorUtils.createTonalColor(m3TertiarySource, Configs.colors.isDarkMode ? 90 : 10)
    readonly property color m3OnTertiaryFixed: ColorUtils.createTonalColor(m3TertiarySource, 10)
    readonly property color m3OnTertiaryFixedVariant: ColorUtils.createTonalColor(m3TertiarySource, 30)
    readonly property color m3Orange: "#FF9800"
    readonly property color m3Outline: ColorUtils.createTonalColor(m3NeutralVariantSource, Configs.colors.isDarkMode ? 60 : 50)
    readonly property color m3OutlineVariant: ColorUtils.createTonalColor(m3NeutralVariantSource, Configs.colors.isDarkMode ? 30 : 80)
    readonly property color m3Primary: ColorUtils.createTonalColor(m3SourceColor, Configs.colors.isDarkMode ? 80 : 40)
    readonly property color m3PrimaryContainer: ColorUtils.createTonalColor(m3SourceColor, Configs.colors.isDarkMode ? 30 : 90)
    readonly property color m3PrimaryFixed: ColorUtils.createTonalColor(m3SourceColor, 90)
    readonly property color m3PrimaryFixedDim: ColorUtils.createTonalColor(m3SourceColor, 80)
    readonly property color m3Purple: "#9C27B0"
    readonly property color m3Red: m3Error
    readonly property color m3Scrim: "#000000"
    readonly property color m3Secondary: ColorUtils.createTonalColor(m3SecondarySource, Configs.colors.isDarkMode ? 80 : 40)
    readonly property color m3SecondaryContainer: ColorUtils.createTonalColor(m3SecondarySource, Configs.colors.isDarkMode ? 30 : 90)
    readonly property color m3SecondaryFixed: ColorUtils.createTonalColor(m3SecondarySource, 90)
    readonly property color m3SecondaryFixedDim: ColorUtils.createTonalColor(m3SecondarySource, 80)
    readonly property color m3SecondarySource: ColorUtils.createAnalogousColor(m3SourceColor, 60)
    readonly property color m3Shadow: "#000000"
    readonly property color m3SourceColor: {
        const sourceColor = root.materialTemplateColors?.sourceColor;
        return sourceColor ? sourceColor : "#6750A4";
    }
    readonly property color m3Surface: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 6 : 98)
    readonly property color m3SurfaceBright: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 24 : 98)
    readonly property color m3SurfaceContainer: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 12 : 94)
    readonly property color m3SurfaceContainerHigh: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 17 : 92)
    readonly property color m3SurfaceContainerHighest: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 22 : 90)
    readonly property color m3SurfaceContainerLow: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 10 : 96)
    readonly property color m3SurfaceContainerLowest: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 4 : 100)
    readonly property color m3SurfaceDim: ColorUtils.createTonalColor(m3NeutralSource, Configs.colors.isDarkMode ? 6 : 87)
    readonly property color m3SurfaceTint: m3Primary
    readonly property color m3SurfaceVariant: ColorUtils.createTonalColor(m3NeutralVariantSource, Configs.colors.isDarkMode ? 30 : 90)
    readonly property color m3Tertiary: ColorUtils.createTonalColor(m3TertiarySource, Configs.colors.isDarkMode ? 80 : 40)
    readonly property color m3TertiaryContainer: ColorUtils.createTonalColor(m3TertiarySource, Configs.colors.isDarkMode ? 30 : 90)
    readonly property color m3TertiaryFixed: ColorUtils.createTonalColor(m3TertiarySource, 90)
    readonly property color m3TertiaryFixedDim: ColorUtils.createTonalColor(m3TertiarySource, 80)
    readonly property color m3TertiarySource: ColorUtils.createAnalogousColor(m3SourceColor, 120)
    readonly property color m3Yellow: "#FFEB3B"
}
