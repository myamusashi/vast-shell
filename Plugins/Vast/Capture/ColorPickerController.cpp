#include "ColorPickerController.hpp"

#include <algorithm>
#include <cmath>
#include <span>

#include <qcoreapplication.h>
#include <qdir.h>
#include <qmetaobject.h>
#include <qpointer.h>
#include <qquickitemgrabresult.h>
#include <qstandardpaths.h>
#include <qthreadpool.h>

namespace vast::capture {

    namespace {
        constexpr int    K_EDGE_MARGIN   = 12;
        constexpr int    K_CURSOR_OFFSET = 22;
        constexpr double K_SCALE_EPS     = 1e-6;
        constexpr QRgb   K_CHECKER_DARK  = qRgb(0x1C, 0x1C, 0x20);
        constexpr QRgb   K_CHECKER_LIGHT = qRgb(0x2A, 0x2A, 0x30);
    } // namespace

    CColorPickerController::CColorPickerController(QObject* parent) : QObject(parent), mStoreMutex(std::make_shared<std::mutex>()) {
        startAsyncLoad();
    }

    void CColorPickerController::setStoragePathForTesting(const QString& path) {
        ++mLoadGeneration;
        mStore                  = CColorPickerStore(path);
        mStoreLoaded            = false;
        mFormatModifiedByCaller = false;
        mHistoryModified        = false;
        mHistory.clear();
        mFormat = EColorPickerFormat::Hex;
        Q_EMIT formatChanged();
        Q_EMIT historyChanged();
    }

    void CColorPickerController::loadFromStoreSync() {
        ++mLoadGeneration;
        SColorPickerState loaded;
        {
            const std::scoped_lock lock(*mStoreMutex);
            loaded = mStore.load();
        }
        mStoreLoaded = true;
        mFormat      = loaded.format;
        mHistory     = std::move(loaded.history);
        refreshFormattedOutputs();
        Q_EMIT formatChanged();
        Q_EMIT historyChanged();
    }

    void CColorPickerController::setSwatchDirectoryForTesting(const QString& dirPath) {
        mSwatchDirOverride = dirPath;
    }

    bool CColorPickerController::registerScreenImageForTesting(const QString& screenName, const QImage& image, int screenX, int screenY, int screenWidth, int screenHeight) {
        if (screenName.isEmpty() || image.isNull() || image.width() <= 0 || image.height() <= 0 || screenWidth <= 0 || screenHeight <= 0)
            return false;

        QImage normalized = image.format() == QImage::Format_RGB32 ? image : image.convertToFormat(QImage::Format_RGB32);
        if (normalized.isNull())
            return false;

        const double scaleX = std::max(K_SCALE_EPS, static_cast<double>(normalized.width()) / static_cast<double>(screenWidth));
        const double scaleY = std::max(K_SCALE_EPS, static_cast<double>(normalized.height()) / static_cast<double>(screenHeight));

        mScreenBuffers.insert(screenName,
                              SScreenColorBuffer{
                                  .image       = std::move(normalized),
                                  .logicalRect = QRect(screenX, screenY, screenWidth, screenHeight),
                                  .scaleX      = scaleX,
                                  .scaleY      = scaleY,
                              });
        return true;
    }

