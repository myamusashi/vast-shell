#include "RegionSelectionController.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <utility>

#include <qcoreapplication.h>
#include <qmetaobject.h>
#include <qpointer.h>
#include <qthreadpool.h>

namespace vast::capture {

    namespace {
        constexpr int               K_EDGE_MARGIN  = 8;
        constexpr int               K_BADGE_GAP    = 8;
        constexpr int               K_TOOLBAR_GAP  = 10;
        constexpr int               K_LOUPE_OFFSET = 20;
        constexpr double            K_SCALE_EPS    = 1e-6;

        [[nodiscard]] constexpr int rectRight(QRect rect) {
            return rect.x() + rect.width();
        }

        [[nodiscard]] constexpr int rectBottom(QRect rect) {
            return rect.y() + rect.height();
        }
    } // namespace

    CRegionSelectionController::CRegionSelectionController(QObject* parent) : QObject(parent), mStoreMutex(std::make_shared<std::mutex>()) {
        startAsyncLoad();
    }

    void CRegionSelectionController::setStoragePathForTesting(const QString& path) {
        ++mLoadGeneration;
        mStore       = CRegionSelectionStore(path);
        mStoreLoaded = false;
        mRememberedRect.reset();
    }

    void CRegionSelectionController::loadFromStoreSync() {
        ++mLoadGeneration;
        const std::scoped_lock lock(*mStoreMutex);
        mRememberedRect = mStore.load();
        mStoreLoaded    = true;
    }

