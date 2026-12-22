#include <qcolor.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qfont.h>
#include <qimage.h>
#include <qpainter.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qvariant.h>

#include "OcrEngine.hpp"
#include "OcrLanguageManager.hpp"
#include "OcrTextSelectionController.hpp"
#include "RegionCaptureExporter.hpp"

using namespace vast::capture;

namespace {

    void writeDummyFile(const QString& path, const QByteArray& data = QByteArrayLiteral("traineddata")) {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        QCOMPARE(file.write(data), data.size());
    }

    QImage renderTextBanner(const QString& text, QColor background, QColor foreground) {
        QImage image(520, 120, QImage::Format_ARGB32_Premultiplied);
        image.fill(background);

        QPainter painter(&image);
        painter.setRenderHint(QPainter::TextAntialiasing, true);
        QFont font(QStringLiteral("Sans Serif"));
        font.setPixelSize(42);
        font.setBold(true);
        painter.setFont(font);
        painter.setPen(foreground);
        painter.drawText(image.rect().adjusted(24, 0, -24, 0), Qt::AlignVCenter | Qt::AlignLeft, text);
        painter.end();
        return image;
    }

} // namespace

class TstOcr final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void preprocessDarkModeInvertsUpscalesAndPads() {
        QImage dark(200, 60, QImage::Format_ARGB32_Premultiplied);
        dark.fill(QColor(18, 20, 24));
        for (int y = 20; y < 40; ++y) {
            for (int x = 40; x < 160; ++x)
                dark.setPixelColor(x, y, QColor(245, 245, 245));
        }

