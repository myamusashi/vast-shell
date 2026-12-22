#include <qbytearray.h>
#include <qcolor.h>
#include <qcoreapplication.h>
#include <qdir.h>
#include <qfile.h>
#include <qimage.h>
#include <qiodevice.h>
#include <qjsengine.h>
#include <qlist.h>
#include <qobject.h>
#include <qpointer.h>
#include <qprocess.h>
#include <qqmlengine.h>
#include <qrgb.h>
#include <qsemaphore.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qthreadpool.h>
#include <qurl.h>
#include <qvariant.h>

#include <array>
#include <climits>
#include <cstdint>
#include <filesystem>
#include <limits>
#include <memory>
#include <string>
#include <utility>
#include <vector>

#include <linux/input-event-codes.h>
#include <linux/input.h>

#include "../../Audio/AudioDevicesWatcher.hpp"
#include "../../Audio/AudioProfileFormat.hpp"
#include "../../Audio/AudioProfilesWatcher.hpp"
#include "../../Brightness/BrightnessManager.hpp"
#include "../../Capture/OcrEngine.hpp"
#include "../../Capture/OcrLanguageManager.hpp"
#include "../../Capture/OcrTextSelectionController.hpp"
#include "../../Capture/RegionCaptureExporter.hpp"
#include "../../Capture/RegionSelectionController.hpp"
#include "../../Clipboard/ClipboardContentClassifier.hpp"
#include "../../Clipboard/ClipboardDatabase.hpp"
#include "../../Clipboard/ClipboardEntry.hpp"
#include "../../Clipboard/ClipboardManager.hpp"
#include "../../Core/EditDistance.hpp"
#include "../../Core/FuzzyCore.hpp"
#include "../../Core/FuzzyMatcher.hpp"
#include "../../ImageCache/ImageCache.hpp"
#include "../../Jobs/JobExecutor.hpp"
#include "../../Keylock/KeyEventDecoder.hpp"
#include "../../Lyrics/LrcParser.hpp"
#include "../../Color/ImageQuantizer.hpp"
#include "../../Color/MaterialTemperatureCache.hpp"
#include "../../Color/PaletteBuilder.hpp"
#include "../../Search/DirectoryWalker.hpp"
#include "../../Search/SearchEngine.hpp"
#include "../../Search/SettingsQmlScanner.hpp"
#include "../../SystemUsage/SystemStatParsers.hpp"
#include "../../Color/ColorMaterial.hpp"
#include "../../Color/ColorPreview.hpp"
#include "../../Color/ColorUtils.hpp"

namespace {

    void drainExecutorAndEvents() {
        QSemaphore done;
        vast::JobExecutor::instance().post([&done] { done.release(); });
        done.acquire();
        QCoreApplication::processEvents();
    }

    QString saveTestImage(const QTemporaryDir& dir, const QString& fileName, QImage::Format format, int width, int height) {
        QImage img(width, height, format);
        if (format == QImage::Format_Indexed8) {
            QList<QRgb> table;
            table.reserve(256);
            for (int i = 0; i < 256; ++i)
                table.append(qRgb(i, (i * 3) % 256, 255 - i));
            img.setColorTable(table);
            for (int y = 0; y < height; ++y)
                for (int x = 0; x < width; ++x)
                    img.setPixel(x, y, static_cast<uint>((x * 17 + y * 31) % 256));
        } else if (format == QImage::Format_Mono) {
            img.setColorTable({qRgb(20, 40, 80), qRgb(220, 180, 90)});
            for (int y = 0; y < height; ++y)
                for (int x = 0; x < width; ++x)
                    img.setPixel(x, y, static_cast<uint>((x + y) & 1));
        } else if (format == QImage::Format_Grayscale8) {
            for (int y = 0; y < height; ++y)
                for (int x = 0; x < width; ++x)
                    img.setPixelColor(x, y, QColor::fromRgb((x * 13 + y * 29) % 256, (x * 13 + y * 29) % 256, (x * 13 + y * 29) % 256));
        } else {
            const bool alpha = img.hasAlphaChannel();
            for (int y = 0; y < height; ++y) {
                for (int x = 0; x < width; ++x) {
                    const int r = (x * 37 + y * 11 + 40) % 256;
                    const int g = (x * 19 + y * 53 + 80) % 256;
                    const int b = (x * 7 + y * 23 + 120) % 256;
                    const int a = alpha ? ((x + y) % 3 == 0 ? 128 : 255) : 255;
                    img.setPixelColor(x, y, QColor(r, g, b, a));
                }
            }
        }

        const QString path = dir.filePath(fileName);
        if (!img.save(path))
            return {};
        return path;
    }

} // namespace

