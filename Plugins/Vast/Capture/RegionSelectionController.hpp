#pragma once

#include <cstdint>
#include <memory>
#include <mutex>
#include <optional>

#include <qlist.h>
#include <qobject.h>
#include <qpoint.h>
#include <qqmlintegration.h>
#include <qrect.h>
#include <qsize.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qvariant.h>

#include "CaptureTypes.hpp"
#include "RegionSelectionStore.hpp"

namespace vast::capture {

    // Ownership: Instantiated by QML (QML-owned). No raw child pointers are exposed to QML.
    class CRegionSelectionController : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(RegionSelectionController)

        Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
        Q_PROPERTY(int selectionX READ selectionX NOTIFY selectionChanged)
        Q_PROPERTY(int selectionY READ selectionY NOTIFY selectionChanged)
        Q_PROPERTY(int selectionWidth READ selectionWidth NOTIFY selectionChanged)
        Q_PROPERTY(int selectionHeight READ selectionHeight NOTIFY selectionChanged)
        Q_PROPERTY(int outputPixelWidth READ outputPixelWidth NOTIFY selectionChanged)
        Q_PROPERTY(int outputPixelHeight READ outputPixelHeight NOTIFY selectionChanged)
        Q_PROPERTY(QString toolbarAnchorScreen READ toolbarAnchorScreen NOTIFY selectionChanged)

        Q_PROPERTY(EInteractionMode interactionMode READ interactionMode NOTIFY interactionChanged)
        Q_PROPERTY(EResizeHandle activeHandle READ activeHandle NOTIFY interactionChanged)
        Q_PROPERTY(EResizeHandle hoveredHandle READ hoveredHandle NOTIFY interactionChanged)
        Q_PROPERTY(int cursorShape READ cursorShape NOTIFY interactionChanged)

        Q_PROPERTY(bool hasCursor READ hasCursor NOTIFY cursorChanged)
        Q_PROPERTY(int cursorX READ cursorX NOTIFY cursorChanged)
        Q_PROPERTY(int cursorY READ cursorY NOTIFY cursorChanged)

      public:
        enum class EInteractionMode : std::uint8_t {
            Idle = 0,
            Creating,
            Moving,
            Resizing,
        };
        Q_ENUM(EInteractionMode)

        enum class EResizeHandle : std::uint8_t {
            None = 0,
            Move,
            TopLeft,
            Top,
            TopRight,
            Right,
            BottomRight,
            Bottom,
            BottomLeft,
            Left,
        };
        Q_ENUM(EResizeHandle)

        static constexpr int K_MIN_SELECTION_SIZE = 5;
        static constexpr int K_DEFAULT_HANDLE_PX  = 10;

        explicit CRegionSelectionController(QObject* parent = nullptr);
        ~CRegionSelectionController() override                                   = default;
        CRegionSelectionController(const CRegionSelectionController&)            = delete;
        CRegionSelectionController& operator=(const CRegionSelectionController&) = delete;
        CRegionSelectionController(CRegionSelectionController&&)                 = delete;
        CRegionSelectionController& operator=(CRegionSelectionController&&)      = delete;

        // C++ test helpers (not exposed to QML)
        void                               setStoragePathForTesting(const QString& path);
        void                               loadFromStoreSync();
        [[nodiscard]] std::optional<QRect> rememberedRect() const {
            return mRememberedRect;
        }

        [[nodiscard]] bool hasSelection() const {
            return mRect.width() >= K_MIN_SELECTION_SIZE && mRect.height() >= K_MIN_SELECTION_SIZE;
        }
        [[nodiscard]] int selectionX() const {
            return hasSelection() ? mRect.x() : 0;
        }
        [[nodiscard]] int selectionY() const {
            return hasSelection() ? mRect.y() : 0;
        }
        [[nodiscard]] int selectionWidth() const {
            return hasSelection() ? mRect.width() : 0;
        }
        [[nodiscard]] int selectionHeight() const {
            return hasSelection() ? mRect.height() : 0;
        }
        [[nodiscard]] int outputPixelWidth() const {
            return mOutputPixelWidth;
        }
        [[nodiscard]] int outputPixelHeight() const {
            return mOutputPixelHeight;
        }
        [[nodiscard]] QString toolbarAnchorScreen() const {
            return mToolbarAnchorScreen;
        }

        [[nodiscard]] EInteractionMode interactionMode() const {
            return mInteractionMode;
        }
        [[nodiscard]] EResizeHandle activeHandle() const {
            return mActiveHandle;
        }
        [[nodiscard]] EResizeHandle hoveredHandle() const {
            return mHoveredHandle;
        }
        [[nodiscard]] int cursorShape() const {
            return mCursorShape;
        }

