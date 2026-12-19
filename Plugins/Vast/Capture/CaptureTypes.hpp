#pragma once

#include <qimage.h>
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

} // namespace vast::capture
