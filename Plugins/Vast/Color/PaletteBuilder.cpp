#include "PaletteBuilder.hpp"

#include <qchar.h>
#include <utility>
#include <qmap.h>
#include <qstring.h>
#include <qlatin1stringview.h>

#include "ImageQuantizer.hpp"
#include "MaterialRoles.hpp"
#include "PaletteValidation.hpp"

#include "cpp/cam/hct.h"
#include "cpp/utils/utils.h"
using material_color_utilities::Argb;
using material_color_utilities::Hct;

namespace {

    EMaterialVariant variantFromScheme(const QString& scheme) {
        if (scheme == QLatin1String("neutral"))
            return EMaterialVariant::Neutral;
        if (scheme == QLatin1String("vibrant"))
            return EMaterialVariant::Vibrant;
        if (scheme == QLatin1String("expressive"))
            return EMaterialVariant::Expressive;
        if (scheme == QLatin1String("fruit-salad"))
            return EMaterialVariant::FruitSalad;
        if (scheme == QLatin1String("monochrome"))
            return EMaterialVariant::Monochrome;
        if (scheme == QLatin1String("rainbow"))
            return EMaterialVariant::Rainbow;
        if (scheme == QLatin1String("fidelity"))
            return EMaterialVariant::Fidelity;
        if (scheme == QLatin1String("content"))
            return EMaterialVariant::Content;
        return EMaterialVariant::TonalSpot;
    }

    QString argbToHex(Argb argb) {
        return QStringLiteral("#%1%2%3").arg((argb >> 16) & 0xFF, 2, 16, QChar('0')).arg((argb >> 8) & 0xFF, 2, 16, QChar('0')).arg(argb & 0xFF, 2, 16, QChar('0')).toUpper();
    }

    void addSuccessColors(QMap<QString, QString>& colors, bool darkmode) {
        if (darkmode) {
            colors.insert(QStringLiteral("success"), QStringLiteral("#B5CCBA"));
            colors.insert(QStringLiteral("onSuccess"), QStringLiteral("#213528"));
            colors.insert(QStringLiteral("successContainer"), QStringLiteral("#374B3E"));
            colors.insert(QStringLiteral("onSuccessContainer"), QStringLiteral("#D1E9D6"));
        } else {
            colors.insert(QStringLiteral("success"), QStringLiteral("#4F6354"));
            colors.insert(QStringLiteral("onSuccess"), QStringLiteral("#FFFFFF"));
            colors.insert(QStringLiteral("successContainer"), QStringLiteral("#D1E8D5"));
            colors.insert(QStringLiteral("onSuccessContainer"), QStringLiteral("#0C1F13"));
        }
    }

    Argb parseColorHex(const QString& value) {
        QString hex = value.trimmed();
        if (hex.startsWith('#'))
            hex.remove(0, 1);
        if (hex.size() != 6)
            return 0;
        bool       ok  = false;
        const uint rgb = hex.toUInt(&ok, 16);
        if (!ok)
            return 0;
        return 0xFF000000u | rgb;
    }

    SMaterialPaletteResult buildFromArgb(Argb argb, bool darkmode, double meanTone, const QString& scheme, bool smart, double contrastLevel, bool tintedSurfaces) {
        SMaterialPaletteResult result;
        result.sourceColor      = argb;
        result.sourceHct        = Hct(argb);
        result.isDark           = darkmode;
        result.meanTone         = meanTone;
        QString effectiveScheme = scheme;
        if (smart && result.sourceHct.get_chroma() < 20)
            effectiveScheme = QStringLiteral("neutral");
        const MaterialScheme materialScheme(result.sourceHct, variantFromScheme(effectiveScheme), darkmode, contrastLevel, tintedSurfaces);
        for (int i = 0; i < static_cast<int>(MaterialRole::Count); i++) {
            const auto role = static_cast<MaterialRole>(i);
            result.colors.insert(materialRoleName(role), argbToHex(materialScheme.resolveHct(role).ToInt()));
        }
        addSuccessColors(result.colors, darkmode);
        result.colors.insert(QStringLiteral("sourceColor"), argbToHex(argb));
        fixSurfaceExtremes(result.colors);
        QString validationError;
        if (!validatePalette(result.colors, validationError)) {
            result.error = std::move(validationError);
            return result;
        }
        return result;
    }

} // namespace

SMaterialPaletteResult buildPalette(const QString& imagePath, const QString& mode, const QString& scheme, bool smart, int bitmapSize, double contrastLevel, bool tintedSurfaces) {
    if (bitmapSize <= 0) {
        SMaterialPaletteResult result;
        result.error = QStringLiteral("invalid bitmap size: %1").arg(bitmapSize);
        return result;
    }
    const SImageAnalysis analysis = analyzeImage(imagePath, bitmapSize);
    if (analysis.sourceColor == 0) {
        SMaterialPaletteResult result;
        result.error = QStringLiteral("failed to decode image: %1").arg(imagePath);
        return result;
    }
    const bool darkmode = mode == QLatin1String("auto") ? analysis.isDark : (mode == QLatin1String("dark"));
    return buildFromArgb(analysis.sourceColor, darkmode, analysis.meanTone, scheme, smart, contrastLevel, tintedSurfaces);
}

SMaterialPaletteResult buildPaletteFromColor(const QString& colorHex, const QString& mode, const QString& scheme, bool smart, double contrastLevel, bool tintedSurfaces) {
    const Argb argb = parseColorHex(colorHex);
    if (argb == 0) {
        SMaterialPaletteResult result;
        result.error = QStringLiteral("invalid color, expected #RRGGBB: %1").arg(colorHex);
        return result;
    }
    const double tone     = Hct(argb).get_tone();
    const bool   darkmode = mode == QLatin1String("auto") ? (tone < 50.0) : (mode == QLatin1String("dark"));
    return buildFromArgb(argb, darkmode, tone, scheme, smart, contrastLevel, tintedSurfaces);
}
