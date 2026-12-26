#pragma once

#include <cstdint>
#include <memory>
#include <mutex>

#include <qcolor.h>
#include <qhash.h>
#include <qimage.h>
#include <qlist.h>
#include <qobject.h>
#include <qpoint.h>
#include <qqmlintegration.h>
#include <qrect.h>
#include <qstring.h>
#include <qvariant.h>

#include "ColorPickerFormatter.hpp"
#include "ColorPickerStore.hpp"

namespace vast::capture {

    // Ownership: Instantiated by QML (QML-owned). Copies QImage synchronously from
    // QQuickItemGrabResult* and releases screen buffers immediately on close().
    class CColorPickerController : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(ColorPickerController)

        Q_PROPERTY(bool hasSample READ hasSample NOTIFY sampleChanged)
        Q_PROPERTY(QString activeScreenName READ activeScreenName NOTIFY sampleChanged)
        Q_PROPERTY(double localCursorX READ localCursorX NOTIFY sampleChanged)
        Q_PROPERTY(double localCursorY READ localCursorY NOTIFY sampleChanged)
        Q_PROPERTY(int pixelX READ pixelX NOTIFY sampleChanged)
        Q_PROPERTY(int pixelY READ pixelY NOTIFY sampleChanged)
        Q_PROPERTY(QColor hoveredColor READ hoveredColor NOTIFY sampleChanged)
        Q_PROPERTY(QString formattedColor READ formattedColor NOTIFY sampleChanged)
        Q_PROPERTY(QString hexColor READ hexColor NOTIFY sampleChanged)
        Q_PROPERTY(QString rgbSummary READ rgbSummary NOTIFY sampleChanged)
        Q_PROPERTY(QString secondarySummary READ secondarySummary NOTIFY sampleChanged)
        Q_PROPERTY(bool isLightColor READ isLightColor NOTIFY sampleChanged)
        Q_PROPERTY(int gridRadius READ gridRadius NOTIFY sampleChanged)
        Q_PROPERTY(int gridDimension READ gridDimension NOTIFY sampleChanged)
        Q_PROPERTY(int sampleRevision READ sampleRevision NOTIFY sampleChanged)