    void CColorPickerController::startAsyncLoad() {
        const QPointer<CColorPickerController> self(this);
        const QString                          path       = mStore.filePath();
        const quint64                          generation = ++mLoadGeneration;
        auto                                   mutex      = mStoreMutex;

        QThreadPool::globalInstance()->start([self, path, generation, mutex]() {
            SColorPickerState loaded;
            {
                const std::scoped_lock  lock(*mutex);
                const CColorPickerStore reader(path);
                loaded = reader.load();
            }

            QCoreApplication* app = QCoreApplication::instance();
            if (app == nullptr)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, generation, loaded]() {
                    auto* target = self.data();
                    if (target == nullptr || target->mLoadGeneration != generation || target->mStoreLoaded)
                        return;

                    target->mStoreLoaded = true;
                    if (!target->mFormatModifiedByCaller && target->mFormat != loaded.format) {
                        target->mFormat = loaded.format;
                        target->refreshFormattedOutputs();
                        Q_EMIT target->formatChanged();
                        if (target->mHasSample)
                            Q_EMIT target->sampleChanged();
                    }
                    if (!target->mHistoryModified && target->mHistory != loaded.history) {
                        target->mHistory = loaded.history;
                        Q_EMIT target->historyChanged();
                    }
                },
                Qt::QueuedConnection);
        });
    }

    void CColorPickerController::persistStateAsync() {
        SColorPickerState snapshot;
        snapshot.format  = mFormat;
        snapshot.history = mHistory;

        const QString path  = mStore.filePath();
        auto          mutex = mStoreMutex;

        QThreadPool::globalInstance()->start([snapshot, path, mutex]() {
            const std::scoped_lock  lock(*mutex);
            const CColorPickerStore writer(path);
            (void)writer.save(snapshot);
        });
    }

    QVariantList CColorPickerController::history() const {
        QVariantList out;
        out.reserve(mHistory.size());
        for (const SColorHistoryEntry& entry : mHistory) {
            const QColor parsed(entry.hex);
            QVariantList conversions;
            conversions.reserve(K_COLOR_PICKER_FORMAT_COUNT);
            for (int f = 0; f < K_COLOR_PICKER_FORMAT_COUNT; ++f) {
                const auto fmt = static_cast<EColorPickerFormat>(f);
                conversions.push_back(QVariantMap{
                    {QStringLiteral("label"), CColorPickerFormatter::formatLabel(fmt)},
                    {QStringLiteral("formatKey"), CColorPickerFormatter::formatKey(fmt)},
                    {QStringLiteral("value"), CColorPickerFormatter::formatColor(parsed, fmt)},
                });
            }

            QVariantMap item;
            item.insert(QStringLiteral("hex"), entry.hex);
            item.insert(QStringLiteral("color"), parsed);
            item.insert(QStringLiteral("formatted"), entry.formatted);
            item.insert(QStringLiteral("format"), CColorPickerFormatter::formatLabel(entry.format));
            item.insert(QStringLiteral("formatKey"), CColorPickerFormatter::formatKey(entry.format));
            item.insert(QStringLiteral("rgb"), CColorPickerFormatter::formatRgb(parsed));
            item.insert(QStringLiteral("secondary"), entry.format == EColorPickerFormat::Rgb ? entry.hex : CColorPickerFormatter::formatRgb(parsed));
            item.insert(QStringLiteral("isLight"), CColorPickerFormatter::isLightColor(parsed));
            item.insert(QStringLiteral("conversions"), std::move(conversions));
            out.push_back(std::move(item));
        }
        return out;
    }

    QString CColorPickerController::latestColorFormatted() const {
        return mHistory.isEmpty() ? QString{} : mHistory.first().formatted;
    }

    QString CColorPickerController::latestColorHex() const {
        return mHistory.isEmpty() ? QString{} : mHistory.first().hex;
    }

    QImage CColorPickerController::samplePatch() const {
        if (!mHasSample)
            return {};

        const auto it = mScreenBuffers.constFind(mActiveScreenName);
        if (it == mScreenBuffers.constEnd() || it->image.isNull())
            return {};

        const QImage& src  = it->image;
        const int     srcW = src.width();
        const int     srcH = src.height();
        const int     r    = mGridRadius;
        const int     dim  = r * 2 + 1;

        QImage        patch(dim, dim, QImage::Format_RGB32);
        for (int dy = -r; dy <= r; ++dy) {
            const int             sy = mPixelY + dy;
            const std::span<QRgb> dstRow(reinterpret_cast<QRgb*>(patch.scanLine(dy + r)), static_cast<size_t>(dim));
            if (sy < 0 || sy >= srcH) {
                for (int dx = -r; dx <= r; ++dx) {
                    const int col                    = dx + r;
                    dstRow[static_cast<size_t>(col)] = ((dx + dy) & 1) == 0 ? K_CHECKER_DARK : K_CHECKER_LIGHT;
                }
                continue;
            }

            const std::span<const QRgb> srcRow(reinterpret_cast<const QRgb*>(src.constScanLine(sy)), static_cast<size_t>(srcW));
            for (int dx = -r; dx <= r; ++dx) {
                const int col = dx + r;
                const int sx  = mPixelX + dx;
                if (sx < 0 || sx >= srcW)
                    dstRow[static_cast<size_t>(col)] = ((dx + dy) & 1) == 0 ? K_CHECKER_DARK : K_CHECKER_LIGHT;
                else
                    dstRow[static_cast<size_t>(col)] = srcRow[static_cast<size_t>(sx)];
            }
        }

        return patch;
    }

    void CColorPickerController::open(const QString& formatOverride) {
        mSessionOpen = true;
        mScreenBuffers.clear();

        if (!formatOverride.trimmed().isEmpty()) {
            if (const auto parsed = CColorPickerFormatter::parseFormat(formatOverride); parsed.has_value())
                applyFormatInternal(*parsed, false);
        }

        const bool hadSample = mHasSample;
        mHasSample           = false;
        mActiveScreenName.clear();
        mHoveredColor = QColor();
        mFormattedColor.clear();
        mHexColor.clear();
        mRgbSummary.clear();
        mSecondarySummary.clear();
        mIsLightColor = false;
        ++mSampleRevision;
        if (hadSample)
            Q_EMIT sampleChanged();
    }

    void CColorPickerController::close() {
        mSessionOpen = false;
        mScreenBuffers.clear();

        if (mHasSample) {
            mHasSample = false;
            mActiveScreenName.clear();
            mHoveredColor = QColor();
            mFormattedColor.clear();
            mHexColor.clear();
            mRgbSummary.clear();
            mSecondarySummary.clear();
            mIsLightColor = false;
            ++mSampleRevision;
            Q_EMIT sampleChanged();
        }
    }

    bool CColorPickerController::registerScreenGrab(const QString& screenName, QObject* grabResult, int screenX, int screenY, int screenWidth, int screenHeight) {
        if (!mSessionOpen || grabResult == nullptr)
            return false;

        const auto* result = qobject_cast<QQuickItemGrabResult*>(grabResult);
        if (result == nullptr)
            return false;

        return registerScreenImageForTesting(screenName, result->image(), screenX, screenY, screenWidth, screenHeight);
    }

    void CColorPickerController::pointerMove(const QString& screenName, double localX, double localY) {
        const auto it = mScreenBuffers.constFind(screenName);
        if (it == mScreenBuffers.constEnd() || it->image.isNull())
            return;

        const SScreenColorBuffer& buf    = it.value();
        const double              maxLX  = std::max(0.0, static_cast<double>(buf.logicalRect.width()) - 1.0);
        const double              maxLY  = std::max(0.0, static_cast<double>(buf.logicalRect.height()) - 1.0);
        const double              clampX = std::clamp(localX, 0.0, maxLX);
        const double              clampY = std::clamp(localY, 0.0, maxLY);

        const int                 px = std::clamp(static_cast<int>(std::floor(clampX * buf.scaleX)), 0, buf.image.width() - 1);
        const int                 py = std::clamp(static_cast<int>(std::floor(clampY * buf.scaleY)), 0, buf.image.height() - 1);

        updateSampleFromPixel(screenName, px, py, clampX, clampY);
    }

    void CColorPickerController::pointerLeave(const QString& screenName) {
        if (!mHasSample || mActiveScreenName != screenName)
            return;

        mHasSample = false;
        mActiveScreenName.clear();
        ++mSampleRevision;
        Q_EMIT sampleChanged();
    }

    void CColorPickerController::nudge(int dxPixels, int dyPixels) {
        if (!mHasSample || (dxPixels == 0 && dyPixels == 0))
            return;

        const auto it = mScreenBuffers.constFind(mActiveScreenName);
        if (it == mScreenBuffers.constEnd() || it->image.isNull())
            return;

        const SScreenColorBuffer& buf    = it.value();
        const int                 nextPx = std::clamp(mPixelX + dxPixels, 0, buf.image.width() - 1);
        const int                 nextPy = std::clamp(mPixelY + dyPixels, 0, buf.image.height() - 1);
        const double              maxLX  = std::max(0.0, static_cast<double>(buf.logicalRect.width()) - 1.0);
        const double              maxLY  = std::max(0.0, static_cast<double>(buf.logicalRect.height()) - 1.0);
        const double              nextLX = std::clamp((static_cast<double>(nextPx) + 0.5) / buf.scaleX, 0.0, maxLX);
        const double              nextLY = std::clamp((static_cast<double>(nextPy) + 0.5) / buf.scaleY, 0.0, maxLY);

        updateSampleFromPixel(mActiveScreenName, nextPx, nextPy, nextLX, nextLY);
    }

    void CColorPickerController::zoomIn() {
        setGridRadius(mGridRadius - 1);
    }

    void CColorPickerController::zoomOut() {
        setGridRadius(mGridRadius + 1);
    }

    void CColorPickerController::setGridRadius(int radius) {
        const int clamped = std::clamp(radius, K_MIN_GRID_RADIUS, K_MAX_GRID_RADIUS);
        if (mGridRadius == clamped)
            return;
        mGridRadius = clamped;
        ++mSampleRevision;
        Q_EMIT sampleChanged();
    }

    void CColorPickerController::cycleFormat(int delta) {
        if (delta == 0)
            return;
        const int current = static_cast<int>(mFormat);
        const int next    = ((current + delta) % K_COLOR_PICKER_FORMAT_COUNT + K_COLOR_PICKER_FORMAT_COUNT) % K_COLOR_PICKER_FORMAT_COUNT;
        applyFormatInternal(static_cast<EColorPickerFormat>(next), true);
    }

    void CColorPickerController::setFormat(EFormat format) {
        applyFormatInternal(toInternalFormat(format), true);
    }

    void CColorPickerController::setFormatByName(const QString& name) {
        if (const auto parsed = CColorPickerFormatter::parseFormat(name); parsed.has_value())
            applyFormatInternal(*parsed, true);
    }

    bool CColorPickerController::pickCurrentColor() {
        if (!mHasSample || !mHoveredColor.isValid())
            return false;

        const QColor  picked    = mHoveredColor;
        const QString hex       = CColorPickerFormatter::formatHex(picked);
        const QString formatted = CColorPickerFormatter::formatColor(picked, mFormat);
        commitPickedEntry(picked, formatted, hex, mFormat);
        return true;
    }

    bool CColorPickerController::recopyHistoryEntry(int index) {
        if (index < 0 || index >= mHistory.size())
            return false;

        const SColorHistoryEntry entry = mHistory.at(index);
        const QColor             color(entry.hex);
        if (!color.isValid())
            return false;

        commitPickedEntry(color, entry.formatted, entry.hex, entry.format);
        return true;
    }

    bool CColorPickerController::copyHistoryEntryAsFormat(int index, const QString& formatKey) {
        if (index < 0 || index >= mHistory.size())
            return false;

        const auto targetFormat = CColorPickerFormatter::parseFormat(formatKey);
        if (!targetFormat.has_value())
            return false;

        const SColorHistoryEntry existing = mHistory.at(index);
        const QColor             color(existing.hex);
        if (!color.isValid())
            return false;

        const QString hex       = CColorPickerFormatter::formatHex(color);
        const QString formatted = CColorPickerFormatter::formatColor(color, *targetFormat);
        commitPickedEntry(color, formatted, hex, *targetFormat);
        return true;
    }

    QPoint CColorPickerController::computeLoupePosition(double localCursorX, double localCursorY, int screenWidth, int screenHeight, int loupeWidth, int loupeHeight) {
        if (screenWidth <= 0 || screenHeight <= 0)
            return QPoint(K_EDGE_MARGIN, K_EDGE_MARGIN);

        const int cx   = static_cast<int>(std::lround(localCursorX));
        const int cy   = static_cast<int>(std::lround(localCursorY));
        const int maxX = std::max(K_EDGE_MARGIN, screenWidth - loupeWidth - K_EDGE_MARGIN);
        const int maxY = std::max(K_EDGE_MARGIN, screenHeight - loupeHeight - K_EDGE_MARGIN);

        int       x = cx + K_CURSOR_OFFSET;
        int       y = cy + K_CURSOR_OFFSET;

        if (x + loupeWidth > screenWidth - K_EDGE_MARGIN)
            x = cx - loupeWidth - K_CURSOR_OFFSET;
        if (y + loupeHeight > screenHeight - K_EDGE_MARGIN)
            y = cy - loupeHeight - K_CURSOR_OFFSET;

        x = std::clamp(x, K_EDGE_MARGIN, maxX);
        y = std::clamp(y, K_EDGE_MARGIN, maxY);
        return QPoint(x, y);
    }

    void CColorPickerController::applyFormatInternal(EColorPickerFormat newFormat, bool persist) {
        mFormatModifiedByCaller = true;
        if (mFormat == newFormat)
            return;

        mFormat = newFormat;
        refreshFormattedOutputs();
        Q_EMIT formatChanged();
        if (mHasSample)
            Q_EMIT sampleChanged();
        if (persist)
            persistStateAsync();
    }

    void CColorPickerController::updateSampleFromPixel(const QString& screenName, int pixelX, int pixelY, double localX, double localY) {
        const auto it = mScreenBuffers.constFind(screenName);
        if (it == mScreenBuffers.constEnd() || it->image.isNull())
            return;

        const QImage&               img = it->image;
        const int                   px  = std::clamp(pixelX, 0, img.width() - 1);
        const int                   py  = std::clamp(pixelY, 0, img.height() - 1);

        const std::span<const QRgb> row(reinterpret_cast<const QRgb*>(img.constScanLine(py)), static_cast<size_t>(img.width()));
        const QColor                color = QColor::fromRgb(row[static_cast<size_t>(px)]);

        mHasSample        = true;
        mActiveScreenName = screenName;
        mLocalCursorX     = localX;
        mLocalCursorY     = localY;
        mPixelX           = px;
        mPixelY           = py;
        mHoveredColor     = color;
        refreshFormattedOutputs();
        ++mSampleRevision;
        Q_EMIT sampleChanged();
    }

    void CColorPickerController::refreshFormattedOutputs() {
        if (!mHasSample || !mHoveredColor.isValid()) {
            mFormattedColor.clear();
            mHexColor.clear();
            mRgbSummary.clear();
            mSecondarySummary.clear();
            mIsLightColor = false;
            return;
        }
        mHexColor         = CColorPickerFormatter::formatHex(mHoveredColor);
        mFormattedColor   = CColorPickerFormatter::formatColor(mHoveredColor, mFormat);
        mRgbSummary       = CColorPickerFormatter::formatRgb(mHoveredColor);
        mSecondarySummary = mFormat == EColorPickerFormat::Rgb ? mHexColor : mRgbSummary;
        mIsLightColor     = CColorPickerFormatter::isLightColor(mHoveredColor);
    }

    void CColorPickerController::commitPickedEntry(const QColor& color, const QString& formatted, const QString& hex, EColorPickerFormat format) {
        mHistoryModified = true;
        CColorPickerStore::recordHistoryEntry(mHistory,
                                              SColorHistoryEntry{
                                                  .hex       = hex,
                                                  .formatted = formatted,
                                                  .format    = format,
                                              });
        Q_EMIT historyChanged();
        persistStateAsync();

        Q_EMIT colorPicked(formatted, hex, color);
        dispatchSwatchNotification(color, formatted, hex);
    }

    void CColorPickerController::dispatchSwatchNotification(const QColor& color, const QString& formatted, const QString& hex) {
        const QPointer<CColorPickerController> self(this);
        QString                                cleanHex = hex;
        cleanHex.remove(QLatin1Char('#'));
        const QString swatchPath = QDir(resolveSwatchDirectory()).filePath(QStringLiteral("vast-color-picker-%1.png").arg(cleanHex));

        QThreadPool::globalInstance()->start([self, color, formatted, hex, swatchPath]() {
            const bool        ok        = CColorPickerFormatter::writeSwatchPng(color, swatchPath, 64);
            const QString     finalIcon = ok ? swatchPath : QStringLiteral("color-picker");

            QCoreApplication* app = QCoreApplication::instance();
            if (app == nullptr)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, formatted, hex, finalIcon]() {
                    auto* target = self.data();
                    if (target == nullptr)
                        return;
                    Q_EMIT target->notificationReady(formatted, hex, finalIcon);
                },
                Qt::QueuedConnection);
        });
    }

    EColorPickerFormat CColorPickerController::toInternalFormat(EFormat format) {
        switch (format) {
            case EFormat::Hex: return EColorPickerFormat::Hex;
            case EFormat::Rgb: return EColorPickerFormat::Rgb;
            case EFormat::Hsl: return EColorPickerFormat::Hsl;
            case EFormat::Hsv: return EColorPickerFormat::Hsv;
            case EFormat::Oklch: return EColorPickerFormat::Oklch;
        }
        return EColorPickerFormat::Hex;
    }

    QString CColorPickerController::resolveSwatchDirectory() const {
        if (!mSwatchDirOverride.isEmpty())
            return mSwatchDirOverride;
        QString runtimeDir = QStandardPaths::writableLocation(QStandardPaths::TempLocation);
        if (runtimeDir.isEmpty())
            runtimeDir = QStringLiteral("/tmp");
        return QDir(runtimeDir).filePath(QStringLiteral("vast-color-picker"));
    }

} // namespace vast::capture
