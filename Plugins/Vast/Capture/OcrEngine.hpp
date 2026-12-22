#pragma once

#include <qimage.h>
#include <qstring.h>
#include <qstringlist.h>

#include "CaptureTypes.hpp"

namespace vast::capture {

    // Pure stateless helper for screenshot preprocessing and on-demand OCR via libtesseract's C API.
    // All methods are safe to call on QThreadPool worker threads; no Tesseract instance is retained
    // between calls (zero idle heap overhead).
    class COcrEngine {
      public:
        static constexpr int            K_BORDER_PADDING_PX = 16;

        [[nodiscard]] static QImage     preprocessForOcr(const QImage& input);
        [[nodiscard]] static QString    normalizeRecognizedText(const QString& raw);
        [[nodiscard]] static SOcrResult recognize(const QImage& image, const QStringList& languages, const QString& tessdataDir);
    };

} // namespace vast::capture