class TestSanitizer : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void sanitizerRuntimeActive();
    void imageQuantizerNon32BitFormats();
    void qmlSingletonLifecycleOwnership();
    void clipboardDatabaseFailureAndReopenLifecycle();
    void asyncJobCallerDestructionChurn();
    void parserAndFormatterBoundaryStress();
};

void TestSanitizer::sanitizerRuntimeActive() {
#ifndef VAST_SANITIZERS_ENABLED
    QSKIP("Built without VAST_ENABLE_SANITIZERS=ON");
#else
#if defined(__has_feature)
#define VAST_HAS_ASAN __has_feature(address_sanitizer)
#else
#define VAST_HAS_ASAN 0
#endif
#if !defined(__SANITIZE_ADDRESS__) && !VAST_HAS_ASAN
#error "VAST_SANITIZERS_ENABLED is set but AddressSanitizer is not enabled"
#endif
#undef VAST_HAS_ASAN
    const QString probePath = QStringLiteral(VAST_SANITIZER_PROBE_PATH);
    QVERIFY2(QFile::exists(probePath), qPrintable(probePath));

    struct ProbeCase {
        const char* mode;
        const char* expectedPattern;
    };

    const std::array<ProbeCase, 3> cases{{
        {"asan", "AddressSanitizer: heap-buffer-overflow"},
        {"ubsan", "runtime error: signed integer overflow"},
        {"lsan", "LeakSanitizer: detected memory leaks"},
    }};

    for (const ProbeCase& item : cases) {
        QProcess            proc;
        QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
        env.insert(QStringLiteral("ASAN_OPTIONS"), QStringLiteral("detect_leaks=1:halt_on_error=1:abort_on_error=0"));
        env.insert(QStringLiteral("UBSAN_OPTIONS"), QStringLiteral("print_stacktrace=1:halt_on_error=1"));
        // Clear any global suppression file so the probe's deliberate leak always fires.
        env.remove(QStringLiteral("LSAN_OPTIONS"));
        proc.setProcessEnvironment(env);

        proc.start(probePath, {QString::fromLatin1(item.mode)});
        QVERIFY2(proc.waitForStarted(5000), item.mode);
        QVERIFY2(proc.waitForFinished(15000), item.mode);

        const QByteArray stderrOut = proc.readAllStandardError();
        const bool       failed    = proc.exitStatus() != QProcess::NormalExit || proc.exitCode() != 0;
        QVERIFY2(failed, qPrintable(QStringLiteral("Expected non-zero exit for mode %1; stderr:\n%2").arg(QString::fromLatin1(item.mode), QString::fromUtf8(stderrOut))));
        QVERIFY2(stderrOut.contains(item.expectedPattern),
                 qPrintable(QStringLiteral("Mode %1 stderr did not contain '%2':\n%3")
                                .arg(QString::fromLatin1(item.mode), QString::fromLatin1(item.expectedPattern), QString::fromUtf8(stderrOut))));
    }
#endif
}

