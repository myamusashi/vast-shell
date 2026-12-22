#include "RegionCaptureExporter.hpp"

#include "OcrEngine.hpp"
#include "OcrLanguageManager.hpp"

#include <algorithm>
#include <cmath>

#include <qcoreapplication.h>
#include <qdir.h>
#include <qfileinfo.h>
#include <qimagewriter.h>
#include <qmetaobject.h>
#include <qpainter.h>
#include <qpointer.h>
#include <qquickitemgrabresult.h>
#include <qthreadpool.h>

namespace vast::capture {

    namespace {
        constexpr int K_PNG_COMPRESSION = 3;

        QRect         computePhysicalCrop(QRect hit, QRect screenRect, int imageWidth, int imageHeight) {
            const double scaleX = static_cast<double>(imageWidth) / static_cast<double>(screenRect.width());
            const double scaleY = static_cast<double>(imageHeight) / static_cast<double>(screenRect.height());

            const int    left   = std::clamp(static_cast<int>(std::lround(static_cast<double>(hit.x() - screenRect.x()) * scaleX)), 0, imageWidth - 1);
            const int    top    = std::clamp(static_cast<int>(std::lround(static_cast<double>(hit.y() - screenRect.y()) * scaleY)), 0, imageHeight - 1);
            const int    right  = std::clamp(static_cast<int>(std::lround(static_cast<double>(hit.x() + hit.width() - screenRect.x()) * scaleX)), left + 1, imageWidth);
            const int    bottom = std::clamp(static_cast<int>(std::lround(static_cast<double>(hit.y() + hit.height() - screenRect.y()) * scaleY)), top + 1, imageHeight);

            return QRect(left, top, right - left, bottom - top);
        }
    } // namespace

    CRegionCaptureExporter::CRegionCaptureExporter(QObject* parent) : QObject(parent) {}

    QImage CRegionCaptureExporter::compositeRegion(const QList<SGrabbedSlice>& slices, QRect selectionLogicalRect) {
        if (slices.isEmpty() || selectionLogicalRect.width() <= 0 || selectionLogicalRect.height() <= 0)
            return {};

        struct SValidSlice {
            const SGrabbedSlice* slice = nullptr;
            QRect                hit;
            double               scaleX = 1.0;
            double               scaleY = 1.0;
        };

        QList<SValidSlice> valid;
        valid.reserve(slices.size());
        double maxScale = 1.0;

        for (const SGrabbedSlice& slice : slices) {
            if (slice.image.isNull() || slice.image.width() <= 0 || slice.image.height() <= 0)
                continue;
            if (slice.screenLogicalRect.width() <= 0 || slice.screenLogicalRect.height() <= 0)
                continue;

            const QRect hit = selectionLogicalRect.intersected(slice.screenLogicalRect);
            if (hit.isEmpty())
                continue;

            const double scaleX = static_cast<double>(slice.image.width()) / static_cast<double>(slice.screenLogicalRect.width());
            const double scaleY = static_cast<double>(slice.image.height()) / static_cast<double>(slice.screenLogicalRect.height());
            maxScale            = std::max({maxScale, scaleX, scaleY});

            valid.push_back(SValidSlice{
                .slice  = &slice,
                .hit    = hit,
                .scaleX = scaleX,
                .scaleY = scaleY,
            });
        }

        if (valid.isEmpty())
            return {};

        // Fast path: selection lies completely inside a single monitor -> bit-exact native crop.
        if (valid.size() == 1 && valid.first().hit == selectionLogicalRect) {
            const SValidSlice& entry = valid.first();
            const QRect        crop  = computePhysicalCrop(entry.hit, entry.slice->screenLogicalRect, entry.slice->image.width(), entry.slice->image.height());
            return entry.slice->image.copy(crop);
        }

        const int canvasWidth  = std::max(1, static_cast<int>(std::lround(static_cast<double>(selectionLogicalRect.width()) * maxScale)));
        const int canvasHeight = std::max(1, static_cast<int>(std::lround(static_cast<double>(selectionLogicalRect.height()) * maxScale)));

        QImage    canvas(canvasWidth, canvasHeight, QImage::Format_ARGB32_Premultiplied);
        canvas.fill(Qt::transparent);

        QPainter painter(&canvas);
        painter.setRenderHint(QPainter::SmoothPixmapTransform, true);

        for (const SValidSlice& entry : valid) {
            const QRect  srcCrop = computePhysicalCrop(entry.hit, entry.slice->screenLogicalRect, entry.slice->image.width(), entry.slice->image.height());
            const QImage cropped = entry.slice->image.copy(srcCrop);

            // Boundary rounding guarantees adjacent monitors meet with zero 1px gap or overlap.
            const int dstLeft = std::clamp(static_cast<int>(std::lround(static_cast<double>(entry.hit.x() - selectionLogicalRect.x()) * maxScale)), 0, canvasWidth - 1);
            const int dstTop  = std::clamp(static_cast<int>(std::lround(static_cast<double>(entry.hit.y() - selectionLogicalRect.y()) * maxScale)), 0, canvasHeight - 1);
            const int dstRight =
                std::clamp(static_cast<int>(std::lround(static_cast<double>(entry.hit.x() + entry.hit.width() - selectionLogicalRect.x()) * maxScale)), dstLeft + 1, canvasWidth);
            const int dstBottom =
                std::clamp(static_cast<int>(std::lround(static_cast<double>(entry.hit.y() + entry.hit.height() - selectionLogicalRect.y()) * maxScale)), dstTop + 1, canvasHeight);

            painter.drawImage(QRect(dstLeft, dstTop, dstRight - dstLeft, dstBottom - dstTop), cropped);
        }

        painter.end();
        return canvas;
    }