        Q_PROPERTY(EFormat format READ format NOTIFY formatChanged)
        Q_PROPERTY(QString formatLabel READ formatLabel NOTIFY formatChanged)
        Q_PROPERTY(QString formatKey READ formatKey NOTIFY formatChanged)

        Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)
        Q_PROPERTY(QString latestColorFormatted READ latestColorFormatted NOTIFY historyChanged)
        Q_PROPERTY(QString latestColorHex READ latestColorHex NOTIFY historyChanged)

      public:
        enum class EFormat : std::uint8_t {
            Hex = 0,
            Rgb,
            Hsl,
            Hsv,
            Oklch,
        };
        Q_ENUM(EFormat)

        static constexpr int K_MIN_GRID_RADIUS     = 3;
        static constexpr int K_DEFAULT_GRID_RADIUS = 5;
        static constexpr int K_MAX_GRID_RADIUS     = 10;

        explicit CColorPickerController(QObject* parent = nullptr);
        ~CColorPickerController() override                               = default;
        CColorPickerController(const CColorPickerController&)            = delete;
        CColorPickerController(CColorPickerController&&)                 = delete;
        CColorPickerController& operator=(const CColorPickerController&) = delete;
        CColorPickerController& operator=(CColorPickerController&&)      = delete;

        // C++ test helpers (not exposed to QML)
        void               setStoragePathForTesting(const QString& path);
        void               loadFromStoreSync();
        void               setSwatchDirectoryForTesting(const QString& dirPath);
        bool               registerScreenImageForTesting(const QString& screenName, const QImage& image, int screenX, int screenY, int screenWidth, int screenHeight);

        [[nodiscard]] bool hasSample() const {
            return mHasSample;
        }
        [[nodiscard]] QString activeScreenName() const {
            return mActiveScreenName;
        }
        [[nodiscard]] double localCursorX() const {
            return mLocalCursorX;
        }
        [[nodiscard]] double localCursorY() const {
            return mLocalCursorY;
        }
        [[nodiscard]] int pixelX() const {
            return mPixelX;
        }
        [[nodiscard]] int pixelY() const {
            return mPixelY;
        }
        [[nodiscard]] QColor hoveredColor() const {
            return mHoveredColor;
        }
        [[nodiscard]] QString formattedColor() const {
            return mFormattedColor;
        }
        [[nodiscard]] QString hexColor() const {
            return mHexColor;
        }
        [[nodiscard]] QString rgbSummary() const {
            return mRgbSummary;
        }
        [[nodiscard]] QString secondarySummary() const {
            return mSecondarySummary;
        }
        [[nodiscard]] bool isLightColor() const {
            return mIsLightColor;
        }
        [[nodiscard]] int gridRadius() const {
            return mGridRadius;
        }
        [[nodiscard]] int gridDimension() const {
            return mGridRadius * 2 + 1;
        }
        [[nodiscard]] int sampleRevision() const {
            return mSampleRevision;
        }

        [[nodiscard]] EFormat format() const {
            return static_cast<EFormat>(mFormat);
        }
        [[nodiscard]] QString formatLabel() const {
            return CColorPickerFormatter::formatLabel(mFormat);
        }
        [[nodiscard]] QString formatKey() const {
            return CColorPickerFormatter::formatKey(mFormat);
        }

        [[nodiscard]] QVariantList history() const;
        [[nodiscard]] QString      latestColorFormatted() const;
        [[nodiscard]] QString      latestColorHex() const;

        // Builds the exact (2*gridRadius+1)x(2*gridRadius+1) pixel patch centered on the current pixel.
        [[nodiscard]] QImage                    samplePatch() const;

        Q_INVOKABLE void                        open(const QString& formatOverride = {});
        Q_INVOKABLE void                        close();
        Q_INVOKABLE bool                        registerScreenGrab(const QString& screenName, QObject* grabResult, int screenX, int screenY, int screenWidth, int screenHeight);

        Q_INVOKABLE void                        pointerMove(const QString& screenName, double localX, double localY);
        Q_INVOKABLE void                        pointerLeave(const QString& screenName);
        Q_INVOKABLE void                        nudge(int dxPixels, int dyPixels);

        Q_INVOKABLE void                        zoomIn();
        Q_INVOKABLE void                        zoomOut();
        Q_INVOKABLE void                        setGridRadius(int radius);

        Q_INVOKABLE void                        cycleFormat(int delta = 1);
        Q_INVOKABLE void                        setFormat(vast::capture::CColorPickerController::EFormat format);
        Q_INVOKABLE void                        setFormatByName(const QString& name);

        Q_INVOKABLE bool                        pickCurrentColor();
        Q_INVOKABLE bool                        recopyHistoryEntry(int index);
        Q_INVOKABLE bool                        copyHistoryEntryAsFormat(int index, const QString& formatKey);

        [[nodiscard]] Q_INVOKABLE static QPoint computeLoupePosition(double localCursorX, double localCursorY, int screenWidth, int screenHeight, int loupeWidth, int loupeHeight);

      Q_SIGNALS:
        void sampleChanged();
        void formatChanged();
        void historyChanged();
        void colorPicked(const QString& formatted, const QString& hex, const QColor& color);
        void notificationReady(const QString& formatted, const QString& hex, const QString& swatchPath);

      private:
        struct SScreenColorBuffer {
            QImage image;
            QRect  logicalRect;
            double scaleX = 1.0;
            double scaleY = 1.0;
        };

        void                                    startAsyncLoad();
        void                                    persistStateAsync();
        void                                    applyFormatInternal(EColorPickerFormat newFormat, bool persist);
        void                                    updateSampleFromPixel(const QString& screenName, int pixelX, int pixelY, double localX, double localY);
        void                                    refreshFormattedOutputs();
        void                                    commitPickedEntry(const QColor& color, const QString& formatted, const QString& hex, EColorPickerFormat format);
        void                                    dispatchSwatchNotification(const QColor& color, const QString& formatted, const QString& hex);
        [[nodiscard]] static EColorPickerFormat toInternalFormat(EFormat format);
        [[nodiscard]] QString                   resolveSwatchDirectory() const;

        CColorPickerStore                       mStore;
        std::shared_ptr<std::mutex>             mStoreMutex;
        quint64                                 mLoadGeneration         = 0;
        bool                                    mStoreLoaded            = false;
        bool                                    mFormatModifiedByCaller = false;
        bool                                    mHistoryModified        = false;
        bool                                    mSessionOpen            = false;

        QString                                 mSwatchDirOverride;
        QHash<QString, SScreenColorBuffer>      mScreenBuffers;

        EColorPickerFormat                      mFormat = EColorPickerFormat::Hex;
        QList<SColorHistoryEntry>               mHistory;

        bool                                    mHasSample = false;
        QString                                 mActiveScreenName;
        double                                  mLocalCursorX = 0.0;
        double                                  mLocalCursorY = 0.0;
        int                                     mPixelX       = 0;
        int                                     mPixelY       = 0;
        QColor                                  mHoveredColor;
        QString                                 mFormattedColor;
        QString                                 mHexColor;
        QString                                 mRgbSummary;
        QString                                 mSecondarySummary;
        bool                                    mIsLightColor   = false;
        int                                     mGridRadius     = K_DEFAULT_GRID_RADIUS;
        int                                     mSampleRevision = 0;
    };

} // namespace vast::capture
