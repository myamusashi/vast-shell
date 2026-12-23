#include "WallpaperFixtures.hpp"

#include <qcolor.h>
#include <qcoreapplication.h>
#include <qelapsedtimer.h>
#include <qeventloop.h>
#include <qfileinfo.h>
#include <qimage.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qurl.h>
#include <qvariant.h>

#include "../../Color/ColorMaterial.hpp"

namespace {

    constexpr int K_TIMEOUT_MS = 30000;
    constexpr int K_DRAIN_MS   = 2000;

    template <typename Predicate>
    bool spinUntil(Predicate predicate) {
        QElapsedTimer timer;
        timer.start();
        while (!predicate() && timer.elapsed() < K_TIMEOUT_MS)
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);
        return predicate();
    }

    // Waits on the signal, not on `ready`: `ready` still holds the previous
    // result while the next rebuild is in flight.
    bool waitForColorsChanged(ColorMaterial& material, const QVariantMap& before) {
        QSignalSpy    spy(&material, &ColorMaterial::colorsChanged);
        QElapsedTimer timer;
        timer.start();
        while (spy.isEmpty() && timer.elapsed() < K_TIMEOUT_MS)
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);
        return !spy.isEmpty() && material.colors() != before;
    }

    // Fixed budget, for cases where no signal is guaranteed.
    void drain(int budgetMs) {
        QElapsedTimer timer;
        timer.start();
        while (timer.elapsed() < budgetMs)
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);
    }

}

class TestColorMaterial : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void initTestCase();

    void startsIdleAndUnready();
    void clearsStateForEmptySource();
    void clearsStateForNonLocalSource();
    void reportsErrorForMissingFile();
    void errorClearsWhenSourceBecomesValid();
    void buildsPaletteForEveryFixture_data();
    void buildsPaletteForEveryFixture();
    void acceptsPlainAbsolutePathWithoutScheme();
    void repeatedSourceChangeEmitsOnce();
    void settingUnchangedPropertyDoesNotNotify();
    void inFlightResultCannotResurrectClearedState();
    void darkModeToggleChangesColors();
    void schemeChangeChangesColors();
    void rescaleSizeChangeKeepsPaletteValid();
    void nonPositiveRescaleSizeClampsAndKeepsPaletteValid();
    void contrastLevelChangeKeepsPaletteValid();
    void smartToggleKeepsPaletteValid();
    void colorModeAndDarkModeStaySynced();
    void autoColorModeResolvesDarkAndLightImages();
    void tintedSurfacesToggleChangesColors();

  private:
    QStringList mImages;
};

void TestColorMaterial::initTestCase() {
    QString error;
    QVERIFY2(vast::test::requireWallpaperFixtures(error), qPrintable(error));
    mImages = vast::test::wallpaperFixtures();
    QCOMPARE(mImages.size(), 20);
}

void TestColorMaterial::startsIdleAndUnready() {
    ColorMaterial material;

    QCOMPARE(material.source(), QUrl());
    QCOMPARE(material.rescaleSize(), 128);
    QCOMPARE(material.darkMode(), true);
    QCOMPARE(material.colorMode(), ColorMaterial::Dark);
    QCOMPARE(material.tintedSurfaces(), false);
    QCOMPARE(material.resolvedDarkMode(), true);
    QCOMPARE(material.scheme(), ColorMaterial::TonalSpot);
    QCOMPARE(material.contrastLevel(), 0.0);
    QCOMPARE(material.smart(), false);
    QVERIFY(!material.ready());
    QVERIFY(material.error().isEmpty());
    QVERIFY(material.colors().isEmpty());
}

// An unset source yields an empty palette and no error.
void TestColorMaterial::clearsStateForEmptySource() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));
    QVERIFY(!material.colors().isEmpty());

    material.setSource(QUrl());
    QVERIFY(waitForColorsChanged(material, material.colors()));
    QVERIFY(material.colors().isEmpty());
    QVERIFY(material.error().isEmpty());
}

// A non-local source clears the palette and never becomes ready.
void TestColorMaterial::clearsStateForNonLocalSource() {
    ColorMaterial material;
    material.setSource(QUrl(QStringLiteral("https://example.invalid/wallpaper.png")));

    drain(K_DRAIN_MS);
    QVERIFY(material.colors().isEmpty());
    QVERIFY(material.error().isEmpty());
    QVERIFY(!material.ready());
}

void TestColorMaterial::reportsErrorForMissingFile() {
    ColorMaterial material;
    QSignalSpy    spy(&material, &ColorMaterial::errorChanged);

    material.setSource(QUrl::fromLocalFile(QStringLiteral("/nonexistent/vast-colormaterial-fixture.jpg")));
    QVERIFY(spinUntil([&material] { return !material.error().isEmpty(); }));
    QVERIFY(!material.ready());
    QVERIFY(material.colors().isEmpty());
    QCOMPARE(spy.count(), 1);
}