    void CRegionSelectionController::startAsyncLoad() {
        const QPointer<CRegionSelectionController> self(this);
        const QString                              path       = mStore.filePath();
        const quint64                              generation = ++mLoadGeneration;
        auto                                       mutex      = mStoreMutex;

        QThreadPool::globalInstance()->start([self, path, generation, mutex]() {
            std::optional<QRect> loaded;
            {
                const std::scoped_lock      lock(*mutex);
                const CRegionSelectionStore reader(path);
                loaded = reader.load();
            }

            QCoreApplication* app = QCoreApplication::instance();
            if (app == nullptr)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, generation, loaded]() {
                    auto* target = self.data();
                    if (target == nullptr || target->mLoadGeneration != generation)
                        return;
                    if (!target->mStoreLoaded) {
                        target->mRememberedRect = loaded;
                        target->mStoreLoaded    = true;
                        if (target->mSessionOpen && !target->mUserInteractedInSession && !target->hasSelection())
                            target->applyRememberedRect();
                    }
                },
                Qt::QueuedConnection);
        });
    }

    void CRegionSelectionController::open(const QVariantList& screens) {
        mSessionOpen             = true;
        mUserInteractedInSession = false;
        mHasCursor               = false;
        Q_EMIT cursorChanged();

        setScreens(screens);
        setInteractionState(EInteractionMode::Idle, EResizeHandle::None, EResizeHandle::None);
        applyRememberedRect();
    }

    void CRegionSelectionController::setScreens(const QVariantList& screens) {
        mScreens.clear();
        mScreens.reserve(screens.size());

        int minX = std::numeric_limits<int>::max();
        int minY = std::numeric_limits<int>::max();
        int maxX = std::numeric_limits<int>::min();
        int maxY = std::numeric_limits<int>::min();

        for (const QVariant& entry : screens) {
            const QVariantMap map = entry.toMap();
            const int         w   = map.value(QStringLiteral("width")).toInt();
            const int         h   = map.value(QStringLiteral("height")).toInt();
            if (w <= 0 || h <= 0)
                continue;

            const int x      = map.value(QStringLiteral("x")).toInt();
            const int y      = map.value(QStringLiteral("y")).toInt();
            const int physW  = map.value(QStringLiteral("physicalWidth")).toInt();
            const int physH  = map.value(QStringLiteral("physicalHeight")).toInt();
            double    scaleX = map.value(QStringLiteral("scaleX"), map.value(QStringLiteral("scale"), 1.0)).toDouble();
            double    scaleY = map.value(QStringLiteral("scaleY"), map.value(QStringLiteral("scale"), 1.0)).toDouble();

            if (physW > 0 && physH > 0) {
                scaleX = static_cast<double>(physW) / static_cast<double>(w);
                scaleY = static_cast<double>(physH) / static_cast<double>(h);
            }
            if (scaleX <= K_SCALE_EPS)
                scaleX = 1.0;
            if (scaleY <= K_SCALE_EPS)
                scaleY = 1.0;

            SScreenGeometry geom;
            geom.name         = map.value(QStringLiteral("name")).toString();
            geom.logicalRect  = QRect(x, y, w, h);
            geom.scaleX       = scaleX;
            geom.scaleY       = scaleY;
            geom.physicalSize = (physW > 0 && physH > 0) ?
                QSize(physW, physH) :
                QSize(static_cast<int>(std::lround(static_cast<double>(w) * scaleX)), static_cast<int>(std::lround(static_cast<double>(h) * scaleY)));
            mScreens.push_back(std::move(geom));

            minX = std::min(minX, x);
            minY = std::min(minY, y);
            maxX = std::max(maxX, x + w);
            maxY = std::max(maxY, y + h);
        }

        if (mScreens.isEmpty())
            mVirtualBounds = {};
        else
            mVirtualBounds = QRect(minX, minY, maxX - minX, maxY - minY);

        if (hasSelection() && !mVirtualBounds.isEmpty()) {
            if (!intersectsAnyScreen(mRect, K_MIN_SELECTION_SIZE))
                setSelectionRect({});
            else
                setSelectionRect(clampMoveRect(mRect, mRect));
        } else {
            recomputeDerivedMetrics();
            Q_EMIT selectionChanged();
        }
    }

    void CRegionSelectionController::updateScreenMetrics(const QString& name, int physicalWidth, int physicalHeight, int logicalWidth, int logicalHeight) {
        if (name.isEmpty() || physicalWidth <= 0 || physicalHeight <= 0 || logicalWidth <= 0 || logicalHeight <= 0)
            return;

        bool changed = false;
        for (SScreenGeometry& screen : mScreens) {
            if (screen.name != name)
                continue;
            const double newScaleX = static_cast<double>(physicalWidth) / static_cast<double>(logicalWidth);
            const double newScaleY = static_cast<double>(physicalHeight) / static_cast<double>(logicalHeight);
            if (std::abs(screen.scaleX - newScaleX) > K_SCALE_EPS || std::abs(screen.scaleY - newScaleY) > K_SCALE_EPS ||
                screen.physicalSize != QSize(physicalWidth, physicalHeight)) {
                screen.scaleX       = newScaleX;
                screen.scaleY       = newScaleY;
                screen.physicalSize = QSize(physicalWidth, physicalHeight);
                changed             = true;
            }
            break;
        }

        if (changed) {
            recomputeDerivedMetrics();
            Q_EMIT selectionChanged();
        }
    }

    void CRegionSelectionController::applyRememberedRect() {
        if (!mRememberedRect.has_value() || mScreens.isEmpty() || mVirtualBounds.isEmpty()) {
            setSelectionRect({});
            return;
        }

        const QRect saved = *mRememberedRect;
        if (!intersectsAnyScreen(saved, K_MIN_SELECTION_SIZE)) {
            setSelectionRect({});
            return;
        }

        // Clamp saved rectangle within current virtual bounds while keeping its size where possible.
        const int   clampedW = std::min(saved.width(), mVirtualBounds.width());
        const int   clampedH = std::min(saved.height(), mVirtualBounds.height());
        const int   maxLeft  = rectRight(mVirtualBounds) - clampedW;
        const int   maxTop   = rectBottom(mVirtualBounds) - clampedH;
        const int   clampedX = std::clamp(saved.x(), mVirtualBounds.x(), maxLeft);
        const int   clampedY = std::clamp(saved.y(), mVirtualBounds.y(), maxTop);
        const QRect clamped(clampedX, clampedY, clampedW, clampedH);

        if (clamped.width() < K_MIN_SELECTION_SIZE || clamped.height() < K_MIN_SELECTION_SIZE || !intersectsAnyScreen(clamped, K_MIN_SELECTION_SIZE)) {
            setSelectionRect({});
            return;
        }

        setSelectionRect(clamped);
    }

    CRegionSelectionController::EResizeHandle CRegionSelectionController::hitTest(int vx, int vy, int handleRadius) const {
        if (!hasSelection())
            return EResizeHandle::None;

        const int left   = mRect.x();
        const int top    = mRect.y();
        const int right  = rectRight(mRect);
        const int bottom = rectBottom(mRect);
        const int r      = std::max(4, handleRadius);

        // 1. Corners take highest priority; pick closest corner if selection is small.
        struct SCornerCandidate {
            EResizeHandle handle;
            int           x;
            int           y;
        };
        const std::array<SCornerCandidate, 4> corners = {{
            {.handle = EResizeHandle::TopLeft, .x = left, .y = top},
            {.handle = EResizeHandle::TopRight, .x = right, .y = top},
            {.handle = EResizeHandle::BottomLeft, .x = left, .y = bottom},
            {.handle = EResizeHandle::BottomRight, .x = right, .y = bottom},
        }};

        EResizeHandle                         bestCorner     = EResizeHandle::None;
        int                                   bestCornerDist = std::numeric_limits<int>::max();
        for (const auto& corner : corners) {
            const int dx = std::abs(vx - corner.x);
            const int dy = std::abs(vy - corner.y);
            if (dx <= r && dy <= r) {
                const int distSq = dx * dx + dy * dy;
                if (distSq < bestCornerDist) {
                    bestCornerDist = distSq;
                    bestCorner     = corner.handle;
                }
            }
        }
        if (bestCorner != EResizeHandle::None)
            return bestCorner;

        // 2. Edges: keep an interior move zone accessible on small boxes by shrinking inward reach.
        const int     innerReachX = std::min(r, std::max(2, mRect.width() / 4));
        const int     innerReachY = std::min(r, std::max(2, mRect.height() / 4));

        EResizeHandle bestEdge  = EResizeHandle::None;
        int           bestEdgeD = std::numeric_limits<int>::max();

        if (vx >= left - r && vx <= right + r) {
            if (vy >= top - r && vy <= top + innerReachY) {
                const int d = std::abs(vy - top);
                if (d < bestEdgeD) {
                    bestEdgeD = d;
                    bestEdge  = EResizeHandle::Top;
                }
            }
            if (vy >= bottom - innerReachY && vy <= bottom + r) {
                const int d = std::abs(vy - bottom);
                if (d < bestEdgeD) {
                    bestEdgeD = d;
                    bestEdge  = EResizeHandle::Bottom;
                }
            }
        }

        if (vy >= top - r && vy <= bottom + r) {
            if (vx >= left - r && vx <= left + innerReachX) {
                const int d = std::abs(vx - left);
                if (d < bestEdgeD) {
                    bestEdgeD = d;
                    bestEdge  = EResizeHandle::Left;
                }
            }
            if (vx >= right - innerReachX && vx <= right + r) {
                const int d = std::abs(vx - right);
                if (d < bestEdgeD) {
                    bestEdgeD = d;
                    bestEdge  = EResizeHandle::Right;
                }
            }
        }

        if (bestEdge != EResizeHandle::None)
            return bestEdge;

        // 3. Interior -> Move.
        if (vx >= left && vx <= right && vy >= top && vy <= bottom)
            return EResizeHandle::Move;

        return EResizeHandle::None;
    }

    void CRegionSelectionController::pointerPress(int vx, int vy) {
        mUserInteractedInSession = true;
        setCursorPosition(vx, vy);

        const EResizeHandle hit = hitTest(vx, vy);
        mPressX                 = vx;
        mPressY                 = vy;
        mPressRect              = mRect;

        if (hit == EResizeHandle::Move) {
            setInteractionState(EInteractionMode::Moving, EResizeHandle::Move, EResizeHandle::Move);
            return;
        }

        if (hit != EResizeHandle::None) {
            mAnchorLeft   = mRect.x();
            mAnchorTop    = mRect.y();
            mAnchorRight  = rectRight(mRect);
            mAnchorBottom = rectBottom(mRect);
            setInteractionState(EInteractionMode::Resizing, hit, hit);
            return;
        }

        // Pressing outside starts drawing a brand-new selection while remembering prior rect
        // so an accidental click without dragging doesn't erase it.
        mPreCreateRect      = hasSelection() ? mRect : QRect{};
        const QPoint anchor = clampToVirtualBounds(vx, vy);
        mAnchorLeft         = anchor.x();
        mAnchorTop          = anchor.y();
        mAnchorRight        = anchor.x();
        mAnchorBottom       = anchor.y();
        setSelectionRect(QRect(anchor.x(), anchor.y(), 0, 0));
        setInteractionState(EInteractionMode::Creating, EResizeHandle::None, EResizeHandle::None);
    }

    void CRegionSelectionController::pointerMove(int vx, int vy) {
        setCursorPosition(vx, vy);

        if (mInteractionMode == EInteractionMode::Idle) {
            const EResizeHandle hovered = hitTest(vx, vy);
            setInteractionState(EInteractionMode::Idle, EResizeHandle::None, hovered);
            return;
        }

        if (mInteractionMode == EInteractionMode::Creating) {
            const QPoint clamped = clampToVirtualBounds(vx, vy);
            setSelectionRect(normalizedRectFromCorners(mAnchorLeft, mAnchorTop, clamped.x(), clamped.y()));
            return;
        }

        if (mInteractionMode == EInteractionMode::Moving) {
            const int   dx = vx - mPressX;
            const int   dy = vy - mPressY;
            const QRect candidate(mPressRect.x() + dx, mPressRect.y() + dy, mPressRect.width(), mPressRect.height());
            setSelectionRect(clampMoveRect(candidate, mRect));
            return;
        }

        if (mInteractionMode == EInteractionMode::Resizing) {
            const QPoint clamped = clampToVirtualBounds(vx, vy);
            int          x1      = mAnchorLeft;
            int          y1      = mAnchorTop;
            int          x2      = mAnchorRight;
            int          y2      = mAnchorBottom;

            switch (mActiveHandle) {
                case EResizeHandle::TopLeft:
                    x1 = clamped.x();
                    y1 = clamped.y();
                    break;
                case EResizeHandle::Top: y1 = clamped.y(); break;
                case EResizeHandle::TopRight:
                    x2 = clamped.x();
                    y1 = clamped.y();
                    break;
                case EResizeHandle::Right: x2 = clamped.x(); break;
                case EResizeHandle::BottomRight:
                    x2 = clamped.x();
                    y2 = clamped.y();
                    break;
                case EResizeHandle::Bottom: y2 = clamped.y(); break;
                case EResizeHandle::BottomLeft:
                    x1 = clamped.x();
                    y2 = clamped.y();
                    break;
                case EResizeHandle::Left: x1 = clamped.x(); break;
                case EResizeHandle::None:
                case EResizeHandle::Move: break;
            }

            setSelectionRect(normalizedRectFromCorners(x1, y1, x2, y2));
        }
    }

    void CRegionSelectionController::pointerRelease(int vx, int vy) {
        if (mInteractionMode == EInteractionMode::Idle)
            return;

        pointerMove(vx, vy);

        if (mInteractionMode == EInteractionMode::Creating) {
            if (!hasSelection())
                setSelectionRect(mPreCreateRect);
            mPreCreateRect = {};
        } else if (mInteractionMode == EInteractionMode::Resizing && !hasSelection()) {
            // Enforce minimum size if user collapsed the rectangle while resizing.
            int w = std::max(K_MIN_SELECTION_SIZE, mRect.width());
            int h = std::max(K_MIN_SELECTION_SIZE, mRect.height());
            int x = mRect.x();
            int y = mRect.y();
            if (!mVirtualBounds.isEmpty()) {
                w = std::min(w, mVirtualBounds.width());
                h = std::min(h, mVirtualBounds.height());
                x = std::clamp(x, mVirtualBounds.x(), rectRight(mVirtualBounds) - w);
                y = std::clamp(y, mVirtualBounds.y(), rectBottom(mVirtualBounds) - h);
            }
            setSelectionRect(QRect(x, y, w, h));
        }

        const EResizeHandle hovered = hitTest(vx, vy);
        setInteractionState(EInteractionMode::Idle, EResizeHandle::None, hovered);
    }

    void CRegionSelectionController::pointerLeave() {
        if (mInteractionMode != EInteractionMode::Idle)
            return;
        if (mHasCursor) {
            mHasCursor = false;
            Q_EMIT cursorChanged();
        }
        setInteractionState(EInteractionMode::Idle, EResizeHandle::None, EResizeHandle::None);
    }

    void CRegionSelectionController::nudge(int dx, int dy) {
        if (!hasSelection() || (dx == 0 && dy == 0))
            return;

        mUserInteractedInSession = true;
        const QRect candidate(mRect.x() + dx, mRect.y() + dy, mRect.width(), mRect.height());
        setSelectionRect(clampMoveRect(candidate, mRect));
    }

    void CRegionSelectionController::clearSelection() {
        mUserInteractedInSession = true;
        mPreCreateRect           = {};
        setSelectionRect({});
        setInteractionState(EInteractionMode::Idle, EResizeHandle::None, EResizeHandle::None);
    }

    void CRegionSelectionController::commitAndPersist() {
        if (!hasSelection())
            return;

        mRememberedRect = mRect;
        mStoreLoaded    = true;

        const QRect   toSave = mRect;
        const QString path   = mStore.filePath();
        auto          mutex  = mStoreMutex;

        QThreadPool::globalInstance()->start([toSave, path, mutex]() {
            const std::scoped_lock      lock(*mutex);
            const CRegionSelectionStore writer(path);
            (void)writer.save(toSave);
        });
    }

    QRect CRegionSelectionController::screenLocalRect(int screenX, int screenY, int screenWidth, int screenHeight) const {
        if (!hasSelection() || screenWidth <= 0 || screenHeight <= 0)
            return {};

        const QRect screenRect(screenX, screenY, screenWidth, screenHeight);
        const QRect hit = mRect.intersected(screenRect);
        if (hit.isEmpty())
            return {};

        return QRect(hit.x() - screenX, hit.y() - screenY, hit.width(), hit.height());
    }

    QStringList CRegionSelectionController::intersectingScreenNames() const {
        QStringList names;
        if (!hasSelection())
            return names;

        for (const SScreenGeometry& screen : mScreens) {
            if (!mRect.intersected(screen.logicalRect).isEmpty())
                names.push_back(screen.name);
        }
        return names;
    }

    QPoint CRegionSelectionController::computeBadgePosition(QRect localSelection, QSize screenSize, QSize badgeSize) {
        if (screenSize.width() <= 0 || screenSize.height() <= 0)
            return QPoint(K_EDGE_MARGIN, K_EDGE_MARGIN);

        const int maxX = std::max(K_EDGE_MARGIN, screenSize.width() - badgeSize.width() - K_EDGE_MARGIN);
        const int maxY = std::max(K_EDGE_MARGIN, screenSize.height() - badgeSize.height() - K_EDGE_MARGIN);

        const int x = std::clamp(localSelection.x(), K_EDGE_MARGIN, maxX);
        int       y = localSelection.y() - badgeSize.height() - K_BADGE_GAP;

        if (y < K_EDGE_MARGIN) {
            if (localSelection.height() >= badgeSize.height() + K_BADGE_GAP * 3)
                y = localSelection.y() + K_BADGE_GAP;
            else
                y = rectBottom(localSelection) + K_BADGE_GAP;
        }

        y = std::clamp(y, K_EDGE_MARGIN, maxY);
        return QPoint(x, y);
    }

    QPoint CRegionSelectionController::computeToolbarPosition(QRect localSelection, QSize screenSize, QSize toolbarSize, QRect badgeRect) {
        if (screenSize.width() <= 0 || screenSize.height() <= 0)
            return QPoint(K_EDGE_MARGIN, K_EDGE_MARGIN);

        const int maxX = std::max(K_EDGE_MARGIN, screenSize.width() - toolbarSize.width() - K_EDGE_MARGIN);
        const int maxY = std::max(K_EDGE_MARGIN, screenSize.height() - toolbarSize.height() - K_EDGE_MARGIN);

        int       x = std::clamp(localSelection.x() + (localSelection.width() - toolbarSize.width()) / 2, K_EDGE_MARGIN, maxX);
        int       y = rectBottom(localSelection) + K_TOOLBAR_GAP;

        // If below clips off-screen, try above selection.
        if (y > maxY) {
            const int aboveY = localSelection.y() - toolbarSize.height() - K_TOOLBAR_GAP;
            if (aboveY >= K_EDGE_MARGIN) {
                y = aboveY;
                const QRect proposed(x, y, toolbarSize.width(), toolbarSize.height());
                if (!badgeRect.isEmpty() && proposed.intersects(badgeRect)) {
                    const int shiftedX = rectRight(badgeRect) + K_BADGE_GAP;
                    if (shiftedX <= maxX)
                        x = shiftedX;
                    else if (badgeRect.y() - toolbarSize.height() - K_BADGE_GAP >= K_EDGE_MARGIN)
                        y = badgeRect.y() - toolbarSize.height() - K_BADGE_GAP;
                }
            } else {
                // Full-height selection: place neatly inside the bottom of the selection.
                y = std::clamp(rectBottom(localSelection) - toolbarSize.height() - K_TOOLBAR_GAP, K_EDGE_MARGIN, maxY);
            }
        }

        y = std::clamp(y, K_EDGE_MARGIN, maxY);
        return QPoint(x, y);
    }

    QVariantMap CRegionSelectionController::computeLoupeGeometry(int localCursorX, int localCursorY, int screenWidth, int screenHeight, int loupeWidth, int loupeViewportSize,
                                                                 int loupeTotalHeight, int zoom) {
        const int safeZoom = std::max(1, zoom);
        const int maxX     = std::max(K_EDGE_MARGIN, screenWidth - loupeWidth - K_EDGE_MARGIN);
        const int maxY     = std::max(K_EDGE_MARGIN, screenHeight - loupeTotalHeight - K_EDGE_MARGIN);

        int       x = localCursorX + K_LOUPE_OFFSET;
        int       y = localCursorY + K_LOUPE_OFFSET;

        if (x + loupeWidth > screenWidth - K_EDGE_MARGIN)
            x = localCursorX - loupeWidth - K_LOUPE_OFFSET;
        if (y + loupeTotalHeight > screenHeight - K_EDGE_MARGIN)
            y = localCursorY - loupeTotalHeight - K_LOUPE_OFFSET;

        x = std::clamp(x, K_EDGE_MARGIN, maxX);
        y = std::clamp(y, K_EDGE_MARGIN, maxY);

        const double sampleSpan = static_cast<double>(loupeViewportSize) / static_cast<double>(safeZoom);
        const double halfSpan   = sampleSpan / 2.0;
        const double centerX    = static_cast<double>(localCursorX) + 0.5;
        const double centerY    = static_cast<double>(localCursorY) + 0.5;

        const double idealLeft   = centerX - halfSpan;
        const double idealTop    = centerY - halfSpan;
        const double idealRight  = centerX + halfSpan;
        const double idealBottom = centerY + halfSpan;

        const double maxW      = static_cast<double>(std::max(0, screenWidth));
        const double maxH      = static_cast<double>(std::max(0, screenHeight));
        const double srcLeft   = std::clamp(idealLeft, 0.0, maxW);
        const double srcTop    = std::clamp(idealTop, 0.0, maxH);
        const double srcRight  = std::clamp(idealRight, srcLeft, maxW);
        const double srcBottom = std::clamp(idealBottom, srcTop, maxH);

        const double innerX = (srcLeft - idealLeft) * static_cast<double>(safeZoom);
        const double innerY = (srcTop - idealTop) * static_cast<double>(safeZoom);
        const double innerW = (srcRight - srcLeft) * static_cast<double>(safeZoom);
        const double innerH = (srcBottom - srcTop) * static_cast<double>(safeZoom);

        return QVariantMap{
            {QStringLiteral("x"), x},
            {QStringLiteral("y"), y},
            {QStringLiteral("srcX"), srcLeft},
            {QStringLiteral("srcY"), srcTop},
            {QStringLiteral("srcW"), srcRight - srcLeft},
            {QStringLiteral("srcH"), srcBottom - srcTop},
            {QStringLiteral("innerX"), innerX},
            {QStringLiteral("innerY"), innerY},
            {QStringLiteral("innerW"), innerW},
            {QStringLiteral("innerH"), innerH},
        };
    }

    void CRegionSelectionController::recomputeDerivedMetrics() {
        if (!hasSelection()) {
            mOutputPixelWidth  = 0;
            mOutputPixelHeight = 0;
            mToolbarAnchorScreen.clear();
            return;
        }

        double  maxScaleX  = 1.0;
        double  maxScaleY  = 1.0;
        int     hits       = 0;
        double  singleSX   = 1.0;
        double  singleSY   = 1.0;
        bool    fullyInOne = false;

        qint64  bestArea = -1;
        QString bestScreen;

        for (const SScreenGeometry& screen : std::as_const(mScreens)) {
            const QRect hit = mRect.intersected(screen.logicalRect);
            if (hit.isEmpty())
                continue;

            ++hits;
            maxScaleX = std::max(maxScaleX, screen.scaleX);
            maxScaleY = std::max(maxScaleY, screen.scaleY);

            if (hit == mRect) {
                fullyInOne = true;
                singleSX   = screen.scaleX;
                singleSY   = screen.scaleY;
            }

            const qint64 area = static_cast<qint64>(hit.width()) * static_cast<qint64>(hit.height());
            if (area > bestArea) {
                bestArea   = area;
                bestScreen = screen.name;
            }
        }

        if (hits == 1 && fullyInOne) {
            mOutputPixelWidth  = std::max(1, static_cast<int>(std::lround(static_cast<double>(mRect.width()) * singleSX)));
            mOutputPixelHeight = std::max(1, static_cast<int>(std::lround(static_cast<double>(mRect.height()) * singleSY)));
        } else {
            const double targetScale = std::max(maxScaleX, maxScaleY);
            mOutputPixelWidth        = std::max(1, static_cast<int>(std::lround(static_cast<double>(mRect.width()) * targetScale)));
            mOutputPixelHeight       = std::max(1, static_cast<int>(std::lround(static_cast<double>(mRect.height()) * targetScale)));
        }

        mToolbarAnchorScreen = bestScreen;
    }

    void CRegionSelectionController::setSelectionRect(QRect rect) {
        const bool    prevHas    = hasSelection();
        const int     prevOutW   = mOutputPixelWidth;
        const int     prevOutH   = mOutputPixelHeight;
        const QString prevAnchor = mToolbarAnchorScreen;

        if (mRect == rect) {
            recomputeDerivedMetrics();
            if (mOutputPixelWidth != prevOutW || mOutputPixelHeight != prevOutH || mToolbarAnchorScreen != prevAnchor)
                Q_EMIT selectionChanged();
            return;
        }

        mRect = rect;
        recomputeDerivedMetrics();
        if (prevHas || hasSelection() || mOutputPixelWidth != prevOutW || mOutputPixelHeight != prevOutH || mToolbarAnchorScreen != prevAnchor)
            Q_EMIT selectionChanged();
    }

    void CRegionSelectionController::setInteractionState(EInteractionMode mode, EResizeHandle active, EResizeHandle hovered) {
        const EResizeHandle effectiveHandle = (mode == EInteractionMode::Idle) ? hovered : active;
        const int           shape           = (mode == EInteractionMode::Creating) ? static_cast<int>(Qt::CrossCursor) : cursorShapeForHandle(effectiveHandle);

        if (mInteractionMode == mode && mActiveHandle == active && mHoveredHandle == hovered && mCursorShape == shape)
            return;

        mInteractionMode = mode;
        mActiveHandle    = active;
        mHoveredHandle   = hovered;
        mCursorShape     = shape;
        Q_EMIT interactionChanged();
    }

    void CRegionSelectionController::setCursorPosition(int vx, int vy) {
        if (mHasCursor && mCursorX == vx && mCursorY == vy)
            return;
        mHasCursor = true;
        mCursorX   = vx;
        mCursorY   = vy;
        Q_EMIT cursorChanged();
    }

    QRect CRegionSelectionController::clampMoveRect(QRect candidate, QRect fallback) const {
        if (mVirtualBounds.isEmpty())
            return candidate;

        const int   maxLeft = std::max(mVirtualBounds.x(), rectRight(mVirtualBounds) - candidate.width());
        const int   maxTop  = std::max(mVirtualBounds.y(), rectBottom(mVirtualBounds) - candidate.height());
        const int   cx      = std::clamp(candidate.x(), mVirtualBounds.x(), maxLeft);
        const int   cy      = std::clamp(candidate.y(), mVirtualBounds.y(), maxTop);

        const QRect clamped(cx, cy, candidate.width(), candidate.height());
        if (intersectsAnyScreen(clamped, 1))
            return clamped;

        // Axis-independent sliding so dragging along an L-shaped monitor void stays smooth.
        const QRect slideX(cx, fallback.y(), candidate.width(), candidate.height());
        if (intersectsAnyScreen(slideX, 1))
            return slideX;

        const QRect slideY(fallback.x(), cy, candidate.width(), candidate.height());
        if (intersectsAnyScreen(slideY, 1))
            return slideY;

        return fallback;
    }

    QPoint CRegionSelectionController::clampToVirtualBounds(int vx, int vy) const {
        if (mVirtualBounds.isEmpty())
            return QPoint(vx, vy);

        return QPoint(std::clamp(vx, mVirtualBounds.x(), rectRight(mVirtualBounds)), std::clamp(vy, mVirtualBounds.y(), rectBottom(mVirtualBounds)));
    }

    bool CRegionSelectionController::intersectsAnyScreen(QRect rect, int minExtent) const {
        return std::ranges::any_of(mScreens, [rect, minExtent](const SScreenGeometry& screen) {
            const QRect hit = rect.intersected(screen.logicalRect);
            return hit.width() >= minExtent && hit.height() >= minExtent;
        });
    }

    int CRegionSelectionController::cursorShapeForHandle(EResizeHandle handle) {
        switch (handle) {
            case EResizeHandle::Move: return static_cast<int>(Qt::SizeAllCursor);
            case EResizeHandle::TopLeft:
            case EResizeHandle::BottomRight: return static_cast<int>(Qt::SizeFDiagCursor);
            case EResizeHandle::TopRight:
            case EResizeHandle::BottomLeft: return static_cast<int>(Qt::SizeBDiagCursor);
            case EResizeHandle::Top:
            case EResizeHandle::Bottom: return static_cast<int>(Qt::SizeVerCursor);
            case EResizeHandle::Left:
            case EResizeHandle::Right: return static_cast<int>(Qt::SizeHorCursor);
            case EResizeHandle::None: return static_cast<int>(Qt::CrossCursor);
        }
        return static_cast<int>(Qt::CrossCursor);
    }

    QRect CRegionSelectionController::normalizedRectFromCorners(int x1, int y1, int x2, int y2) {
        const int left   = std::min(x1, x2);
        const int top    = std::min(y1, y2);
        const int right  = std::max(x1, x2);
        const int bottom = std::max(y1, y2);
        return QRect(left, top, right - left, bottom - top);
    }

} // namespace vast::capture