        const QImage prepared = COcrEngine::preprocessForOcr(dark);
        QVERIFY(!prepared.isNull());
        QCOMPARE(prepared.format(), QImage::Format_Grayscale8);
        // 200x60 upscaled 2x -> 400x120, plus 16px border on each side -> 432x152.
        QCOMPARE(prepared.width(), 400 + COcrEngine::K_BORDER_PADDING_PX * 2);
        QCOMPARE(prepared.height(), 120 + COcrEngine::K_BORDER_PADDING_PX * 2);
        // Outer border must be pure white.
        QCOMPARE(qGray(prepared.pixel(0, 0)), 255);
        // Dark background inside crop should now be inverted to light (>200).
        QVERIFY(qGray(prepared.pixel(COcrEngine::K_BORDER_PADDING_PX + 4, COcrEngine::K_BORDER_PADDING_PX + 4)) > 200);
        // Bright foreground bar inside crop should now be dark (<40).
        QVERIFY(qGray(prepared.pixel(COcrEngine::K_BORDER_PADDING_PX + 200, COcrEngine::K_BORDER_PADDING_PX + 60)) < 40);
    }

    void preprocessLightModePreservesPolarity() {
        QImage light(1400, 800, QImage::Format_RGB32);
        light.fill(QColor(250, 250, 250));
        for (int y = 300; y < 500; ++y) {
            for (int x = 300; x < 900; ++x)
                light.setPixelColor(x, y, QColor(15, 15, 15));
        }

        const QImage prepared = COcrEngine::preprocessForOcr(light);
        QVERIFY(!prepared.isNull());
        // Already large (>=1200x600) -> no 2x upscale, only 16px border padding.
        QCOMPARE(prepared.width(), 1400 + COcrEngine::K_BORDER_PADDING_PX * 2);
        QCOMPARE(prepared.height(), 800 + COcrEngine::K_BORDER_PADDING_PX * 2);
        QVERIFY(qGray(prepared.pixel(COcrEngine::K_BORDER_PADDING_PX + 10, COcrEngine::K_BORDER_PADDING_PX + 10)) > 230);
        QVERIFY(qGray(prepared.pixel(COcrEngine::K_BORDER_PADDING_PX + 500, COcrEngine::K_BORDER_PADDING_PX + 400)) < 30);
    }

    void normalizeRecognizedTextCleansWhitespace() {
        const QString raw    = QStringLiteral("  \r\nHello world   \r\n\r\n\r\nSecond line\t \n   \n");
        const QString result = COcrEngine::normalizeRecognizedText(raw);
        QCOMPARE(result, QStringLiteral("Hello world\n\nSecond line"));
        QCOMPARE(COcrEngine::normalizeRecognizedText(QStringLiteral("   \n\t\r\n  ")), QString{});
    }

    void languageCodeValidationRejectsTraversal() {
        QVERIFY(COcrLanguageManager::isValidLanguageCode(QStringLiteral("eng")));
        QVERIFY(COcrLanguageManager::isValidLanguageCode(QStringLiteral("chi_sim")));
        QVERIFY(COcrLanguageManager::isValidLanguageCode(QStringLiteral("jpn_vert")));
        QVERIFY(!COcrLanguageManager::isValidLanguageCode(QStringLiteral("../eng")));
        QVERIFY(!COcrLanguageManager::isValidLanguageCode(QStringLiteral("eng/foo")));
        QVERIFY(!COcrLanguageManager::isValidLanguageCode(QStringLiteral("ENG")));
        QVERIFY(!COcrLanguageManager::isValidLanguageCode(QString{}));
    }

    void languageManagerDiscoverySymlinkMergeAndCleanup() {
        QTemporaryDir rootDir;
        QVERIFY(rootDir.isValid());

        const QString sysDir  = rootDir.filePath(QStringLiteral("sys"));
        const QString userDir = rootDir.filePath(QStringLiteral("user"));
        QVERIFY(QDir().mkpath(sysDir));
        QVERIFY(QDir().mkpath(userDir));

        writeDummyFile(sysDir + QStringLiteral("/eng.traineddata"));
        writeDummyFile(userDir + QStringLiteral("/jpn.traineddata"));

        // Create a dangling symlink to ensure refresh()/resolve prunes it cleanly.
        const QString danglingLink = userDir + QStringLiteral("/deu.traineddata");
        QVERIFY(QFile::link(rootDir.filePath(QStringLiteral("nonexistent/deu.traineddata")), danglingLink));

        COcrLanguageManager manager;
        manager.setDirectoriesForTesting(userDir, {sysDir});

        QVERIFY(!QFileInfo(danglingLink).isSymLink());
        QVERIFY(manager.installedLanguages().contains(QStringLiteral("eng")));
        QVERIFY(manager.installedLanguages().contains(QStringLiteral("jpn")));
        QVERIFY(!manager.installedLanguages().contains(QStringLiteral("deu")));

        // Verify bundled vs removable flags.
        bool sawEng = false;
        bool sawJpn = false;
        for (const QVariant& item : manager.languages()) {
            const QVariantMap map  = item.toMap();
            const QString     code = map.value(QStringLiteral("code")).toString();
            if (code == QLatin1String("eng")) {
                sawEng = true;
                QVERIFY(map.value(QStringLiteral("installed")).toBool());
                QVERIFY(map.value(QStringLiteral("bundled")).toBool());
                QVERIFY(!map.value(QStringLiteral("removable")).toBool());
            } else if (code == QLatin1String("jpn")) {
                sawJpn = true;
                QVERIFY(map.value(QStringLiteral("installed")).toBool());
                QVERIFY(!map.value(QStringLiteral("bundled")).toBool());
                QVERIFY(map.value(QStringLiteral("removable")).toBool());
            }
        }
        QVERIFY(sawEng);
        QVERIFY(sawJpn);

        // Single bundled language resolves directly to sysDir without writing userDir.
        QString err;
        QCOMPARE(COcrLanguageManager::resolveTessdataDir({QStringLiteral("eng")}, userDir, {sysDir}, &err), sysDir);
        QVERIFY(err.isEmpty());

        // Mixed bundled + user language resolves to userDir with a symlink for eng.
        QCOMPARE(COcrLanguageManager::resolveTessdataDir({QStringLiteral("eng"), QStringLiteral("jpn")}, userDir, {sysDir}, &err), userDir);
        QVERIFY(err.isEmpty());
        QVERIFY(QFileInfo(userDir + QStringLiteral("/eng.traineddata")).isSymLink());

        // Bundled/symlinked eng must NOT be removable; user-owned jpn MUST be removable.
        QVERIFY(!manager.removeLanguage(QStringLiteral("eng")));
        QVERIFY(!manager.removeLanguage(QStringLiteral("../jpn")));
        QVERIFY(manager.removeLanguage(QStringLiteral("jpn")));
        QVERIFY(!manager.installedLanguages().contains(QStringLiteral("jpn")));

        // Missing language reports a clear error.
        QString missingErr;
        QVERIFY(COcrLanguageManager::resolveTessdataDir({QStringLiteral("kor")}, userDir, {sysDir}, &missingErr).isEmpty());
        QVERIFY(missingErr.contains(QStringLiteral("kor")));
    }

    void recognizeRenderedTextEndToEnd() {
        QString       resolveErr;
        const QString tessdataDir = COcrLanguageManager::resolveTessdataDir({QStringLiteral("eng")}, COcrLanguageManager::defaultUserTessdataDir(),
                                                                            COcrLanguageManager::defaultSystemTessdataDirs(), &resolveErr);
        if (tessdataDir.isEmpty())
            QSKIP("No eng.traineddata installed in TESSDATA_PREFIX; skipping live Tesseract recognition check.");

        const QImage     lightBanner = renderTextBanner(QStringLiteral("HELLO 1234"), Qt::white, Qt::black);
        const SOcrResult lightRes    = COcrEngine::recognize(lightBanner, {QStringLiteral("eng")}, tessdataDir);
        QVERIFY2(lightRes.success, qPrintable(lightRes.errorMessage));
        QVERIFY2(lightRes.text.contains(QStringLiteral("HELLO"), Qt::CaseInsensitive), qPrintable(lightRes.text));
        QVERIFY2(lightRes.text.contains(QStringLiteral("1234")), qPrintable(lightRes.text));
        QVERIFY(lightRes.words.size() >= 2);
        for (const SOcrWordBox& word : lightRes.words) {
            QVERIFY(!word.text.isEmpty());
            QVERIFY(word.normalizedRect.x() >= 0.0 && word.normalizedRect.x() <= 1.0);
            QVERIFY(word.normalizedRect.y() >= 0.0 && word.normalizedRect.y() <= 1.0);
            QVERIFY(word.normalizedRect.width() > 0.0 && word.normalizedRect.right() <= 1.0001);
            QVERIFY(word.normalizedRect.height() > 0.0 && word.normalizedRect.bottom() <= 1.0001);
        }

        const QImage     darkBanner = renderTextBanner(QStringLiteral("VAST OCR"), QColor(20, 22, 28), QColor(240, 244, 248));
        const SOcrResult darkRes    = COcrEngine::recognize(darkBanner, {QStringLiteral("eng")}, tessdataDir);
        QVERIFY2(darkRes.success, qPrintable(darkRes.errorMessage));
        QVERIFY2(darkRes.text.contains(QStringLiteral("VAST"), Qt::CaseInsensitive), qPrintable(darkRes.text));
        QVERIFY2(darkRes.text.contains(QStringLiteral("OCR"), Qt::CaseInsensitive), qPrintable(darkRes.text));
        QVERIFY(darkRes.words.size() >= 2);
    }

    void textSelectionControllerDragLinesAndCjk() {
        COcrTextSelectionController ctrl;
        const QVariantList          words = {
            QVariantMap{{QStringLiteral("text"), QStringLiteral("Hello")},
                                 {QStringLiteral("x"), 0.05},
                                 {QStringLiteral("y"), 0.10},
                                 {QStringLiteral("width"), 0.25},
                                 {QStringLiteral("height"), 0.20},
                                 {QStringLiteral("lineIndex"), 0},
                                 {QStringLiteral("paragraphIndex"), 0}},
            QVariantMap{{QStringLiteral("text"), QStringLiteral("world")},
                                 {QStringLiteral("x"), 0.35},
                                 {QStringLiteral("y"), 0.10},
                                 {QStringLiteral("width"), 0.25},
                                 {QStringLiteral("height"), 0.20},
                                 {QStringLiteral("lineIndex"), 0},
                                 {QStringLiteral("paragraphIndex"), 0}},
            QVariantMap{{QStringLiteral("text"), QStringLiteral("日本")},
                                 {QStringLiteral("x"), 0.05},
                                 {QStringLiteral("y"), 0.45},
                                 {QStringLiteral("width"), 0.15},
                                 {QStringLiteral("height"), 0.20},
                                 {QStringLiteral("lineIndex"), 1},
                                 {QStringLiteral("paragraphIndex"), 0}},
            QVariantMap{{QStringLiteral("text"), QStringLiteral("語")},
                                 {QStringLiteral("x"), 0.22},
                                 {QStringLiteral("y"), 0.45},
                                 {QStringLiteral("width"), 0.10},
                                 {QStringLiteral("height"), 0.20},
                                 {QStringLiteral("lineIndex"), 1},
                                 {QStringLiteral("paragraphIndex"), 0}},
            QVariantMap{{QStringLiteral("text"), QStringLiteral("Footer")},
                                 {QStringLiteral("x"), 0.05},
                                 {QStringLiteral("y"), 0.78},
                                 {QStringLiteral("width"), 0.25},
                                 {QStringLiteral("height"), 0.18},
                                 {QStringLiteral("lineIndex"), 2},
                                 {QStringLiteral("paragraphIndex"), 1}},
        };

        // Region at virtual (100, 200), size 400x200
        ctrl.loadWords(words, 100, 200, 400, 200, QStringLiteral("Hello world\n日本語\n\nFooter"));
        QVERIFY(ctrl.isActive());
        QCOMPARE(ctrl.wordCount(), 5);
        QVERIFY(!ctrl.hasSelection());

        // Word 0 ("Hello") is at virtual [120..220, 220..260]
        QVERIFY(ctrl.isPointOverWord(150, 240));
        QVERIFY(!ctrl.isPointOverWord(490, 240));
        QVERIFY(!ctrl.hasCursor());

        // Hover updates cursor coordinates and hovered word for text magnification loupe
        ctrl.pointerMove(150, 240);
        QVERIFY(ctrl.hasCursor());
        QCOMPARE(ctrl.cursorX(), 150);
        QCOMPARE(ctrl.cursorY(), 240);
        QCOMPARE(ctrl.hoveredWordText(), QStringLiteral("Hello"));
        ctrl.pointerLeave();
        QVERIFY(!ctrl.hasCursor());
        QVERIFY(ctrl.hoveredWordText().isEmpty());

        // Drag from "world" (index 1, ~260,240) to "語" (index 3, ~200,310)
        ctrl.pointerPress(260, 240);
        ctrl.pointerMove(200, 310);
        ctrl.pointerRelease(200, 310);
        QVERIFY(ctrl.hasSelection());
        QCOMPARE(ctrl.selectedWordCount(), 3);
        QCOMPARE(ctrl.selectedText(), QStringLiteral("world\n日本語"));

        // Screen-local projection for a monitor at (0, 0, 1920, 1080)
        const QVariantList projected = ctrl.wordsForScreen(0, 0, 1920, 1080);
        QCOMPARE(projected.size(), 5);
        QVERIFY(!projected.at(0).toMap().value(QStringLiteral("selected")).toBool());
        QVERIFY(projected.at(1).toMap().value(QStringLiteral("selected")).toBool());
        QVERIFY(projected.at(3).toMap().value(QStringLiteral("selected")).toBool());

        // Double-click selects single word; triple-click selects entire line
        ctrl.doubleClick(150, 240);
        QCOMPARE(ctrl.selectedText(), QStringLiteral("Hello"));
        ctrl.tripleClick(150, 240);
        QCOMPARE(ctrl.selectedText(), QStringLiteral("Hello world"));

        // Select all includes paragraph break
        ctrl.selectAll();
        QCOMPARE(ctrl.selectedText(), QStringLiteral("Hello world\n日本語\n\nFooter"));

        // Click empty space clears text selection
        ctrl.pointerPress(490, 210);
        ctrl.pointerRelease(490, 210);
        QVERIFY(!ctrl.hasSelection());

        ctrl.clear();
        QVERIFY(!ctrl.isActive());
        QCOMPARE(ctrl.wordCount(), 0);
    }

    void exporterOcrBatchEmptyFailsCleanly() {
        CRegionCaptureExporter exporter;
        QSignalSpy             failedSpy(&exporter, &CRegionCaptureExporter::failed);
        exporter.beginOcrBatch(0, 0, 100, 40, {QStringLiteral("eng")});
        exporter.finalizeBatch();
        QCOMPARE(failedSpy.count(), 1);
        QVERIFY(!exporter.isExporting());
    }
};

QTEST_MAIN(TstOcr)
#include "tst_ocr.moc"