// A later good source must clear a stale error.
void TestColorMaterial::errorClearsWhenSourceBecomesValid() {
    ColorMaterial material;

    material.setSource(QUrl::fromLocalFile(QStringLiteral("/nonexistent/vast-colormaterial-fixture.jpg")));
    QVERIFY(spinUntil([&material] { return !material.error().isEmpty(); }));

    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready() && material.error().isEmpty(); }));
    QVERIFY(!material.colors().isEmpty());
}

void TestColorMaterial::buildsPaletteForEveryFixture_data() {
    QTest::addColumn<QString>("image");
    for (const QString& image : vast::test::wallpaperFixtures())
        QTest::newRow(qPrintable(QFileInfo(image).fileName().toUtf8().constData())) << image;
}

void TestColorMaterial::buildsPaletteForEveryFixture() {
    QFETCH(QString, image);

    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(image));
    QVERIFY2(spinUntil([&material] { return material.ready(); }), qPrintable(material.error()));

    const QVariantMap colors = material.colors();
    for (const QString& role : {QStringLiteral("primary"), QStringLiteral("onPrimary"), QStringLiteral("surface"), QStringLiteral("onSurface"), QStringLiteral("background"),
                                QStringLiteral("error"), QStringLiteral("surfaceContainer"), QStringLiteral("outline"), QStringLiteral("secondary"), QStringLiteral("tertiary")})
        QVERIFY2(colors.contains(role), qPrintable(QStringLiteral("missing %1").arg(role)));

    for (auto it = colors.constBegin(); it != colors.constEnd(); ++it) {
        const QString value = it.value().toString();
        QVERIFY2(value.size() == 7 && value.startsWith(QLatin1Char('#')), qPrintable(QStringLiteral("%1 = %2").arg(it.key(), value)));
    }

    // QML reads sourceColor for previews and the map for bindings; they must
    // agree.
    QCOMPARE(material.sourceColor().name(QColor::HexRgb).toUpper(), colors.value(QStringLiteral("sourceColor")));
    QVERIFY(material.sourceColor().isValid());
}

// MPRIS art paths arrive as scheme-less absolute paths.
void TestColorMaterial::acceptsPlainAbsolutePathWithoutScheme() {
    ColorMaterial material;
    const QUrl    bare(mImages.first());
    QVERIFY(bare.scheme().isEmpty());

    material.setSource(bare);
    QVERIFY2(spinUntil([&material] { return material.ready(); }), qPrintable(material.error()));
    QVERIFY(!material.colors().isEmpty());
}

// A burst of changes must coalesce into one rebuild.
void TestColorMaterial::repeatedSourceChangeEmitsOnce() {
    ColorMaterial material;
    QSignalSpy    colorsSpy(&material, &ColorMaterial::colorsChanged);

    for (const QString& image : mImages)
        material.setSource(QUrl::fromLocalFile(image));

    QVERIFY(spinUntil([&material] { return material.ready(); }));
    QCOMPARE(colorsSpy.count(), 1);
    QCOMPARE(material.source().toLocalFile(), mImages.last());
}

void TestColorMaterial::settingUnchangedPropertyDoesNotNotify() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));

    QSignalSpy sourceSpy(&material, &ColorMaterial::sourceChanged);
    QSignalSpy darkSpy(&material, &ColorMaterial::darkModeChanged);
    QSignalSpy colorsSpy(&material, &ColorMaterial::colorsChanged);

    material.setSource(QUrl::fromLocalFile(mImages.first()));
    material.setDarkMode(material.darkMode());
    QCoreApplication::processEvents(QEventLoop::AllEvents, 50);

    QCOMPARE(sourceSpy.count(), 0);
    QCOMPARE(darkSpy.count(), 0);
    QCOMPARE(colorsSpy.count(), 0);
}

void TestColorMaterial::inFlightResultCannotResurrectClearedState() {
    ColorMaterial material;

    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QCoreApplication::processEvents(QEventLoop::AllEvents, 20);

    material.setSource(QUrl());
    QVERIFY(spinUntil([&material] { return material.colors().isEmpty(); }));
    QVERIFY(!material.ready());
    // Give any queued job ample time to land; it must be discarded.
    drain(K_DRAIN_MS);
    QVERIFY2(material.colors().isEmpty(), "a superseded result repopulated the palette after the source was cleared");
    QVERIFY(material.error().isEmpty());
}

void TestColorMaterial::darkModeToggleChangesColors() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));
    const QVariantMap darkColors = material.colors();

    material.setDarkMode(false);
    QVERIFY2(waitForColorsChanged(material, darkColors), "darkMode toggle produced an identical palette");
    QVERIFY(material.error().isEmpty());
}

void TestColorMaterial::schemeChangeChangesColors() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));
    const QVariantMap tonalSpot = material.colors();

    material.setScheme(ColorMaterial::Fidelity);
    QVERIFY2(waitForColorsChanged(material, tonalSpot), "fidelity scheme produced the tonal-spot palette");
    QVERIFY(material.error().isEmpty());
}

