#pragma once

#include <qstring.h>

#include "cpp/utils/utils.h"

struct SImageAnalysis {
    material_color_utilities::Argb sourceColor = 0;
    double                         meanTone    = 50.0;
    bool                           isDark      = true;
};

SImageAnalysis                 analyzeImage(const QString& imagePath, int bitmapSize = 128);
material_color_utilities::Argb quantizeImage(const QString& imagePath, int bitmapSize = 128);
