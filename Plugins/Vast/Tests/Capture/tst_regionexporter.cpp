#include <qcolor.h>
#include <qimage.h>
#include <qrect.h>
#include <qtemporarydir.h>
#include <qtest.h>

#include "RegionCaptureExporter.hpp"

using namespace vast::capture;

namespace {

    QImage makeSolidImage(int w, int h, QColor color) {
        QImage img(w, h, QImage::Format_ARGB32_Premultiplied);
        img.fill(color);
        return img;
    }

} // namespace

class TstRegionExporter final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void singleMonitorNativePhysicalCrop() {
        // 4K monitor @ 1.5x scale -> logical 2560x1440, physical 3840x2160
        QImage screenImg = makeSolidImage(3840, 2160, QColor(10, 20, 30));
        // Paint a distinct colored marker inside physical [1500..2100, 600..1050] (logical [1000..1400, 400..700])
        for (int y = 600; y < 1050; ++y) {
            for (int x = 1500; x < 2100; ++x)
                screenImg.setPixelColor(x, y, QColor(200, 120, 40));
        }

        const QList<SGrabbedSlice> slices = {
            SGrabbedSlice{.image = screenImg, .screenLogicalRect = QRect(0, 0, 2560, 1440)},
        };

        const QImage cropped = CRegionCaptureExporter::compositeRegion(slices, QRect(1000, 400, 400, 300));
        QVERIFY(!cropped.isNull());
        QCOMPARE(cropped.width(), 600);
        QCOMPARE(cropped.height(), 450);
        QCOMPARE(cropped.pixelColor(0, 0), QColor(200, 120, 40));
        QCOMPARE(cropped.pixelColor(599, 449), QColor(200, 120, 40));
    }

    void multiMonitorMixedDpiSeamFreeComposite() {
        // Left monitor: 3840x2160 @ 1.5x (logical 2560x1440 at x=0, y=0) -> Red
        // Right monitor: 1920x1080 @ 1.0x (logical 1920x1080 at x=2560, y=180) -> Blue
        const QImage               leftImg  = makeSolidImage(3840, 2160, QColor(220, 40, 40));
        const QImage               rightImg = makeSolidImage(1920, 1080, QColor(40, 80, 220));

        const QList<SGrabbedSlice> slices = {
            SGrabbedSlice{.image = leftImg, .screenLogicalRect = QRect(0, 0, 2560, 1440)},
            SGrabbedSlice{.image = rightImg, .screenLogicalRect = QRect(2560, 180, 1920, 1080)},
        };

        // Cross-monitor selection: x=2000..3000 (w=1000), y=200..800 (h=600)
        // Expected canvas: 1000 * 1.5 = 1500 x 900.
        // Seam at logical x=2560 -> offset 560 * 1.5 = 840px.
        const QImage result = CRegionCaptureExporter::compositeRegion(slices, QRect(2000, 200, 1000, 600));
        QVERIFY(!result.isNull());
        QCOMPARE(result.width(), 1500);
        QCOMPARE(result.height(), 900);

        // Left half stays pure red right up to the seam (x=839), right half pure blue from x=840
        QCOMPARE(result.pixelColor(0, 450), QColor(220, 40, 40));
        QCOMPARE(result.pixelColor(839, 450), QColor(220, 40, 40));
        QCOMPARE(result.pixelColor(840, 450), QColor(40, 80, 220));
        QCOMPARE(result.pixelColor(1499, 450), QColor(40, 80, 220));
    }

    void negativeCoordsPortraitAndLShapeTransparentVoid() {
        // Left portrait monitor: physical 1080x1920 @ 1.0 at x=-1080, y=0 -> Green
        // Right landscape monitor: physical 2560x1440 @ 1.25 (logical 2048x1152) at x=0, y=0 -> Yellow
        const QImage               leftImg  = makeSolidImage(1080, 1920, QColor(30, 180, 60));
        const QImage               rightImg = makeSolidImage(2560, 1440, QColor(230, 200, 20));

        const QList<SGrabbedSlice> slices = {
            SGrabbedSlice{.image = leftImg, .screenLogicalRect = QRect(-1080, 0, 1080, 1920)},
            SGrabbedSlice{.image = rightImg, .screenLogicalRect = QRect(0, 0, 2048, 1152)},
        };

        // Selection crosses bottom of right monitor into L-shaped void [0..400, 1152..1400]
        const QImage result = CRegionCaptureExporter::compositeRegion(slices, QRect(-200, 1000, 600, 400));
        QVERIFY(!result.isNull());
        QCOMPARE(result.width(), 750);  // 600 * 1.25
        QCOMPARE(result.height(), 500); // 400 * 1.25

        // Left side (-200..0 -> 0..249) is green across full height
        QCOMPARE(result.pixelColor(100, 50), QColor(30, 180, 60));
        QCOMPARE(result.pixelColor(100, 450), QColor(30, 180, 60));

        // Top-right (0..400, 1000..1152 -> y=0..189) is yellow
        QCOMPARE(result.pixelColor(500, 50), QColor(230, 200, 20));

        // Bottom-right void (y > 190) is transparent
        QCOMPARE(result.pixelColor(500, 400).alpha(), 0);
    }

    void writePngRoundTrip() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("nested/out.png"));

        const QImage  img = makeSolidImage(320, 180, QColor(64, 128, 192));
        QString       err;
        QVERIFY(CRegionCaptureExporter::writePng(img, path, &err));
        QVERIFY(err.isEmpty());

        QImage reloaded(path);
        QVERIFY(!reloaded.isNull());
        QCOMPARE(reloaded.size(), QSize(320, 180));
        QCOMPARE(reloaded.pixelColor(10, 10), QColor(64, 128, 192));
    }
};

QTEST_GUILESS_MAIN(TstRegionExporter)
#include "tst_regionexporter.moc"