void TestColorMaterial::rescaleSizeChangeKeepsPaletteValid() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));

    material.setRescaleSize(64);
    drain(K_DRAIN_MS);
    QVERIFY(material.ready());
    QVERIFY(!material.colors().isEmpty());
    QVERIFY(material.error().isEmpty());
    QVERIFY(material.colors().contains(QStringLiteral("primary")));
}

void TestColorMaterial::nonPositiveRescaleSizeClampsAndKeepsPaletteValid() {
    ColorMaterial material;
    material.setRescaleSize(0);
    QCOMPARE(material.rescaleSize(), 1);
    material.setRescaleSize(-32);
    QCOMPARE(material.rescaleSize(), 1);

    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY2(spinUntil([&material] { return material.ready(); }), qPrintable(material.error()));
    QVERIFY(material.error().isEmpty());
    QVERIFY(material.colors().contains(QStringLiteral("primary")));
}

void TestColorMaterial::contrastLevelChangeKeepsPaletteValid() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));
    const QVariantMap normal = material.colors();

    material.setContrastLevel(1.0);
    QVERIFY2(waitForColorsChanged(material, normal), "contrastLevel 1.0 produced the default palette");
    QVERIFY(material.error().isEmpty());
}

void TestColorMaterial::smartToggleKeepsPaletteValid() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));

    material.setSmart(true);
    drain(K_DRAIN_MS);
    QVERIFY(material.ready());
    QVERIFY(material.error().isEmpty());
    QVERIFY(material.colors().contains(QStringLiteral("primary")));
}

void TestColorMaterial::colorModeAndDarkModeStaySynced() {
    ColorMaterial material;
    QSignalSpy    modeSpy(&material, &ColorMaterial::colorModeChanged);
    QSignalSpy    darkSpy(&material, &ColorMaterial::darkModeChanged);
    QSignalSpy    resolvedSpy(&material, &ColorMaterial::resolvedDarkModeChanged);

    material.setColorMode(ColorMaterial::Light);
    QCOMPARE(material.colorMode(), ColorMaterial::Light);
    QCOMPARE(material.darkMode(), false);
    QCOMPARE(material.resolvedDarkMode(), false);
    QCOMPARE(modeSpy.count(), 1);
    QCOMPARE(darkSpy.count(), 1);
    QCOMPARE(resolvedSpy.count(), 1);

    material.setDarkMode(true);
    QCOMPARE(material.colorMode(), ColorMaterial::Dark);
    QCOMPARE(material.darkMode(), true);
    QCOMPARE(material.resolvedDarkMode(), true);
    QCOMPARE(modeSpy.count(), 2);
    QCOMPARE(darkSpy.count(), 2);
    QCOMPARE(resolvedSpy.count(), 2);
}

void TestColorMaterial::autoColorModeResolvesDarkAndLightImages() {
    QTemporaryDir dir;
    QVERIFY(dir.isValid());

    auto makeImage = [&](const QString& name, const QColor& base, const QColor& accent) {
        QImage image(64, 64, QImage::Format_RGB32);
        image.fill(base);
        for (int y = 0; y < 12; ++y)
            for (int x = 0; x < 64; ++x)
                image.setPixelColor(x, y, accent);
        const QString path = dir.filePath(name);
        image.save(path, "PNG");
        return path;
    };

    const QString darkPath  = makeImage(QStringLiteral("dark.png"), QColor(0x18, 0x0C, 0x10), QColor(0xCC, 0x22, 0x44));
    const QString lightPath = makeImage(QStringLiteral("light.png"), QColor(0xE8, 0xF2, 0xFF), QColor(0x22, 0x66, 0xCC));

    ColorMaterial material;
    material.setColorMode(ColorMaterial::Auto);
    material.setSource(QUrl::fromLocalFile(darkPath));
    QVERIFY2(spinUntil([&material] { return material.ready(); }), qPrintable(material.error()));
    QCOMPARE(material.resolvedDarkMode(), true);
    const QVariantMap darkColors = material.colors();

    QSignalSpy        resolvedSpy(&material, &ColorMaterial::resolvedDarkModeChanged);
    material.setSource(QUrl::fromLocalFile(lightPath));
    QVERIFY2(waitForColorsChanged(material, darkColors), "switching from dark to light image in Auto mode did not change palette");
    QCOMPARE(material.resolvedDarkMode(), false);
    QCOMPARE(resolvedSpy.count(), 1);
}

void TestColorMaterial::tintedSurfacesToggleChangesColors() {
    ColorMaterial material;
    material.setSource(QUrl::fromLocalFile(mImages.first()));
    QVERIFY(spinUntil([&material] { return material.ready(); }));
    const QVariantMap plainColors = material.colors();

    material.setTintedSurfaces(true);
    QVERIFY2(waitForColorsChanged(material, plainColors), "tintedSurfaces toggle produced an identical palette");
    QVERIFY(material.error().isEmpty());
}

QTEST_MAIN(TestColorMaterial)
#include "tst_colormaterial.moc"
