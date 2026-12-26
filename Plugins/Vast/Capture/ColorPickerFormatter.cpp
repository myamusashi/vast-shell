#include "ColorPickerFormatter.hpp"

#include <algorithm>
#include <cmath>
#include <numbers>

#include <qdir.h>
#include <qfileinfo.h>
#include <qimage.h>
#include <qimagewriter.h>
#include <qpainter.h>
#include <qpainterpath.h>
#include <qpen.h>

namespace vast::capture {

    namespace {
        constexpr double     K_LIGHT_LUMINANCE_THRESHOLD = 0.42;
        constexpr double     K_ACHROMATIC_CHROMA_EPS     = 0.0005;
        constexpr int        K_MIN_SWATCH_SIZE           = 16;
        constexpr int        K_MAX_SWATCH_SIZE           = 256;

        [[nodiscard]] double srgbChannelToLinear(double channel) {
            const double c = std::clamp(channel, 0.0, 1.0);
            return c <= 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4);
        }

        [[nodiscard]] QString formatHsl(const QColor& color) {
            const int hRaw = color.hslHue();
            const int h    = hRaw < 0 ? 0 : hRaw;
            const int s    = static_cast<int>(std::lround(std::clamp(static_cast<double>(color.hslSaturationF()), 0.0, 1.0) * 100.0));
            const int l    = static_cast<int>(std::lround(std::clamp(static_cast<double>(color.lightnessF()), 0.0, 1.0) * 100.0));
            return QStringLiteral("hsl(%1, %2%, %3%)").arg(h).arg(s).arg(l);
        }

        [[nodiscard]] QString formatHsv(const QColor& color) {
            const int hRaw = color.hsvHue();
            const int h    = hRaw < 0 ? 0 : hRaw;
            const int s    = static_cast<int>(std::lround(std::clamp(static_cast<double>(color.hsvSaturationF()), 0.0, 1.0) * 100.0));
            const int v    = static_cast<int>(std::lround(std::clamp(static_cast<double>(color.valueF()), 0.0, 1.0) * 100.0));
            return QStringLiteral("hsv(%1, %2%, %3%)").arg(h).arg(s).arg(v);
        }

        [[nodiscard]] QString formatOklch(const QColor& color) {
            const double r = srgbChannelToLinear(static_cast<double>(color.redF()));
            const double g = srgbChannelToLinear(static_cast<double>(color.greenF()));
            const double b = srgbChannelToLinear(static_cast<double>(color.blueF()));

            const double l = std::cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
            const double m = std::cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
            const double s = std::cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);

            const double okL = std::clamp(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 0.0, 1.0);
            const double okA = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
            const double okB = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;

            const double chroma = std::hypot(okA, okB);
            double       hueDeg = 0.0;
            if (chroma >= K_ACHROMATIC_CHROMA_EPS) {
                hueDeg = std::atan2(okB, okA) * (180.0 / std::numbers::pi);
                if (hueDeg < 0.0)
                    hueDeg += 360.0;
            }

