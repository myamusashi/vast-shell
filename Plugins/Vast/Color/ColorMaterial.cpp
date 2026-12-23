#include "ColorMaterial.hpp"

#include <qcolor.h>
#include <qcoreapplication.h>
#include <qstring.h>
#include <qurl.h>
#include <qvariant.h>
#include <qcontainerfwd.h>
#include <qnamespace.h>
#include <qlatin1stringview.h>
#include <qobject.h>
#include <qpointer.h>
#include <algorithm>
#include <cmath>
#include <cstdint>

#include "PaletteBuilder.hpp"
#include "../Jobs/JobExecutor.hpp"

namespace {

    QString schemeToString(ColorMaterial::Scheme scheme) {
        switch (scheme) {
            case ColorMaterial::Vibrant: return QStringLiteral("vibrant");
            case ColorMaterial::Expressive: return QStringLiteral("expressive");
            case ColorMaterial::FruitSalad: return QStringLiteral("fruit-salad");
            case ColorMaterial::Monochrome: return QStringLiteral("monochrome");
            case ColorMaterial::Rainbow: return QStringLiteral("rainbow");
            case ColorMaterial::Fidelity: return QStringLiteral("fidelity");
            case ColorMaterial::Content: return QStringLiteral("content");
            case ColorMaterial::Neutral: return QStringLiteral("neutral");
            case ColorMaterial::TonalSpot: break;
        }
        return QStringLiteral("tonal-spot");
    }

    QString modeToString(ColorMaterial::Mode mode) {
        switch (mode) {
            case ColorMaterial::Light: return QStringLiteral("light");
            case ColorMaterial::Auto: return QStringLiteral("auto");
            case ColorMaterial::Dark:
            default: return QStringLiteral("dark");
        }
    }

} // namespace

ColorMaterial::ColorMaterial(QObject* parent) : QObject(parent) {
    mDebounce.setSingleShot(true);
    mDebounce.setInterval(0);
    connect(&mDebounce, &QTimer::timeout, this, &ColorMaterial::rebuild);
}

QUrl ColorMaterial::source() const {
    return mSource;
}

void ColorMaterial::setSource(const QUrl& source) {
    if (mSource == source)
        return;
    mSource = source;
    Q_EMIT sourceChanged();
    scheduleRebuild();
}

int ColorMaterial::rescaleSize() const {
    return mRescaleSize;
}

void ColorMaterial::setRescaleSize(int rescaleSize) {
    const int clamped = std::max(1, rescaleSize);
    if (mRescaleSize == clamped)
        return;
    mRescaleSize = clamped;
    Q_EMIT rescaleSizeChanged();
    scheduleRebuild();
}

bool ColorMaterial::darkMode() const {
    return mDarkMode;
}

void ColorMaterial::setDarkMode(bool darkMode) {
    const Mode nextMode  = darkMode ? Dark : Light;
    const bool darkDirty = mDarkMode != darkMode;
    const bool modeDirty = mColorMode != nextMode;
    if (!darkDirty && !modeDirty)
        return;
    mDarkMode  = darkMode;
    mColorMode = nextMode;
    if (darkDirty)
        Q_EMIT darkModeChanged();
    if (modeDirty)
        Q_EMIT colorModeChanged();
    if (mResolvedDarkMode != darkMode) {
        mResolvedDarkMode = darkMode;
        Q_EMIT resolvedDarkModeChanged();
    }
    scheduleRebuild();
}

ColorMaterial::Mode ColorMaterial::colorMode() const {
    return mColorMode;
}

void ColorMaterial::setColorMode(Mode colorMode) {
    if (mColorMode == colorMode)
        return;
    mColorMode = colorMode;
    Q_EMIT colorModeChanged();
    if (colorMode != Auto) {
        const bool dark = colorMode == Dark;
        if (mDarkMode != dark) {
            mDarkMode = dark;
            Q_EMIT darkModeChanged();
        }
        if (mResolvedDarkMode != dark) {
            mResolvedDarkMode = dark;
            Q_EMIT resolvedDarkModeChanged();
        }
    }
    scheduleRebuild();
}

bool ColorMaterial::tintedSurfaces() const {
    return mTintedSurfaces;
}

void ColorMaterial::setTintedSurfaces(bool tintedSurfaces) {
    if (mTintedSurfaces == tintedSurfaces)
        return;
    mTintedSurfaces = tintedSurfaces;
    Q_EMIT tintedSurfacesChanged();
    scheduleRebuild();
}

