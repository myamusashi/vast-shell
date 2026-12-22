#pragma once

#include <qimage.h>
#include <qlist.h>
#include <qrect.h>
#include <qsize.h>
#include <qstring.h>

namespace vast::capture {

    struct SScreenGeometry {
        QString name;
        QRect   logicalRect;
        double  scaleX = 1.0;
        double  scaleY = 1.0;
        QSize   physicalSize;
    };

    struct SGrabbedSlice {
        QImage image;
        QRect  screenLogicalRect;
    };

    struct SCaptureExportResult {
        bool    success = false;
        QString outputPath;
        QString action;
        QString errorMessage;
    };

    struct SOcrWordBox {
        QString text;
        QRectF  normalizedRect;
        int     lineIndex      = 0;
        int     paragraphIndex = 0;
    };

    struct SOcrResult {
        bool               success = false;
        QString            text;
        QList<SOcrWordBox> words;
        QString            errorMessage;
    };

    struct SOcrLanguageSpec {
        QString code;
        QString displayName;
    };

} // namespace vast::capture