    bool CRegionCaptureExporter::writePng(const QImage& image, const QString& outputPath, QString* errorMessage) {
        if (image.isNull() || outputPath.isEmpty()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Invalid image or empty output path.");
            return false;
        }

        const QFileInfo info(outputPath);
        const QDir      dir = info.dir();
        if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to create output directory: %1").arg(dir.absolutePath());
            return false;
        }

        QImageWriter writer(outputPath, "png");
        writer.setCompression(K_PNG_COMPRESSION);
        if (!writer.write(image)) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to write PNG: %1").arg(writer.errorString());
            return false;
        }

        return true;
    }

    void CRegionCaptureExporter::beginBatch(int selectionX, int selectionY, int selectionWidth, int selectionHeight, const QString& outputPath, const QString& action) {
        mSlices.clear();
        mSelectionRect = QRect(selectionX, selectionY, selectionWidth, selectionHeight);
        mOutputPath    = outputPath;
        mAction        = action.isEmpty() ? QStringLiteral("save+copy") : action;
        mOcrLanguages.clear();
        mOcrMode     = false;
        mBatchActive = true;
    }

    void CRegionCaptureExporter::beginOcrBatch(int selectionX, int selectionY, int selectionWidth, int selectionHeight, const QStringList& languages) {
        mSlices.clear();
        mSelectionRect = QRect(selectionX, selectionY, selectionWidth, selectionHeight);
        mOutputPath.clear();
        mAction       = QStringLiteral("ocr");
        mOcrLanguages = languages;
        mOcrMode      = true;
        mBatchActive  = true;
    }

    bool CRegionCaptureExporter::addGrabResult(QObject* grabResult, int screenX, int screenY, int screenWidth, int screenHeight) {
        if (!mBatchActive || grabResult == nullptr || screenWidth <= 0 || screenHeight <= 0)
            return false;

        const auto* result = qobject_cast<QQuickItemGrabResult*>(grabResult);
        if (result == nullptr)
            return false;

        const QImage img = result->image();
        if (img.isNull())
            return false;

        mSlices.push_back(SGrabbedSlice{
            .image             = img,
            .screenLogicalRect = QRect(screenX, screenY, screenWidth, screenHeight),
        });
        return true;
    }

    void CRegionCaptureExporter::finalizeBatch() {
        if (!mBatchActive) {
            Q_EMIT failed(QStringLiteral("No active capture batch."));
            return;
        }

        mBatchActive                   = false;
        const bool        ocrMode      = mOcrMode;
        const auto        slices       = std::move(mSlices);
        const QRect       selection    = mSelectionRect;
        const QString     outPath      = mOutputPath;
        const QString     action       = mAction;
        const QStringList ocrLanguages = mOcrLanguages;

        mOcrMode = false;
        mSlices.clear();
        mSelectionRect = {};
        mOutputPath.clear();
        mAction.clear();
        mOcrLanguages.clear();

        if (slices.isEmpty() || selection.width() <= 0 || selection.height() <= 0) {
            Q_EMIT failed(QStringLiteral("No screens captured."));
            return;
        }

        ++mActiveExports;
        setExporting(true);
        const QPointer<CRegionCaptureExporter> self(this);

        if (ocrMode) {
            const QString     userDir    = COcrLanguageManager::defaultUserTessdataDir();
            const QStringList systemDirs = COcrLanguageManager::defaultSystemTessdataDirs();

            QThreadPool::globalInstance()->start([self, slices, selection, ocrLanguages, userDir, systemDirs]() {
                const QImage composited = compositeRegion(slices, selection);
                SOcrResult   ocrResult;
                if (composited.isNull()) {
                    ocrResult.errorMessage = QStringLiteral("Failed to composite captured region.");
                } else {
                    QString       resolveErr;
                    const QString tessdataDir = COcrLanguageManager::resolveTessdataDir(ocrLanguages, userDir, systemDirs, &resolveErr);
                    if (tessdataDir.isEmpty())
                        ocrResult.errorMessage = resolveErr.isEmpty() ? QStringLiteral("OCR language data not found.") : resolveErr;
                    else
                        ocrResult = COcrEngine::recognize(composited, ocrLanguages, tessdataDir);
                }

                QCoreApplication* app = QCoreApplication::instance();
                if (app == nullptr)
                    return;

                QMetaObject::invokeMethod(
                    app,
                    [self, ocrResult]() {
                        auto* target = self.data();
                        if (target == nullptr)
                            return;
                        if (target->mActiveExports > 0)
                            --target->mActiveExports;
                        target->setExporting(target->mActiveExports > 0);
                        if (ocrResult.success) {
                            QVariantList wordList;
                            wordList.reserve(ocrResult.words.size());
                            for (const SOcrWordBox& word : ocrResult.words) {
                                wordList.push_back(QVariantMap{
                                    {QStringLiteral("text"), word.text},
                                    {QStringLiteral("x"), word.normalizedRect.x()},
                                    {QStringLiteral("y"), word.normalizedRect.y()},
                                    {QStringLiteral("width"), word.normalizedRect.width()},
                                    {QStringLiteral("height"), word.normalizedRect.height()},
                                    {QStringLiteral("lineIndex"), word.lineIndex},
                                    {QStringLiteral("paragraphIndex"), word.paragraphIndex},
                                });
                            }
                            Q_EMIT target->ocrCompleted(ocrResult.text, wordList);
                        } else {
                            Q_EMIT target->failed(ocrResult.errorMessage);
                        }
                    },
                    Qt::QueuedConnection);
            });
            return;
        }

        QThreadPool::globalInstance()->start([self, slices, selection, outPath, action]() {
            const QImage composited = compositeRegion(slices, selection);
            QString      errorMsg;
            bool         ok = false;
            if (composited.isNull())
                errorMsg = QStringLiteral("Failed to composite captured region.");
            else
                ok = writePng(composited, outPath, &errorMsg);

            QCoreApplication* app = QCoreApplication::instance();
            if (app == nullptr)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, ok, outPath, action, errorMsg]() {
                    auto* target = self.data();
                    if (target == nullptr)
                        return;
                    if (target->mActiveExports > 0)
                        --target->mActiveExports;
                    target->setExporting(target->mActiveExports > 0);
                    if (ok)
                        Q_EMIT target->exported(outPath, action);
                    else
                        Q_EMIT target->failed(errorMsg);
                },
                Qt::QueuedConnection);
        });
    }

    void CRegionCaptureExporter::cancelBatch() {
        mBatchActive = false;
        mOcrMode     = false;
        mSlices.clear();
        mSelectionRect = {};
        mOutputPath.clear();
        mAction.clear();
        mOcrLanguages.clear();
    }

    void CRegionCaptureExporter::setExporting(bool value) {
        if (mExporting == value)
            return;
        mExporting = value;
        Q_EMIT exportingChanged();
    }

} // namespace vast::capture