void TestSanitizer::imageQuantizerNon32BitFormats() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());

    struct FormatCase {
        const char*    name;
        const char*    ext;
        QImage::Format format;
    };

    const std::array<FormatCase, 8>          formats{{
        {"rgb888_png", "png", QImage::Format_RGB888},
        {"rgb888_bmp", "bmp", QImage::Format_RGB888},
        {"gray8_png", "png", QImage::Format_Grayscale8},
        {"indexed8_png", "png", QImage::Format_Indexed8},
        {"mono_png", "png", QImage::Format_Mono},
        {"argb32_png", "png", QImage::Format_ARGB32},
        {"argb32p_png", "png", QImage::Format_ARGB32_Premultiplied},
        {"rgba64_png", "png", QImage::Format_RGBA64},
    }};

    const std::array<std::pair<int, int>, 3> sizes{{
        {1, 1},
        {7, 5},
        {160, 113},
    }};

    for (const FormatCase& fmt : formats) {
        for (const auto& [w, h] : sizes) {
            const QString fileName = QStringLiteral("%1_%2x%3.%4").arg(QString::fromLatin1(fmt.name)).arg(w).arg(h).arg(QString::fromLatin1(fmt.ext));
            const QString path     = saveTestImage(dir, fileName, fmt.format, w, h);
            QVERIFY2(!path.isEmpty(), qPrintable(fileName));

            const material_color_utilities::Argb argb = quantizeImage(path, 64);
            QVERIFY2(argb != 0u, qPrintable(fileName));

            if (w == 7 && h == 5) {
                const SMaterialPaletteResult res = buildPalette(path, QStringLiteral("dark"), QStringLiteral("tonal-spot"), false, 64, 0.0);
                QVERIFY2(res.error.isEmpty(), qPrintable(res.error));
                QVERIFY(!res.colors.isEmpty());
            }
        }
    }
}

void TestSanitizer::qmlSingletonLifecycleOwnership() {
    for (int cycle = 0; cycle < 2; ++cycle) {
        auto  engine = std::make_unique<QQmlEngine>();

        auto* devices = AudioDevicesWatcher::create(engine.get(), engine.get());
        QVERIFY(devices != nullptr);
        QCOMPARE(QJSEngine::objectOwnership(devices), QJSEngine::CppOwnership);

        auto* profiles = AudioProfilesWatcher::create(engine.get(), engine.get());
        QVERIFY(profiles != nullptr);
        QCOMPARE(QJSEngine::objectOwnership(profiles), QJSEngine::CppOwnership);

        auto* search = vast::SearchEngine::create(engine.get(), engine.get());
        QVERIFY(search != nullptr);
        QCOMPARE(search->parent(), engine.get());
        QCOMPARE(QJSEngine::objectOwnership(search), QJSEngine::CppOwnership);
        const QPointer<vast::SearchEngine> searchGuard(search);

        auto*                              cache = ImageCache::create(engine.get(), engine.get());
        QVERIFY(cache != nullptr);
        QCOMPARE(ImageCache::instance(), cache);

        // Destroy the engine before the cache to verify QPointer<QQmlEngine>
        // handles engine teardown without a dangling-pointer dereference, and
        // that SearchEngine is destroyed with its parent engine.
        engine.reset();
        QVERIFY(searchGuard.isNull());
        const auto err = cache->saveProviderImage(QStringLiteral("image://prov/1"), QStringLiteral("san-key"));
        QVERIFY(!err.has_value());
        QCOMPARE(err.error(), ImageCacheError::NoEngine);

        delete cache;
        QCOMPARE(ImageCache::instance(), nullptr);
    }
}

void TestSanitizer::clipboardDatabaseFailureAndReopenLifecycle() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());

    vast::ClipboardDatabase db;
    const QString           badPath = dir.filePath(QStringLiteral("nonexistent_parent/nested/clip.db"));
    const auto              failed  = db.open(badPath);
    QVERIFY(!failed.has_value());
    QVERIFY(!db.isOpen());

    const QString goodPath = dir.filePath(QStringLiteral("clip.db"));
    for (int round = 0; round < 3; ++round) {
        const auto opened = db.open(goodPath);
        QVERIFY2(opened.has_value(), opened.has_value() ? "" : qPrintable(opened.error()));
        QVERIFY(db.isOpen());

        vast::ClipboardEntry entry    = vast::ClipboardContentClassifier::buildEntry(QStringLiteral("text/plain"), QByteArray("sanitizer payload ") + QByteArray::number(round),
                                                                                     QString{}, QStringLiteral("tst_sanitizer"));
        const auto           inserted = db.insert(entry);
        QVERIFY(inserted.has_value());

        const auto loaded = db.fetchAll();
        QVERIFY(loaded.has_value());
        QVERIFY(!loaded->isEmpty());

        db.close();
        QVERIFY(!db.isOpen());
    }
}

