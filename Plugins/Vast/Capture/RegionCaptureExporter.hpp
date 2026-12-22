#pragma once

#include <qimage.h>
#include <qlist.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qrect.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qvariant.h>

#include "CaptureTypes.hpp"

namespace vast::capture {

    // Ownership: QML instantiates CRegionCaptureExporter (QML-owned). addGrabResult()
    // copies the QImage synchronously from QQuickItemGrabResult* and never retains
    // the QML-owned pointer across asynchronous worker boundaries.
    class CRegionCaptureExporter : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(RegionCaptureExporter)

        Q_PROPERTY(bool exporting READ isExporting NOTIFY exportingChanged)

      public:
        explicit CRegionCaptureExporter(QObject* parent = nullptr);
        ~CRegionCaptureExporter() override                               = default;
        CRegionCaptureExporter(const CRegionCaptureExporter&)            = delete;
        CRegionCaptureExporter& operator=(const CRegionCaptureExporter&) = delete;
        CRegionCaptureExporter(CRegionCaptureExporter&&)                 = delete;
        CRegionCaptureExporter& operator=(CRegionCaptureExporter&&)      = delete;

        [[nodiscard]] bool      isExporting() const {
            return mExporting;
        }

        [[nodiscard]] static QImage compositeRegion(const QList<SGrabbedSlice>& slices, QRect selectionLogicalRect);
        [[nodiscard]] static bool   writePng(const QImage& image, const QString& outputPath, QString* errorMessage = nullptr);

        Q_INVOKABLE void            beginBatch(int selectionX, int selectionY, int selectionWidth, int selectionHeight, const QString& outputPath, const QString& action);
        Q_INVOKABLE void            beginOcrBatch(int selectionX, int selectionY, int selectionWidth, int selectionHeight, const QStringList& languages);
        Q_INVOKABLE bool            addGrabResult(QObject* grabResult, int screenX, int screenY, int screenWidth, int screenHeight);
        Q_INVOKABLE void            finalizeBatch();
        Q_INVOKABLE void            cancelBatch();

      Q_SIGNALS:
        void exportingChanged();
        void exported(const QString& outputPath, const QString& action);
        void ocrCompleted(const QString& text, const QVariantList& words);
        void failed(const QString& reason);

      private:
        void                 setExporting(bool value);

        bool                 mBatchActive   = false;
        bool                 mOcrMode       = false;
        bool                 mExporting     = false;
        int                  mActiveExports = 0;
        QRect                mSelectionRect;
        QString              mOutputPath;
        QString              mAction;
        QStringList          mOcrLanguages;
        QList<SGrabbedSlice> mSlices;
    };

} // namespace vast::capture
