#include "OcrEngine.hpp"

#include <algorithm>
#include <cstdint>
#include <memory>
#include <span>

#include <qbytearray.h>
#include <qcolor.h>
#include <qpainter.h>
#include <tesseract/capi.h>

namespace vast::capture {

    namespace {
        constexpr int K_UPSCALE_MAX_WIDTH  = 1200;
        constexpr int K_UPSCALE_MAX_HEIGHT = 600;
        constexpr int K_SMALL_HEIGHT_PX    = 120;
        constexpr int K_MAX_SCALED_EDGE_PX = 4096;
        constexpr int K_SOURCE_PPI         = 300;
        constexpr int K_DARK_LUMA_CUTOFF   = 128;

        struct STessHandleDeleter {
            void operator()(TessBaseAPI* handle) const noexcept {
                if (handle != nullptr) {
                    TessBaseAPIEnd(handle);
                    TessBaseAPIDelete(handle);
                }
            }
        };

        struct STessTextDeleter {
            void operator()(char* text) const noexcept {
                if (text != nullptr)
                    TessDeleteText(text);
            }
        };

        struct STessResultIterDeleter {
            void operator()(TessResultIterator* iter) const noexcept {
                if (iter != nullptr)
                    TessResultIteratorDelete(iter);
            }
        };

        using TessHandlePtr     = std::unique_ptr<TessBaseAPI, STessHandleDeleter>;
        using TessTextPtr       = std::unique_ptr<char, STessTextDeleter>;
        using TessResultIterPtr = std::unique_ptr<TessResultIterator, STessResultIterDeleter>;

        struct SPreprocessOutput {
            QImage image;
            QSize  originalSize;
            double scaleFactor = 1.0;
            int    paddingPx   = 0;
        };

        [[nodiscard]] QImage flattenAlpha(const QImage& input) {
            if (!input.hasAlphaChannel())
                return input;

            QImage opaque(input.size(), QImage::Format_RGB32);
            opaque.fill(Qt::white);
            QPainter painter(&opaque);
            painter.drawImage(0, 0, input);
            painter.end();
            return opaque;
        }

        [[nodiscard]] double computeMeanLuminance(const QImage& gray) {
            const int width  = gray.width();
            const int height = gray.height();
            if (width <= 0 || height <= 0)
                return 255.0;

            std::uint64_t sum = 0;
            for (int y = 0; y < height; ++y) {
                const auto row = std::span<const uchar>(gray.constScanLine(y), static_cast<std::size_t>(width));
                for (const uchar pixel : row)
                    sum += pixel;
            }

            const std::uint64_t totalPixels = static_cast<std::uint64_t>(width) * static_cast<std::uint64_t>(height);
            return static_cast<double>(sum) / static_cast<double>(totalPixels);
        }

        [[nodiscard]] SPreprocessOutput preprocessDetailed(const QImage& input) {
            SPreprocessOutput result;
            if (input.isNull() || input.width() <= 0 || input.height() <= 0)
                return result;

            result.originalSize = input.size();
            QImage gray         = flattenAlpha(input).convertToFormat(QImage::Format_Grayscale8);
            if (gray.isNull())
                return result;

            // Tesseract LSTM recognizes dark text on a light background far more reliably
            // than light text on dark terminal/UI backgrounds.
            if (computeMeanLuminance(gray) < static_cast<double>(K_DARK_LUMA_CUTOFF)) {
                const int width  = gray.width();
                const int height = gray.height();
                for (int y = 0; y < height; ++y) {
                    const auto row = std::span<uchar>(gray.scanLine(y), static_cast<std::size_t>(width));
                    for (uchar& pixel : row)
                        pixel = static_cast<uchar>(255u - pixel);
                }
            }

            // Upscale small/low-DPI screen crops 2x so small UI fonts meet LSTM character-height expectations.
            const bool shouldUpscale = (gray.width() < K_UPSCALE_MAX_WIDTH && gray.height() < K_UPSCALE_MAX_HEIGHT) || gray.height() < K_SMALL_HEIGHT_PX;
            if (shouldUpscale && gray.width() * 2 <= K_MAX_SCALED_EDGE_PX && gray.height() * 2 <= K_MAX_SCALED_EDGE_PX) {
                gray               = gray.scaled(gray.width() * 2, gray.height() * 2, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
                result.scaleFactor = 2.0;
            }

            if (gray.format() != QImage::Format_Grayscale8)
                gray = gray.convertToFormat(QImage::Format_Grayscale8);

            // Add white border padding so characters touching selection edges are not dropped.
            const int paddedW = gray.width() + COcrEngine::K_BORDER_PADDING_PX * 2;
            const int paddedH = gray.height() + COcrEngine::K_BORDER_PADDING_PX * 2;
            QImage    padded(paddedW, paddedH, QImage::Format_Grayscale8);
            padded.fill(Qt::white);

            QPainter painter(&padded);
            painter.drawImage(COcrEngine::K_BORDER_PADDING_PX, COcrEngine::K_BORDER_PADDING_PX, gray);
            painter.end();

            result.paddingPx = COcrEngine::K_BORDER_PADDING_PX;
            result.image     = std::move(padded);
            return result;
        }
    } // namespace