void TestSanitizer::asyncJobCallerDestructionChurn() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());

    const QString imgPath = saveTestImage(dir, QStringLiteral("churn.png"), QImage::Format_RGB888, 64, 64);
    QVERIFY(!imgPath.isEmpty());

    // Create a fake sysfs backlight directory so BrightnessManager::dispatchWrite
    // exercises real off-thread file I/O + QMetaObject::invokeMethod.
    const QString blDir = dir.filePath(QStringLiteral("fake_backlight"));
    QVERIFY(QDir().mkpath(blDir));
    {
        QFile maxFile(blDir + QStringLiteral("/max_brightness"));
        QVERIFY(maxFile.open(QIODevice::WriteOnly));
        maxFile.write("1000\n");
        QFile curFile(blDir + QStringLiteral("/brightness"));
        QVERIFY(curFile.open(QIODevice::WriteOnly));
        curFile.write("500\n");
    }

    QVariantList files;
    for (int i = 0; i < 32; ++i) {
        const QString rel = QStringLiteral("src/module_%1/file_%1.cpp").arg(i);
        files.append(QVariantMap{
            {QStringLiteral("relativePath"), rel},
            {QStringLiteral("relativePathNorm"), rel},
            {QStringLiteral("relativePathUtf8"), rel.toUtf8()},
        });
    }

    for (int iter = 0; iter < 5; ++iter) {
        {
            ColorMaterial material;
            material.setSource(QUrl::fromLocalFile(imgPath));
            material.setRescaleSize(32);
        }
        {
            const std::unique_ptr<vast::SearchEngine> engine(vast::SearchEngine::create(nullptr, nullptr));
            engine->searchFilesAsync(files, QStringLiteral("module file"));
            engine->searchFilesAsync(files, QString{});
        }
        {
            vast::DirectoryWalker walker;
            walker.setRoots({dir.path()});
            walker.setMaxDepth(2);
            walker.requestWalk();
        }
        {
            vast::BrightnessManager mgr;
            vast::DisplayMeta       meta{
                      .id            = QStringLiteral("fake-bl"),
                      .name          = QStringLiteral("Fake Backlight"),
                      .type          = vast::DisplayType::Backlight,
                      .backlightPath = std::filesystem::path(blDir.toStdString()),
                      .ddc           = {},
            };
            vast::BrightnessManager::WorkerMap workers;
            workers.emplace(meta.id, std::make_shared<vast::DisplayWorker>(std::move(meta), 50));
            mgr.publishDisplays(std::move(workers));
            mgr.setBrightness(QStringLiteral("fake-bl"), 20 + iter * 10);
        }
        {
            vast::ClipboardManager clip;
            const QString          dbPath = dir.filePath(QStringLiteral("clip_churn_%1.db").arg(iter));
            QVERIFY(clip.initialize(dbPath));
            clip.requestFullEntry(99999);
        }
        {
            vast::capture::CRegionSelectionController selection;
            selection.setStoragePathForTesting(dir.filePath(QStringLiteral("region_churn_%1.json").arg(iter)));
            vast::capture::CRegionCaptureExporter exporter;
            exporter.beginBatch(0, 0, 16, 16, dir.filePath(QStringLiteral("region_out_%1.png").arg(iter)), QStringLiteral("save"));
            exporter.cancelBatch();
            exporter.beginOcrBatch(0, 0, 16, 16, {QStringLiteral("eng")});
            exporter.cancelBatch();

            vast::capture::COcrLanguageManager ocrLangs;
            ocrLangs.setDirectoriesForTesting(dir.filePath(QStringLiteral("ocr_user_%1").arg(iter)), {});
            vast::capture::COcrTextSelectionController ocrSel;
            ocrSel.loadWords({QVariantMap{{QStringLiteral("text"), QStringLiteral("word")},
                                          {QStringLiteral("x"), 0.1},
                                          {QStringLiteral("y"), 0.1},
                                          {QStringLiteral("width"), 0.3},
                                          {QStringLiteral("height"), 0.3},
                                          {QStringLiteral("lineIndex"), 0},
                                          {QStringLiteral("paragraphIndex"), 0}}},
                             0, 0, 100, 50, QStringLiteral("word"));
            ocrSel.selectAll();
            ocrSel.clear();
            (void)vast::capture::COcrEngine::preprocessForOcr(QImage(32, 16, QImage::Format_ARGB32_Premultiplied));
            (void)vast::capture::COcrEngine::normalizeRecognizedText(QStringLiteral("hello\r\n  world  "));
        }
    }

    QThreadPool::globalInstance()->waitForDone(5000);
    drainExecutorAndEvents();
}

