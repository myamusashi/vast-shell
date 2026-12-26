#include <qcolor.h>
#include <qdir.h>
#include <qfile.h>
#include <qimage.h>
#include <qsignalspy.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qthreadpool.h>
#include <qvariant.h>

#include "ColorPickerController.hpp"
#include "ColorPickerFormatter.hpp"
#include "ColorPickerStore.hpp"

using namespace vast::capture;

class TstColorPicker final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void formatterFormatsAndContrast() {
        const QColor blue(59, 130, 246);
        QCOMPARE(CColorPickerFormatter::formatColor(blue, EColorPickerFormat::Hex), QStringLiteral("#3B82F6"));
        QCOMPARE(CColorPickerFormatter::formatColor(blue, EColorPickerFormat::Rgb), QStringLiteral("rgb(59, 130, 246)"));
        QCOMPARE(CColorPickerFormatter::formatColor(blue, EColorPickerFormat::Hsl), QStringLiteral("hsl(217, 91%, 60%)"));
        QCOMPARE(CColorPickerFormatter::formatColor(blue, EColorPickerFormat::Hsv), QStringLiteral("hsv(217, 76%, 96%)"));
        QVERIFY(CColorPickerFormatter::formatColor(blue, EColorPickerFormat::Oklch).startsWith(QStringLiteral("oklch(")));

        // Achromatic colors produce hue 0 without negative values
        const QColor gray(128, 128, 128);
        QCOMPARE(CColorPickerFormatter::formatColor(gray, EColorPickerFormat::Hex), QStringLiteral("#808080"));
        QCOMPARE(CColorPickerFormatter::formatColor(gray, EColorPickerFormat::Hsl), QStringLiteral("hsl(0, 0%, 50%)"));
        QCOMPARE(CColorPickerFormatter::formatColor(gray, EColorPickerFormat::Hsv), QStringLiteral("hsv(0, 0%, 50%)"));
        QCOMPARE(CColorPickerFormatter::formatColor(QColor(0, 0, 0), EColorPickerFormat::Oklch), QStringLiteral("oklch(0.0% 0.000 0.0)"));
        QCOMPARE(CColorPickerFormatter::formatColor(QColor(255, 255, 255), EColorPickerFormat::Oklch), QStringLiteral("oklch(100.0% 0.000 0.0)"));

        // Relative luminance and contrast helper
        QVERIFY(CColorPickerFormatter::isLightColor(QColor(255, 255, 255)));
        QVERIFY(!CColorPickerFormatter::isLightColor(QColor(0, 0, 0)));
        QVERIFY(CColorPickerFormatter::isLightColor(QColor(250, 240, 120)));
        QVERIFY(!CColorPickerFormatter::isLightColor(QColor(24, 30, 48)));