    QImage COcrEngine::preprocessForOcr(const QImage& input) {
        return preprocessDetailed(input).image;
    }

    QString COcrEngine::normalizeRecognizedText(const QString& raw) {
        if (raw.isEmpty())
            return {};

        QString normalized = raw;
        normalized.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
        normalized.replace(QLatin1Char('\r'), QLatin1Char('\n'));

        const QStringList rawLines = normalized.split(QLatin1Char('\n'));
        QStringList       cleanedLines;
        cleanedLines.reserve(rawLines.size());

        bool previousBlank = false;
        for (const QString& line : rawLines) {
            qsizetype end = line.size();
            while (end > 0 && line.at(end - 1).isSpace())
                --end;

            const QString trimmedRight = line.left(end);
            const bool    isBlank      = trimmedRight.trimmed().isEmpty();
            if (isBlank) {
                if (!cleanedLines.isEmpty() && !previousBlank)
                    cleanedLines.push_back(QString{});
                previousBlank = true;
            } else {
                cleanedLines.push_back(trimmedRight);
                previousBlank = false;
            }
        }

        while (!cleanedLines.isEmpty() && cleanedLines.last().isEmpty())
            cleanedLines.removeLast();

        return cleanedLines.join(QLatin1Char('\n')).trimmed();
    }

