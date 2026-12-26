#pragma once

#include <cstdint>
#include <optional>

#include <qcolor.h>
#include <qstring.h>

namespace vast::capture {

    enum class EColorPickerFormat : std::uint8_t {
        Hex = 0,
        Rgb,
        Hsl,
        Hsv,
        Oklch,
    };

    inline constexpr int K_COLOR_PICKER_FORMAT_COUNT = 5;

    class CColorPickerFormatter {
      public:
        [[nodiscard]] static QString                           formatColor(const QColor& color, EColorPickerFormat format);
        [[nodiscard]] static QString                           formatHex(const QColor& color);
        [[nodiscard]] static QString                           formatRgb(const QColor& color);
        [[nodiscard]] static QString                           formatLabel(EColorPickerFormat format);
        [[nodiscard]] static QString                           formatKey(EColorPickerFormat format);
        [[nodiscard]] static std::optional<EColorPickerFormat> parseFormat(const QString& text);
        [[nodiscard]] static double                            relativeLuminance(const QColor& color);
        [[nodiscard]] static bool                              isLightColor(const QColor& color);
        [[nodiscard]] static bool                              writeSwatchPng(const QColor& color, const QString& outputPath, int size = 64, QString* errorMessage = nullptr);
    };

} // namespace vast::capture