        // Format parser round-trip
        QCOMPARE(CColorPickerFormatter::parseFormat(QStringLiteral("HEX")), EColorPickerFormat::Hex);
        QCOMPARE(CColorPickerFormatter::parseFormat(QStringLiteral(" rgb ")), EColorPickerFormat::Rgb);
        QCOMPARE(CColorPickerFormatter::parseFormat(QStringLiteral("Hsl")), EColorPickerFormat::Hsl);
        QCOMPARE(CColorPickerFormatter::parseFormat(QStringLiteral("hsv")), EColorPickerFormat::Hsv);
        QCOMPARE(CColorPickerFormatter::parseFormat(QStringLiteral("oklch")), EColorPickerFormat::Oklch);
        QVERIFY(!CColorPickerFormatter::parseFormat(QStringLiteral("cmyk")).has_value());
    }

    void swatchPngGeneration() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("swatches/test-swatch.png"));

        QString       err;
        QVERIFY(CColorPickerFormatter::writeSwatchPng(QColor(0xE1, 0x1D, 0x48), path, 64, &err));
        QVERIFY(err.isEmpty());

        QImage loaded(path);
        QVERIFY(!loaded.isNull());
        QCOMPARE(loaded.width(), 64);
        QCOMPARE(loaded.height(), 64);

        const QColor center = loaded.pixelColor(32, 32);
        QCOMPARE(center.red(), 0xE1);
        QCOMPARE(center.green(), 0x1D);
        QCOMPARE(center.blue(), 0x48);
    }

    void storeRoundTripDeduplicationAndCap() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString     path = dir.filePath(QStringLiteral("state/color-picker.json"));
        CColorPickerStore store(path);

        QString           err;
        const auto        emptyState = store.load(&err);
        QVERIFY(err.isEmpty());
        QCOMPARE(emptyState.format, EColorPickerFormat::Hex);
        QVERIFY(emptyState.history.isEmpty());

        QList<SColorHistoryEntry> history;
        for (int i = 1; i <= 7; ++i) {
            const QColor c(i * 30, i * 20, i * 10);
            const auto   hex = CColorPickerFormatter::formatHex(c);
            CColorPickerStore::recordHistoryEntry(history, SColorHistoryEntry{.hex = hex, .formatted = hex, .format = EColorPickerFormat::Hex});
        }
        // Capped at 5 newest entries
        QCOMPARE(history.size(), CColorPickerStore::K_MAX_HISTORY);
        QCOMPARE(history.first().hex, CColorPickerFormatter::formatHex(QColor(210, 140, 70)));
        QCOMPARE(history.last().hex, CColorPickerFormatter::formatHex(QColor(90, 60, 30)));

        // Re-recording an existing entry promotes it to index 0 without duplicates
        const SColorHistoryEntry promoted = history.at(3);
        CColorPickerStore::recordHistoryEntry(history, promoted);
        QCOMPARE(history.size(), CColorPickerStore::K_MAX_HISTORY);
        QCOMPARE(history.first(), promoted);

        SColorPickerState toSave;
        toSave.format  = EColorPickerFormat::Oklch;
        toSave.history = history;
        QVERIFY(store.save(toSave, &err));
        QVERIFY(err.isEmpty());

        const SColorPickerState reloaded = store.load(&err);
        QVERIFY(err.isEmpty());
        QCOMPARE(reloaded.format, EColorPickerFormat::Oklch);
        QCOMPARE(reloaded.history, history);

        // Corrupt JSON returns defaults safely
        QFile corrupt(path);
        QVERIFY(corrupt.open(QIODevice::WriteOnly | QIODevice::Truncate));
        corrupt.write("{ bad json");
        corrupt.close();

        const auto fallback = store.load(&err);
        QVERIFY(!err.isEmpty());
        QCOMPARE(fallback.format, EColorPickerFormat::Hex);
        QVERIFY(fallback.history.isEmpty());
    }

    void multiMonitorSamplingPatchNudgeAndZoom() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        CColorPickerController controller;
        controller.setStoragePathForTesting(dir.filePath(QStringLiteral("state.json")));
        controller.setSwatchDirectoryForTesting(dir.filePath(QStringLiteral("swatches")));
        controller.loadFromStoreSync();

        // Screen 1: 100x100 logical, 200x200 physical (2x HiDPI)
        QImage hidpi(200, 200, QImage::Format_RGB32);
        hidpi.fill(QColor(10, 20, 30));
        hidpi.setPixelColor(40, 60, QColor(0xFF, 0x80, 0x00));
        hidpi.setPixelColor(41, 60, QColor(0x11, 0x22, 0x33));

        // Screen 2: negative X offset, 1x scale
        QImage secondary(80, 60, QImage::Format_RGB32);
        secondary.fill(QColor(0x22, 0xAA, 0x66));
        secondary.setPixelColor(0, 0, QColor(0xFA, 0xCE, 0x00));

        controller.open();
        QVERIFY(controller.registerScreenImageForTesting(QStringLiteral("DP-1"), hidpi, 0, 0, 100, 100));
        QVERIFY(controller.registerScreenImageForTesting(QStringLiteral("HDMI-1"), secondary, -80, 0, 80, 60));

        // Logical (20, 30) on 2x screen -> physical (40, 60)
        controller.pointerMove(QStringLiteral("DP-1"), 20.0, 30.0);
        QVERIFY(controller.hasSample());
        QCOMPARE(controller.activeScreenName(), QStringLiteral("DP-1"));
        QCOMPARE(controller.pixelX(), 40);
        QCOMPARE(controller.pixelY(), 60);
        QCOMPARE(controller.hoveredColor(), QColor(0xFF, 0x80, 0x00));
        QCOMPARE(controller.formattedColor(), QStringLiteral("#FF8000"));

        // Patch center pixel MUST match hoveredColor exactly
        const QImage patch = controller.samplePatch();
        const int    dim   = controller.gridDimension();
        QCOMPARE(patch.width(), dim);
        QCOMPARE(patch.height(), dim);
        QCOMPARE(patch.pixelColor(dim / 2, dim / 2), QColor(0xFF, 0x80, 0x00));
        QCOMPARE(patch.pixelColor(dim / 2 + 1, dim / 2), QColor(0x11, 0x22, 0x33));

        // 1px physical nudge moves from (40, 60) to (41, 60)
        controller.nudge(1, 0);
        QCOMPARE(controller.pixelX(), 41);
        QCOMPARE(controller.pixelY(), 60);
        QCOMPARE(controller.hoveredColor(), QColor(0x11, 0x22, 0x33));

        // Zoom clamping
        for (int i = 0; i < 20; ++i)
            controller.zoomIn();
        QCOMPARE(controller.gridRadius(), CColorPickerController::K_MIN_GRID_RADIUS);
        for (int i = 0; i < 20; ++i)
            controller.zoomOut();
        QCOMPARE(controller.gridRadius(), CColorPickerController::K_MAX_GRID_RADIUS);

        // Edge corner on secondary screen produces valid patch with out-of-bounds checkerboard
        controller.pointerMove(QStringLiteral("HDMI-1"), 0.0, 0.0);
        QCOMPARE(controller.hoveredColor(), QColor(0xFA, 0xCE, 0x00));
        const QImage edgePatch = controller.samplePatch();
        QCOMPARE(edgePatch.pixelColor(edgePatch.width() / 2, edgePatch.height() / 2), QColor(0xFA, 0xCE, 0x00));

        // Format cycling updates formattedColor and secondarySummary live
        controller.cycleFormat(1);
        QCOMPARE(controller.format(), CColorPickerController::EFormat::Rgb);
        QCOMPARE(controller.formattedColor(), QStringLiteral("rgb(250, 206, 0)"));
        QCOMPARE(controller.secondarySummary(), QStringLiteral("#FACE00"));

        // Picking records history, emits colorPicked immediately, and emits notificationReady after swatch PNG
        QSignalSpy pickSpy(&controller, &CColorPickerController::colorPicked);
        QSignalSpy notifySpy(&controller, &CColorPickerController::notificationReady);
        QVERIFY(controller.pickCurrentColor());
        QCOMPARE(pickSpy.count(), 1);
        QCOMPARE(pickSpy.first().at(0).toString(), QStringLiteral("rgb(250, 206, 0)"));
        QCOMPARE(controller.history().size(), 1);
        QCOMPARE(controller.latestColorFormatted(), QStringLiteral("rgb(250, 206, 0)"));

        QVERIFY(QThreadPool::globalInstance()->waitForDone(3000));
        QCoreApplication::processEvents();
        QCOMPARE(notifySpy.count(), 1);
        QVERIFY(QFile::exists(notifySpy.first().at(2).toString()));

        // Close clears sample & buffers
        controller.close();
        QVERIFY(!controller.hasSample());
        QVERIFY(controller.samplePatch().isNull());
        // History remains accessible after close (for QuickSettings) with all 5 conversions
        const QVariantList hist = controller.history();
        QCOMPARE(hist.size(), 1);
        QCOMPARE(hist.first().toMap().value(QStringLiteral("secondary")).toString(), QStringLiteral("#FACE00"));
        const QVariantList conversions = hist.first().toMap().value(QStringLiteral("conversions")).toList();
        QCOMPARE(conversions.size(), K_COLOR_PICKER_FORMAT_COUNT);
        QCOMPARE(conversions.at(0).toMap().value(QStringLiteral("label")).toString(), QStringLiteral("HEX"));
        QCOMPARE(conversions.at(0).toMap().value(QStringLiteral("value")).toString(), QStringLiteral("#FACE00"));
        QCOMPARE(conversions.at(1).toMap().value(QStringLiteral("label")).toString(), QStringLiteral("RGB"));
        QCOMPARE(conversions.at(1).toMap().value(QStringLiteral("value")).toString(), QStringLiteral("rgb(250, 206, 0)"));

        QVERIFY(controller.recopyHistoryEntry(0));
        QCOMPARE(pickSpy.count(), 2);

        // Copying a history entry in a converted format promotes it to index 0
        QVERIFY(!controller.copyHistoryEntryAsFormat(0, QStringLiteral("invalid")));
        QVERIFY(controller.copyHistoryEntryAsFormat(0, QStringLiteral("hsl")));
        QCOMPARE(pickSpy.count(), 3);
        QVERIFY(pickSpy.last().at(0).toString().startsWith(QStringLiteral("hsl(")));
        QCOMPARE(controller.latestColorFormatted(), pickSpy.last().at(0).toString());
        QVERIFY(QThreadPool::globalInstance()->waitForDone(3000));
        QCoreApplication::processEvents();
    }

    void loupePlacementNeverClipsScreen() {
        CColorPickerController controller;
        const int              sw = 1920;
        const int              sh = 1080;
        const int              lw = 212;
        const int              lh = 230;

        const QList<QPointF>   probes = {
            QPointF(0, 0), QPointF(1919, 0), QPointF(0, 1079), QPointF(1919, 1079), QPointF(960, 540),
        };
        for (const QPointF& p : probes) {
            const QPoint pos = controller.computeLoupePosition(p.x(), p.y(), sw, sh, lw, lh);
            QVERIFY(pos.x() >= 0);
            QVERIFY(pos.y() >= 0);
            QVERIFY(pos.x() + lw <= sw);
            QVERIFY(pos.y() + lh <= sh);
        }
    }
};

QTEST_MAIN(TstColorPicker)
#include "tst_colorpicker.moc"