void TestSanitizer::parserAndFormatterBoundaryStress() {
    // FuzzyCore & FuzzyMatcher boundary strings (empty, multi-byte UTF-8, oversized >1024).
    const QString hugeHaystack(2048, QLatin1Char('a'));
    QVERIFY(!vast::fzy::hasMatch(QStringLiteral("abc"), QString{}));
    (void)vast::fzy::score(QStringLiteral("a"), hugeHaystack);
    (void)vast::fzy::scoredMatch(QStringLiteral("café 日本語"), QStringLiteral("CAFÉ 日本語 test"));
    (void)vast::fzy::matchPositions(QStringLiteral("ab"), QStringLiteral("axxxb"));
    (void)vast::FuzzyMatcher::fuzzyScore(QStringLiteral("kitten"), QStringLiteral("sitting"));
    (void)vast::FuzzyMatcher::fuzzyScore(QString{}, hugeHaystack.left(64));
    (void)vast::FuzzyMatcher::highlightedHtml(QStringLiteral("<b>test & café</b>"), QStringLiteral("caf"), QStringLiteral("#fff"));
    (void)vast::FuzzyMatcher::highlightedHtml(QStringLiteral("Mozilla Firefox"), QStringLiteral("firfeox"), QStringLiteral("#fff"));

    // vast::edit boundary stress (empty, Unicode, 64-char bit-parallel edge, >64-char banded fallback, huge haystack).
    const QString pat64    = QStringLiteral("abcdefgh").repeated(8);
    const QString pat80    = QStringLiteral("abcdefghij").repeated(8);
    const auto    masks64  = vast::edit::SPatternMasks::build(pat64);
    const auto    masks80  = vast::edit::SPatternMasks::build(pat80);
    const auto    masksUni = vast::edit::SPatternMasks::build(QStringLiteral("日本語 café"));
    (void)vast::edit::boundedOsa(QString(), hugeHaystack, 3);
    (void)vast::edit::cachedOsa(masks64, pat64, hugeHaystack.left(64), 4);
    (void)vast::edit::cachedOsa(masks80, pat80, hugeHaystack.left(80), 4);
    const auto subHit = vast::edit::cachedSubstringOsa(masksUni, QStringLiteral("日本語 café"), QStringLiteral("prefix 日本語 cafe suffix"), 2);
    if (subHit.matched)
        (void)vast::edit::alignSubstringMatch(QStringLiteral("日本語 café"), QStringLiteral("prefix 日本語 cafe suffix"), subHit.endPos, subHit.distance);
    (void)vast::edit::lcsLength(pat80, hugeHaystack.left(128));
    (void)vast::edit::cachedIndelRatio(masks64, pat64, hugeHaystack.left(64));

    // LrcParser: malformed YAML, extreme timestamps, plain text.
    const auto badYaml = vast::LrcParser::parseLyricsfile(QStringLiteral("::::\n\t[unterminated"), -5.0);
    QVERIFY(!badYaml.synced);
    (void)vast::LrcParser::parseLrc(QStringLiteral("[99999:99.999]<99999:99.999>word\n[00:00.00]"), 0.0);
    (void)vast::LrcParser::parsePlain(QStringLiteral("\n\nline 1\nline 2\n"));

    // SystemStatParsers: empty, malformed, and UINT64_MAX inputs.
    (void)vast::sysusage::parseCpuStat({});
    (void)vast::sysusage::parseCpuStat("cpu 18446744073709551615 0 0 0 0 0 0 0\ncpu0 bad data\n");
    (void)vast::sysusage::parseMemInfo("MemTotal: 99999999999999999999 kB\nMemAvailable: -1 kB\n");
    (void)vast::sysusage::parseUptimeSeconds("not-a-number 0.0");
    (void)vast::sysusage::parseNetDev("eth0: 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16\nbadline\n");
    (void)vast::sysusage::computeNetSpeedMiBps(std::numeric_limits<quint64>::max(), 0, 0.0);
    (void)vast::sysusage::parseOsRelease("PRETTY_NAME=\"Unclosed\nID=\n");
    (void)vast::sysusage::parseGraphicsOutputs("malformed", "OpenGL version string:", "");

    // KeyEventDecoder: EV_LED and EV_KEY edge codes.
    vast::KeyEventDecoder decoder;
    struct input_event    ev{};
    ev.type  = EV_LED;
    ev.code  = LED_CAPSL;
    ev.value = 1;
    QCOMPARE(decoder.applyEvent(ev, true), vast::KeyEventDecoder::Change::CapsLock);
    ev.type  = EV_KEY;
    ev.code  = KEY_NUMLOCK;
    ev.value = 1;
    QCOMPARE(decoder.applyEvent(ev, false), vast::KeyEventDecoder::Change::NumLock);

    // ClipboardContentClassifier: HTML slices, invalid UTF-8 bytes, normalization.
    const QByteArray invalidUtf8 = QByteArrayLiteral("\xFF\xFE\x80<p>hello &amp; world</p>");
    (void)vast::ClipboardContentClassifier::buildEntry(QStringLiteral("text/html"), invalidUtf8, QString{}, QString{});
    (void)vast::ClipboardContentClassifier::extractHtmlSlice(QStringLiteral("<div><b>test</b></div>"), 4);
    (void)vast::ClipboardContentClassifier::normalizeSearchText(QStringLiteral("Crème Brûlée — 123"));

    // SettingsQmlScanner: malformed QML file.
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString badQml = dir.filePath(QStringLiteral("Broken.qml"));
    {
        QFile f(badQml);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("import QtQuick\nSettingsCard { title: qsTr(\"unterminated\n SettingRow { /* unclosed");
    }
    vast::SettingsPageDescriptor desc;
    desc.pageIndex = 0;
    desc.pageLabel = QStringLiteral("Broken");
    desc.qmlFile   = QStringLiteral("Broken.qml");
    (void)vast::SettingsQmlScanner::scanFile(badQml, desc);

    // ColorUtils, MaterialTemperatureCache, PaletteBuilder, ColorPreview, AudioProfileFormat.
    (void)ColorUtils::fromString(QStringLiteral("#notacolor"));
    (void)ColorUtils::blendColors(QColor(Qt::red), QColor(Qt::blue), 1.5);
    (void)ColorUtils::hctToRgb(-720.0, 200.0, 150.0);
    (void)ColorUtils::createTonalColor(QColor(0, 0, 0), 100.0);

    MaterialTemperatureCache tempCache(material_color_utilities::Hct(0xFF4285F4u));
    (void)tempCache.complement();
    (void)tempCache.analogous(5, 12);

    (void)buildPaletteFromColor(QStringLiteral("invalid"), QStringLiteral("dark"), QStringLiteral("tonal-spot"), false, 0.0);
    const QString previewJson = ColorPreview::generateFromColor(QStringLiteral("#4285f4"), QStringLiteral("dark"), QStringLiteral("tonal-spot"));
    QVERIFY(!previewJson.isEmpty());
    const QString badPreview = ColorPreview::generate(dir.filePath(QStringLiteral("missing.png")), QStringLiteral("dark"), QStringLiteral("tonal-spot"));
    QVERIFY(!badPreview.isEmpty());

    QCOMPARE(formatProfileName(QStringLiteral("off")), QStringLiteral("Off"));
    QCOMPARE(formatProfileName(QStringLiteral("pro-audio")), QStringLiteral("Pro Audio"));
    QVERIFY(!formatProfileName(QStringLiteral("output:hdmi-stereo+input:analog-stereo")).isEmpty());
}

QTEST_MAIN(TestSanitizer)
#include "tst_sanitizer.moc"