        [[nodiscard]] bool hasCursor() const {
            return mHasCursor;
        }
        [[nodiscard]] int cursorX() const {
            return mCursorX;
        }
        [[nodiscard]] int cursorY() const {
            return mCursorY;
        }

        Q_INVOKABLE void          open(const QVariantList& screens);
        Q_INVOKABLE void          setScreens(const QVariantList& screens);
        Q_INVOKABLE void          updateScreenMetrics(const QString& name, int physicalWidth, int physicalHeight, int logicalWidth, int logicalHeight);

        [[nodiscard]] Q_INVOKABLE vast::capture::CRegionSelectionController::EResizeHandle hitTest(int vx, int vy, int handleRadius = K_DEFAULT_HANDLE_PX) const;
        Q_INVOKABLE void                                                                   pointerPress(int vx, int vy);
        Q_INVOKABLE void                                                                   pointerMove(int vx, int vy);
        Q_INVOKABLE void                                                                   pointerRelease(int vx, int vy);
        Q_INVOKABLE void                                                                   pointerLeave();

        Q_INVOKABLE void                                                                   nudge(int dx, int dy);
        Q_INVOKABLE void                                                                   clearSelection();
        Q_INVOKABLE void                                                                   commitAndPersist();

        [[nodiscard]] Q_INVOKABLE QRect                                                    screenLocalRect(int screenX, int screenY, int screenWidth, int screenHeight) const;
        [[nodiscard]] Q_INVOKABLE QStringList                                              intersectingScreenNames() const;

        [[nodiscard]] Q_INVOKABLE static QPoint                                            computeBadgePosition(QRect localSelection, QSize screenSize, QSize badgeSize);
        [[nodiscard]] Q_INVOKABLE static QPoint      computeToolbarPosition(QRect localSelection, QSize screenSize, QSize toolbarSize, QRect badgeRect);
        [[nodiscard]] Q_INVOKABLE static QVariantMap computeLoupeGeometry(int localCursorX, int localCursorY, int screenWidth, int screenHeight, int loupeWidth,
                                                                          int loupeViewportSize, int loupeTotalHeight, int zoom);

      Q_SIGNALS:
        void selectionChanged();
        void interactionChanged();
        void cursorChanged();

      private:
        void                        startAsyncLoad();
        void                        applyRememberedRect();
        void                        recomputeDerivedMetrics();
        void                        setSelectionRect(QRect rect);
        void                        setInteractionState(EInteractionMode mode, EResizeHandle active, EResizeHandle hovered);
        void                        setCursorPosition(int vx, int vy);
        [[nodiscard]] QRect         clampMoveRect(QRect candidate, QRect fallback) const;
        [[nodiscard]] QPoint        clampToVirtualBounds(int vx, int vy) const;
        [[nodiscard]] bool          intersectsAnyScreen(QRect rect, int minExtent = 1) const;
        [[nodiscard]] static int    cursorShapeForHandle(EResizeHandle handle);
        [[nodiscard]] static QRect  normalizedRectFromCorners(int x1, int y1, int x2, int y2);

        CRegionSelectionStore       mStore;
        std::shared_ptr<std::mutex> mStoreMutex;
        quint64                     mLoadGeneration          = 0;
        bool                        mStoreLoaded             = false;
        bool                        mSessionOpen             = false;
        bool                        mUserInteractedInSession = false;

        QList<SScreenGeometry>      mScreens;
        QRect                       mVirtualBounds;

        std::optional<QRect>        mRememberedRect;
        QRect                       mRect;
        QRect                       mPreCreateRect;
        QRect                       mPressRect;
        int                         mOutputPixelWidth  = 0;
        int                         mOutputPixelHeight = 0;
        QString                     mToolbarAnchorScreen;

        EInteractionMode            mInteractionMode = EInteractionMode::Idle;
        EResizeHandle               mActiveHandle    = EResizeHandle::None;
        EResizeHandle               mHoveredHandle   = EResizeHandle::None;
        int                         mCursorShape     = static_cast<int>(Qt::CrossCursor);

        int                         mPressX       = 0;
        int                         mPressY       = 0;
        int                         mAnchorLeft   = 0;
        int                         mAnchorTop    = 0;
        int                         mAnchorRight  = 0;
        int                         mAnchorBottom = 0;

        bool                        mHasCursor = false;
        int                         mCursorX   = 0;
        int                         mCursorY   = 0;
    };

} // namespace vast::capture