    SOcrResult COcrEngine::recognize(const QImage& image, const QStringList& languages, const QString& tessdataDir) {
        SOcrResult out;

        if (image.isNull() || image.width() <= 0 || image.height() <= 0) {
            out.errorMessage = QStringLiteral("Cannot run OCR on an empty image.");
            return out;
        }

        QStringList cleanLangs;
        cleanLangs.reserve(languages.size());
        for (const QString& rawLang : languages) {
            const QString trimmed = rawLang.trimmed();
            if (!trimmed.isEmpty() && !cleanLangs.contains(trimmed))
                cleanLangs.push_back(trimmed);
        }
        if (cleanLangs.isEmpty())
            cleanLangs.push_back(QStringLiteral("eng"));

        const SPreprocessOutput prep = preprocessDetailed(image);
        if (prep.image.isNull()) {
            out.errorMessage = QStringLiteral("Failed to preprocess image for OCR.");
            return out;
        }

        const TessHandlePtr handle(TessBaseAPICreate());
        if (!handle) {
            out.errorMessage = QStringLiteral("Failed to allocate Tesseract OCR engine.");
            return out;
        }

        const QByteArray datapathUtf8 = tessdataDir.isEmpty() ? QByteArray{} : tessdataDir.toUtf8();
        const char*      datapathPtr  = datapathUtf8.isEmpty() ? nullptr : datapathUtf8.constData();
        const QByteArray langSpecUtf8 = cleanLangs.join(QLatin1Char('+')).toUtf8();

        int              initStatus = TessBaseAPIInit2(handle.get(), datapathPtr, langSpecUtf8.constData(), tesseract::OEM_LSTM_ONLY);
        if (initStatus != 0)
            initStatus = TessBaseAPIInit2(handle.get(), datapathPtr, langSpecUtf8.constData(), tesseract::OEM_DEFAULT);

        if (initStatus != 0) {
            out.errorMessage = QStringLiteral("Failed to initialize Tesseract OCR for language(s): %1").arg(cleanLangs.join(QLatin1Char('+')));
            return out;
        }

        TessBaseAPISetPageSegMode(handle.get(), tesseract::PSM_AUTO);
        TessBaseAPISetImage(handle.get(), prep.image.constBits(), prep.image.width(), prep.image.height(), 1, static_cast<int>(prep.image.bytesPerLine()));
        TessBaseAPISetSourceResolution(handle.get(), K_SOURCE_PPI);

        if (TessBaseAPIRecognize(handle.get(), nullptr) != 0) {
            out.errorMessage = QStringLiteral("Tesseract OCR recognition failed.");
            return out;
        }

        const TessTextPtr rawText(TessBaseAPIGetUTF8Text(handle.get()));
        if (!rawText) {
            out.errorMessage = QStringLiteral("Tesseract OCR failed to extract text.");
            return out;
        }

        // Extract word-level bounding boxes mapped back to [0..1] of the original input QImage.
        const TessResultIterPtr iter(TessBaseAPIGetIterator(handle.get()));
        if (iter) {
            const TessPageIterator* pageIter = TessResultIteratorGetPageIteratorConst(iter.get());
            const auto              origW    = static_cast<double>(prep.originalSize.width());
            const auto              origH    = static_cast<double>(prep.originalSize.height());
            const double            scale    = prep.scaleFactor > 0.0 ? prep.scaleFactor : 1.0;
            const auto              pad      = static_cast<double>(prep.paddingPx);

            int                     lineIdx      = -1;
            int                     paragraphIdx = -1;
            bool                    firstWord    = true;

            do {
                if (pageIter != nullptr) {
                    if (firstWord || TessPageIteratorIsAtBeginningOf(pageIter, tesseract::RIL_PARA) != 0)
                        ++paragraphIdx;
                    if (firstWord || TessPageIteratorIsAtBeginningOf(pageIter, tesseract::RIL_TEXTLINE) != 0)
                        ++lineIdx;
                }
                firstWord = false;

                const TessTextPtr wordRaw(TessResultIteratorGetUTF8Text(iter.get(), tesseract::RIL_WORD));
                if (!wordRaw)
                    continue;
                const QString wordText = QString::fromUtf8(wordRaw.get()).trimmed();
                if (wordText.isEmpty() || pageIter == nullptr)
                    continue;

                int left   = 0;
                int top    = 0;
                int right  = 0;
                int bottom = 0;
                if (TessPageIteratorBoundingBox(pageIter, tesseract::RIL_WORD, &left, &top, &right, &bottom) == 0)
                    continue;

                const double x1 = std::clamp((static_cast<double>(left) - pad) / scale, 0.0, origW);
                const double y1 = std::clamp((static_cast<double>(top) - pad) / scale, 0.0, origH);
                const double x2 = std::clamp((static_cast<double>(right) - pad) / scale, x1, origW);
                const double y2 = std::clamp((static_cast<double>(bottom) - pad) / scale, y1, origH);
                if (x2 <= x1 || y2 <= y1)
                    continue;

                out.words.push_back(SOcrWordBox{
                    .text           = wordText,
                    .normalizedRect = QRectF(x1 / origW, y1 / origH, (x2 - x1) / origW, (y2 - y1) / origH),
                    .lineIndex      = std::max(0, lineIdx),
                    .paragraphIndex = std::max(0, paragraphIdx),
                });
            } while (TessResultIteratorNext(iter.get(), tesseract::RIL_WORD) != 0);
        }

        out.success = true;
        out.text    = normalizeRecognizedText(QString::fromUtf8(rawText.get()));
        return out;
    }

} // namespace vast::capture