            const double lightnessPct = okL * 100.0;
            return QStringLiteral("oklch(%1% %2 %3)").arg(QString::number(lightnessPct, 'f', 1)).arg(QString::number(chroma, 'f', 3)).arg(QString::number(hueDeg, 'f', 1));
        }
    } // namespace

    QString CColorPickerFormatter::formatColor(const QColor& color, EColorPickerFormat format) {
        if (!color.isValid())
            return {};

        const QColor rgb = color.toRgb();
        switch (format) {
            case EColorPickerFormat::Hex: return formatHex(rgb);
            case EColorPickerFormat::Rgb: return formatRgb(rgb);
            case EColorPickerFormat::Hsl: return formatHsl(rgb);
            case EColorPickerFormat::Hsv: return formatHsv(rgb);
            case EColorPickerFormat::Oklch: return formatOklch(rgb);
        }
        return formatHex(rgb);
    }

    QString CColorPickerFormatter::formatHex(const QColor& color) {
        if (!color.isValid())
            return {};
        return color.toRgb().name(QColor::HexRgb).toUpper();
    }

    QString CColorPickerFormatter::formatRgb(const QColor& color) {
        if (!color.isValid())
            return {};
        const QColor rgb = color.toRgb();
        return QStringLiteral("rgb(%1, %2, %3)").arg(rgb.red()).arg(rgb.green()).arg(rgb.blue());
    }

    QString CColorPickerFormatter::formatLabel(EColorPickerFormat format) {
        switch (format) {
            case EColorPickerFormat::Hex: return QStringLiteral("HEX");
            case EColorPickerFormat::Rgb: return QStringLiteral("RGB");
            case EColorPickerFormat::Hsl: return QStringLiteral("HSL");
            case EColorPickerFormat::Hsv: return QStringLiteral("HSV");
            case EColorPickerFormat::Oklch: return QStringLiteral("OKLCH");
        }
        return QStringLiteral("HEX");
    }

    QString CColorPickerFormatter::formatKey(EColorPickerFormat format) {
        switch (format) {
            case EColorPickerFormat::Hex: return QStringLiteral("hex");
            case EColorPickerFormat::Rgb: return QStringLiteral("rgb");
            case EColorPickerFormat::Hsl: return QStringLiteral("hsl");
            case EColorPickerFormat::Hsv: return QStringLiteral("hsv");
            case EColorPickerFormat::Oklch: return QStringLiteral("oklch");
        }
        return QStringLiteral("hex");
    }

    std::optional<EColorPickerFormat> CColorPickerFormatter::parseFormat(const QString& text) {
        const QString key = text.trimmed().toLower();
        if (key == QStringLiteral("hex"))
            return EColorPickerFormat::Hex;
        if (key == QStringLiteral("rgb"))
            return EColorPickerFormat::Rgb;
        if (key == QStringLiteral("hsl"))
            return EColorPickerFormat::Hsl;
        if (key == QStringLiteral("hsv"))
            return EColorPickerFormat::Hsv;
        if (key == QStringLiteral("oklch"))
            return EColorPickerFormat::Oklch;
        return std::nullopt;
    }

    double CColorPickerFormatter::relativeLuminance(const QColor& color) {
        if (!color.isValid())
            return 0.0;
        const QColor rgb = color.toRgb();
        const double r   = srgbChannelToLinear(static_cast<double>(rgb.redF()));
        const double g   = srgbChannelToLinear(static_cast<double>(rgb.greenF()));
        const double b   = srgbChannelToLinear(static_cast<double>(rgb.blueF()));
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }

    bool CColorPickerFormatter::isLightColor(const QColor& color) {
        return relativeLuminance(color) > K_LIGHT_LUMINANCE_THRESHOLD;
    }

    bool CColorPickerFormatter::writeSwatchPng(const QColor& color, const QString& outputPath, int size, QString* errorMessage) {
        if (!color.isValid() || outputPath.isEmpty()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Invalid color or empty swatch path.");
            return false;
        }

        const QFileInfo info(outputPath);
        QDir            dir = info.dir();
        if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to create swatch directory: %1").arg(dir.absolutePath());
            return false;
        }

        const int clampedSize = std::clamp(size, K_MIN_SWATCH_SIZE, K_MAX_SWATCH_SIZE);
        QImage    image(clampedSize, clampedSize, QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);

        QPainter painter(&image);
        painter.setRenderHint(QPainter::Antialiasing, true);

        const qreal  inset = 2.0;
        const QRectF bounds(inset, inset, static_cast<qreal>(clampedSize) - inset * 2.0, static_cast<qreal>(clampedSize) - inset * 2.0);
        QPainterPath circle;
        circle.addEllipse(bounds);

        QColor borderColor = isLightColor(color) ? QColor(0, 0, 0, 72) : QColor(255, 255, 255, 96);
        painter.fillPath(circle, color.toRgb());
        painter.setPen(QPen(borderColor, 2.0));
        painter.drawPath(circle);
        painter.end();

        QImageWriter writer(outputPath, "png");
        if (!writer.write(image)) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to write swatch PNG: %1").arg(writer.errorString());
            return false;
        }

        return true;
    }

} // namespace vast::capture
