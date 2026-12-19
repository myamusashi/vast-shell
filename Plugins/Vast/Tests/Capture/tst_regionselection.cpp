#include <qcolor.h>
#include <qdir.h>
#include <qfile.h>
#include <qrect.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qthreadpool.h>
#include <qvariant.h>

#include "RegionSelectionController.hpp"
#include "RegionSelectionStore.hpp"

using namespace vast::capture;

namespace {

    QVariantMap makeScreen(const QString& name, int x, int y, int w, int h, double scale = 1.0, int physW = 0, int physH = 0) {
        QVariantMap map;
        map.insert(QStringLiteral("name"), name);
        map.insert(QStringLiteral("x"), x);
        map.insert(QStringLiteral("y"), y);
        map.insert(QStringLiteral("width"), w);
        map.insert(QStringLiteral("height"), h);
        map.insert(QStringLiteral("scale"), scale);
        if (physW > 0)
            map.insert(QStringLiteral("physicalWidth"), physW);
        if (physH > 0)
            map.insert(QStringLiteral("physicalHeight"), physH);
        return map;
    }

} // namespace

class TstRegionSelection final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void storeRoundTripAndCorruption() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString         path = dir.filePath(QStringLiteral("state/region.json"));
        CRegionSelectionStore store(path);

        // Missing file -> nullopt, no error
        QString err;
        QVERIFY(!store.load(&err).has_value());
        QVERIFY(err.isEmpty());

        // Empty rect rejected
        QVERIFY(!store.save(QRect(10, 10, 0, 50), &err));
        QVERIFY(!err.isEmpty());

        // Valid save & load (including negative coordinates)
        err.clear();
        const QRect expected(-420, 80, 640, 360);
        QVERIFY(store.save(expected, &err));
        QVERIFY(err.isEmpty());

        const auto loaded = store.load(&err);
        QVERIFY(loaded.has_value());
        QCOMPARE(*loaded, expected);

        // Corrupt JSON handled cleanly
        QFile corrupt(path);
        QVERIFY(corrupt.open(QIODevice::WriteOnly | QIODevice::Truncate));
        corrupt.write("{ not json");
        corrupt.close();

        QVERIFY(!store.load(&err).has_value());
        QVERIFY(!err.isEmpty());
    }

    void createMoveAndAccidentalClickPreservesSelection() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        CRegionSelectionController ctrl;
        ctrl.setStoragePathForTesting(dir.filePath(QStringLiteral("region.json")));
        ctrl.loadFromStoreSync();

        const QVariantList screens = {
            makeScreen(QStringLiteral("DP-1"), 0, 0, 1920, 1080, 1.0),
        };
        ctrl.open(screens);
        QVERIFY(!ctrl.hasSelection());

        // Drag a new selection (bottom-right to top-left to test normalization)
        ctrl.pointerPress(500, 400);
        QCOMPARE(ctrl.interactionMode(), CRegionSelectionController::EInteractionMode::Creating);
        ctrl.pointerMove(100, 150);
        ctrl.pointerRelease(100, 150);

        QVERIFY(ctrl.hasSelection());
        QCOMPARE(ctrl.selectionX(), 100);
        QCOMPARE(ctrl.selectionY(), 150);
        QCOMPARE(ctrl.selectionWidth(), 400);
        QCOMPARE(ctrl.selectionHeight(), 250);
        QCOMPARE(ctrl.interactionMode(), CRegionSelectionController::EInteractionMode::Idle);

        // Accidental single click outside must restore previous selection instead of erasing it
        ctrl.pointerPress(900, 900);
        ctrl.pointerRelease(902, 901);
        QVERIFY(ctrl.hasSelection());
        QCOMPARE(ctrl.selectionX(), 100);
        QCOMPARE(ctrl.selectionY(), 150);
        QCOMPARE(ctrl.selectionWidth(), 400);
        QCOMPARE(ctrl.selectionHeight(), 250);

        // Move interior and clamp against screen edge
        QCOMPARE(ctrl.hitTest(250, 250), CRegionSelectionController::EResizeHandle::Move);
        ctrl.pointerPress(250, 250);
        QCOMPARE(ctrl.interactionMode(), CRegionSelectionController::EInteractionMode::Moving);
        ctrl.pointerMove(2500, 2000);
        ctrl.pointerRelease(2500, 2000);

        QCOMPARE(ctrl.selectionX(), 1920 - 400);
        QCOMPARE(ctrl.selectionY(), 1080 - 250);
        QCOMPARE(ctrl.selectionWidth(), 400);
        QCOMPARE(ctrl.selectionHeight(), 250);
    }

    void hitTestPriorityAndResizeWithEdgeFlip() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        CRegionSelectionController ctrl;
        ctrl.setStoragePathForTesting(dir.filePath(QStringLiteral("region.json")));
        ctrl.loadFromStoreSync();
        ctrl.open({makeScreen(QStringLiteral("DP-1"), 0, 0, 1920, 1080, 1.0)});

        ctrl.pointerPress(200, 200);
        ctrl.pointerMove(600, 500);
        ctrl.pointerRelease(600, 500);

        QCOMPARE(ctrl.hitTest(200, 200), CRegionSelectionController::EResizeHandle::TopLeft);
        QCOMPARE(ctrl.hitTest(600, 200), CRegionSelectionController::EResizeHandle::TopRight);
        QCOMPARE(ctrl.hitTest(200, 500), CRegionSelectionController::EResizeHandle::BottomLeft);
        QCOMPARE(ctrl.hitTest(600, 500), CRegionSelectionController::EResizeHandle::BottomRight);
        QCOMPARE(ctrl.hitTest(400, 200), CRegionSelectionController::EResizeHandle::Top);
        QCOMPARE(ctrl.hitTest(400, 500), CRegionSelectionController::EResizeHandle::Bottom);
        QCOMPARE(ctrl.hitTest(200, 350), CRegionSelectionController::EResizeHandle::Left);
        QCOMPARE(ctrl.hitTest(600, 350), CRegionSelectionController::EResizeHandle::Right);
        QCOMPARE(ctrl.hitTest(400, 350), CRegionSelectionController::EResizeHandle::Move);
        QCOMPARE(ctrl.hitTest(50, 50), CRegionSelectionController::EResizeHandle::None);

        // Flip TopLeft handle past BottomRight -> smoothly crosses opposite edges
        ctrl.pointerPress(200, 200);
        QCOMPARE(ctrl.interactionMode(), CRegionSelectionController::EInteractionMode::Resizing);
        ctrl.pointerMove(800, 700);
        ctrl.pointerRelease(800, 700);

        QCOMPARE(ctrl.selectionX(), 600);
        QCOMPARE(ctrl.selectionY(), 500);
        QCOMPARE(ctrl.selectionWidth(), 200);
        QCOMPARE(ctrl.selectionHeight(), 200);

        // Resize East edge inward
        ctrl.pointerPress(800, 600);
        ctrl.pointerMove(720, 600);
        ctrl.pointerRelease(720, 600);
        QCOMPARE(ctrl.selectionX(), 600);
        QCOMPARE(ctrl.selectionWidth(), 120);
        QCOMPARE(ctrl.selectionHeight(), 200);

        // Nudge with arrow keys
        ctrl.nudge(-10, 15);
        QCOMPARE(ctrl.selectionX(), 590);
        QCOMPARE(ctrl.selectionY(), 515);
    }

    void multiMonitorMixedDpiNegativeCoordsAndLShapeClamp() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        CRegionSelectionController ctrl;
        ctrl.setStoragePathForTesting(dir.filePath(QStringLiteral("region.json")));
        ctrl.loadFromStoreSync();

        // Left: 1920x1080 @ 1.0 at x=-1920, y=0
        // Right: 3840x2160 @ 1.5 (logical 2560x1440) at x=0, y=0
        // Dead zone exists at [-1920..0, 1080..1440]
        const QVariantList screens = {
            makeScreen(QStringLiteral("HDMI-A-1"), -1920, 0, 1920, 1080, 1.0, 1920, 1080),
            makeScreen(QStringLiteral("DP-1"), 0, 0, 2560, 1440, 1.5, 3840, 2160),
        };
        ctrl.open(screens);

        // Select across the seam: x=-200..400 (width 600), y=100..500 (height 400)
        ctrl.pointerPress(-200, 100);
        ctrl.pointerMove(400, 500);
        ctrl.pointerRelease(400, 500);

        QCOMPARE(ctrl.selectionX(), -200);
        QCOMPARE(ctrl.selectionWidth(), 600);
        // Output pixels use maxScale = 1.5 -> 900x600
        QCOMPARE(ctrl.outputPixelWidth(), 900);
        QCOMPARE(ctrl.outputPixelHeight(), 600);
        // Larger intersection area (400x400 vs 200x400) is on DP-1
        QCOMPARE(ctrl.toolbarAnchorScreen(), QStringLiteral("DP-1"));
        QCOMPARE(ctrl.intersectingScreenNames(), QStringList({QStringLiteral("HDMI-A-1"), QStringLiteral("DP-1")}));

        // Verify per-screen local projections
        QCOMPARE(ctrl.screenLocalRect(-1920, 0, 1920, 1080), QRect(1720, 100, 200, 400));
        QCOMPARE(ctrl.screenLocalRect(0, 0, 2560, 1440), QRect(0, 100, 400, 400));

        // Create a 200x200 box on DP-1 near bottom (x=100, y=1200), try dragging into L-shaped void (-500, 1200)
        ctrl.pointerPress(100, 1200);
        ctrl.pointerMove(300, 1400);
        ctrl.pointerRelease(300, 1400);

        ctrl.pointerPress(200, 1300);
        ctrl.pointerMove(-400, 1300);
        ctrl.pointerRelease(-400, 1300);

        // Must never end up fully inside the void [-1920..0, 1080..1440]
        const QRect rect(ctrl.selectionX(), ctrl.selectionY(), ctrl.selectionWidth(), ctrl.selectionHeight());
        const bool  hitsLeft  = !rect.intersected(QRect(-1920, 0, 1920, 1080)).isEmpty();
        const bool  hitsRight = !rect.intersected(QRect(0, 0, 2560, 1440)).isEmpty();
        QVERIFY(hitsLeft || hitsRight);
    }

    void persistenceRestoreAndUnpluggedMonitorHandling() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString statePath = dir.filePath(QStringLiteral("region.json"));

        {
            CRegionSelectionController ctrl;
            ctrl.setStoragePathForTesting(statePath);
            ctrl.loadFromStoreSync();
            ctrl.open({
                makeScreen(QStringLiteral("DP-1"), 0, 0, 1920, 1080, 1.0),
                makeScreen(QStringLiteral("DP-2"), 1920, 0, 1920, 1080, 1.0),
            });

            // Select on external monitor DP-2
            ctrl.pointerPress(2100, 200);
            ctrl.pointerMove(2600, 600);
            ctrl.pointerRelease(2600, 600);
            ctrl.commitAndPersist();
            QThreadPool::globalInstance()->waitForDone();
        }

        // Reopen with both monitors -> exact restore
        {
            CRegionSelectionController ctrl;
            ctrl.setStoragePathForTesting(statePath);
            ctrl.loadFromStoreSync();
            ctrl.open({
                makeScreen(QStringLiteral("DP-1"), 0, 0, 1920, 1080, 1.0),
                makeScreen(QStringLiteral("DP-2"), 1920, 0, 1920, 1080, 1.0),
            });
            QVERIFY(ctrl.hasSelection());
            QCOMPARE(ctrl.selectionX(), 2100);
            QCOMPARE(ctrl.selectionY(), 200);
            QCOMPARE(ctrl.selectionWidth(), 500);
            QCOMPARE(ctrl.selectionHeight(), 400);
        }

        // Reopen after DP-2 is unplugged -> starts clean instead of off-screen
        {
            CRegionSelectionController ctrl;
            ctrl.setStoragePathForTesting(statePath);
            ctrl.loadFromStoreSync();
            ctrl.open({
                makeScreen(QStringLiteral("DP-1"), 0, 0, 1920, 1080, 1.0),
            });
            QVERIFY(!ctrl.hasSelection());
        }
    }

    void loupeGeometryAndOverlayPlacementClamping() {
        CRegionSelectionController ctrl;

        // Top-left corner (0, 0): sourceRect clamped strictly to >= 0, innerX/innerY offset puts pixel (0,0) dead center
        const QVariantMap topLeft = ctrl.computeLoupeGeometry(0, 0, 1920, 1080, 136, 128, 160, 4);
        QVERIFY(topLeft.value(QStringLiteral("x")).toInt() >= 8);
        QVERIFY(topLeft.value(QStringLiteral("y")).toInt() >= 8);
        QCOMPARE(topLeft.value(QStringLiteral("srcX")).toDouble(), 0.0);
        QCOMPARE(topLeft.value(QStringLiteral("srcY")).toDouble(), 0.0);
        // sampleSpan = 128 / 4 = 32, halfSpan = 16, center = 0.5 -> idealLeft = -15.5 -> innerX = 15.5 * 4 = 62.0
        QCOMPARE(topLeft.value(QStringLiteral("innerX")).toDouble(), 62.0);
        QCOMPARE(topLeft.value(QStringLiteral("innerY")).toDouble(), 62.0);

        // Bottom-right corner (1919, 1079): loupe flips left and up, never clips off-screen
        const QVariantMap botRight = ctrl.computeLoupeGeometry(1919, 1079, 1920, 1080, 136, 128, 160, 4);
        QVERIFY(botRight.value(QStringLiteral("x")).toInt() + 136 <= 1920 - 8);
        QVERIFY(botRight.value(QStringLiteral("y")).toInt() + 160 <= 1080 - 8);
        QVERIFY(botRight.value(QStringLiteral("srcX")).toDouble() + botRight.value(QStringLiteral("srcW")).toDouble() <= 1920.0);
        QVERIFY(botRight.value(QStringLiteral("srcY")).toDouble() + botRight.value(QStringLiteral("srcH")).toDouble() <= 1080.0);

        // Full-screen selection: badge & toolbar stay inside screen bounds
        const QPoint badgePos = ctrl.computeBadgePosition(QRect(0, 0, 1920, 1080), QSize(1920, 1080), QSize(110, 28));
        QVERIFY(badgePos.x() >= 8 && badgePos.x() + 110 <= 1912);
        QVERIFY(badgePos.y() >= 8 && badgePos.y() + 28 <= 1072);

        const QRect  badgeRect(badgePos, QSize(110, 28));
        const QPoint toolbarPos = ctrl.computeToolbarPosition(QRect(0, 0, 1920, 1080), QSize(1920, 1080), QSize(260, 40), badgeRect);
        QVERIFY(toolbarPos.x() >= 8 && toolbarPos.x() + 260 <= 1912);
        QVERIFY(toolbarPos.y() >= 8 && toolbarPos.y() + 40 <= 1072);
    }
};

QTEST_GUILESS_MAIN(TstRegionSelection)
#include "tst_regionselection.moc"