ColorMaterial::Scheme ColorMaterial::scheme() const {
    return mScheme;
}

void ColorMaterial::setScheme(Scheme scheme) {
    if (mScheme == scheme)
        return;
    mScheme = scheme;
    Q_EMIT schemeChanged();
    scheduleRebuild();
}

double ColorMaterial::contrastLevel() const {
    return mContrastLevel;
}

namespace {
    constexpr bool safeCompare(double a, double b, double epsilon = 1e-9) {
        return std::abs(a - b) <= (epsilon * std::max({1.0, std::abs(a), std::abs(b)}));
    }
}

void ColorMaterial::setContrastLevel(double contrastLevel) {
    if (safeCompare(mContrastLevel, contrastLevel))
        return;
    mContrastLevel = contrastLevel;
    Q_EMIT contrastLevelChanged();
    scheduleRebuild();
}

bool ColorMaterial::smart() const {
    return mSmart;
}

void ColorMaterial::setSmart(bool smart) {
    if (mSmart == smart)
        return;
    mSmart = smart;
    Q_EMIT smartChanged();
    scheduleRebuild();
}

QVariantMap ColorMaterial::colors() const {
    return mColors;
}

QColor ColorMaterial::sourceColor() const {
    return mSourceColor;
}

bool ColorMaterial::resolvedDarkMode() const {
    return mResolvedDarkMode;
}

bool ColorMaterial::ready() const {
    return mReady;
}

QString ColorMaterial::error() const {
    return mError;
}

void ColorMaterial::scheduleRebuild() {
    mDebounce.start();
}

void ColorMaterial::rebuild() {
    ++mGeneration;
    const uint64_t generation = mGeneration;

    // Accepts both file:// URLs and plain absolute paths (MPRIS art paths
    // arrive without a scheme).
    QString path;
    if (mSource.isLocalFile())
        path = mSource.toLocalFile();
    else if (mSource.scheme().isEmpty() && mSource.path().startsWith(QLatin1Char('/')))
        path = mSource.path();

    if (path.isEmpty()) {
        applyResult({}, {}, QString(), mColorMode == Auto ? mResolvedDarkMode : (mColorMode == Dark));
        return;
    }
    const QString                 mode           = modeToString(mColorMode);
    const QString                 scheme         = schemeToString(mScheme);
    const int                     rescaleSize    = mRescaleSize;
    const double                  contrastLevel  = mContrastLevel;
    const bool                    smart          = mSmart;
    const bool                    tintedSurfaces = mTintedSurfaces;

    const QPointer<ColorMaterial> self(this);
    vast::JobExecutor::instance().post([self, generation, path, mode, scheme, rescaleSize, contrastLevel, smart, tintedSurfaces] {
        const auto result = buildPalette(path, mode, scheme, smart, rescaleSize, contrastLevel, tintedSurfaces);
        auto*      app    = QCoreApplication::instance();
        if (!app)
            return;

        QMetaObject::invokeMethod(
            app,
            [self, generation, result] {
                ColorMaterial* const target = self.data();
                if (!target || generation != target->mGeneration)
                    return;
                const bool effectiveDark = result.error.isEmpty() ? result.isDark : (target->mColorMode == Auto ? target->mResolvedDarkMode : (target->mColorMode == Dark));
                target->applyResult(colorsToVariantMap(result.colors), QColor(result.colors.value(QStringLiteral("sourceColor"))), result.error, effectiveDark);
            },
            Qt::QueuedConnection);
    });
}

void ColorMaterial::applyResult(const QVariantMap& colors, const QColor& sourceColor, const QString& error, bool resolvedDarkMode) {
    const bool ready = !colors.isEmpty() && error.isEmpty();

    const bool colorsDirty           = mColors != colors;
    const bool sourceColorDirty      = mSourceColor != sourceColor;
    const bool resolvedDarkModeDirty = mResolvedDarkMode != resolvedDarkMode;
    const bool readyDirty            = mReady != ready;
    const bool errorDirty            = mError != error;

    mColors           = colors;
    mSourceColor      = sourceColor;
    mResolvedDarkMode = resolvedDarkMode;
    mReady            = ready;
    mError            = error;

    if (colorsDirty)
        Q_EMIT colorsChanged();
    if (sourceColorDirty)
        Q_EMIT sourceColorChanged();
    if (resolvedDarkModeDirty)
        Q_EMIT resolvedDarkModeChanged();
    if (readyDirty)
        Q_EMIT readyChanged();
    if (errorDirty)
        Q_EMIT errorChanged();
}
