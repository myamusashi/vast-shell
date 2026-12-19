#include <qabstractitemmodel.h>
#include <qcoreapplication.h>
#include <qdir.h>
#include <qelapsedtimer.h>
#include <qeventloop.h>
#include <qfile.h>
#include <qhash.h>
#include <qobject.h>
#include <qiodevice.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qtranslator.h>
#include <qvariant.h>

#include <algorithm>
#include <memory>
#include <utility>
#include <vector>

#include "../../Search/SettingsQmlScanner.hpp"
#include "../../Search/SettingsSearchIndex.hpp"
#include "../../Search/SettingsSearchModel.hpp"

namespace {

    constexpr int K_TIMEOUT_MS = 10000;

    template <typename Predicate>
    bool spinUntil(Predicate predicate) {
        QElapsedTimer timer;
        timer.start();
        while (!predicate() && timer.elapsed() < K_TIMEOUT_MS)
            QCoreApplication::processEvents(QEventLoop::AllEvents, 5);
        return predicate();
    }

    void writeTextFile(const QString& path, const QString& contents) {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QFile f(path);
        QVERIFY2(f.open(QIODevice::WriteOnly | QIODevice::Text), qPrintable(path));
        f.write(contents.toUtf8());
        f.close();
    }

    class StubTranslator : public QTranslator {
      public:
        QHash<QString, QString> map;

        [[nodiscard]] QString   translate(const char* context, const char* sourceText, const char* /*disambiguation*/, int /*n*/) const override {
            const QString key = QString::fromUtf8(context) + QLatin1Char('|') + QString::fromUtf8(sourceText);
            return map.value(key);
        }
    };

    vast::SettingsPageDescriptor makePage(int pageIndex, const QString& pageLabel, const QString& qmlFile, const QString& groupLabel = {}) {
        vast::SettingsPageDescriptor desc;
        desc.pageIndex        = pageIndex;
        desc.pageLabel        = pageLabel;
        desc.sourcePageLabel  = pageLabel;
        desc.groupLabel       = groupLabel;
        desc.sourceGroupLabel = groupLabel;
        desc.qmlFile          = qmlFile;
        return desc;
    }

    bool hasEntry(const std::vector<vast::SettingsRawEntry>& entries, const QString& cardKey, const QString& optionClean) {
        return std::ranges::any_of(entries, [&](const vast::SettingsRawEntry& e) {
            const bool cardOk = e.cardKey == cardKey;
            if (optionClean.isEmpty())
                return cardOk && e.optionLabel.isEmpty();
            return cardOk && vast::SettingsQmlScanner::cleanOptionLabel(e.optionLabel) == optionClean;
        });
    }

}

class TestSettingsSearch : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void scannerExtractsCardsRowsConfigsAndChoices() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        writeTextFile(dir.filePath(QStringLiteral("Pages/SamplePage.qml")), QStringLiteral(R"qml(
            import QtQuick
            SettingsPageBase {
                SettingsCard {
                    title: qsTr("Window & Focus")
                    searchKeywords: ["Desktop", "Compositor"]

                    SettingRow {
                        description: cond ? qsTr("Override active.") : qsTr("Automatically switch drawers.")
                        label: qsTr("Follow Focus Monitor:")
                        StyledSwitch { checked: Configs.generals.followFocusMonitor }
                    }

                    SettingRow {
                        description: qsTr("Offset in milliseconds.")
                        label: qsTr("Lyrics timing offset (%1 ms):").arg(Configs.mediaPlayer.lyricsOffsetMs)
                    }

                    SettingRow {
                        description: qsTr("Encoder for video.")
                        label: qsTr("Video Codec")
                        SplitButton {
                            model: [
                                { display: "H.264", value: "h264" },
                                { display: "AV1", value: "av1" }
                            ]
                        }
                    }

                    AppSettingRow {
                        description: qsTr("Default terminal emulator.")
                        label: qsTr("Terminal:")
                    }
                }

                component AppSettingRow: SettingRow {
                    property string configValue
                }
            }
        )qml"));

        vast::SettingsPageDescriptor page;
        page.pageIndex  = 0;
        page.pageLabel  = QStringLiteral("General");
        page.groupLabel = QStringLiteral("General");
        page.pageIcon   = QStringLiteral("settings");
        page.qmlFile    = QStringLiteral("Pages/SamplePage.qml");

        const auto entries = vast::SettingsQmlScanner::scanPages(dir.path(), {page});
        QVERIFY(hasEntry(entries, QStringLiteral("Window & Focus"), QString()));
        QVERIFY(hasEntry(entries, QStringLiteral("Window & Focus"), QStringLiteral("Follow Focus Monitor")));
        QVERIFY(hasEntry(entries, QStringLiteral("Window & Focus"), QStringLiteral("Lyrics timing offset (ms)")));
        QVERIFY(hasEntry(entries, QStringLiteral("Window & Focus"), QStringLiteral("Video Codec")));
        QVERIFY(hasEntry(entries, QStringLiteral("Window & Focus"), QStringLiteral("Terminal")));

        // Verify Configs.* technicalKey, SplitButton display choices, and searchKeywords
        const auto followIt = std::ranges::find_if(
            entries, [](const vast::SettingsRawEntry& e) { return vast::SettingsQmlScanner::cleanOptionLabel(e.optionLabel) == QLatin1String("Follow Focus Monitor"); });
        QVERIFY(followIt != entries.end());
        QCOMPARE(followIt->technicalKey, QStringLiteral("generals.followFocusMonitor"));
        QCOMPARE(followIt->description, QStringLiteral("Automatically switch drawers."));
        QVERIFY(followIt->extraTerms.contains(QStringLiteral("follow focus monitor"), Qt::CaseInsensitive));

        const auto codecIt = std::ranges::find_if(
            entries, [](const vast::SettingsRawEntry& e) { return vast::SettingsQmlScanner::cleanOptionLabel(e.optionLabel) == QLatin1String("Video Codec"); });
        QVERIFY(codecIt != entries.end());
        QVERIFY(codecIt->extraTerms.contains(QStringLiteral("AV1")));
        QVERIFY(codecIt->extraTerms.contains(QStringLiteral("H.264")));

        const auto cardIt = std::ranges::find_if(entries, [](const vast::SettingsRawEntry& e) { return e.cardKey == QLatin1String("Window & Focus") && e.optionLabel.isEmpty(); });
        QVERIFY(cardIt != entries.end());
        QVERIFY(cardIt->extraTerms.contains(QStringLiteral("Compositor")));
    }

    void scannerFollowsSubcomponentsTabsAndSkipsModalLoader() {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());

        writeTextFile(dir.filePath(QStringLiteral("Pages/Volume/PlaybackTab.qml")), QStringLiteral(R"qml(
            SettingsCard {
                title: qsTr("Playback")
            }
        )qml"));
        writeTextFile(dir.filePath(QStringLiteral("Pages/Volume/ConfigurationTab.qml")), QStringLiteral(R"qml(
            ColumnLayout {
                SettingsCard {
                    title: qsTr("Level Meters")
                    SettingRow {
                        label: qsTr("Show Audio Level Meters:")
                        description: qsTr("Track live input and output levels.")
                    }
                }
            }
        )qml"));
        writeTextFile(dir.filePath(QStringLiteral("Pages/VolumePage.qml")), QStringLiteral(R"qml(
            import "./Volume"
            SettingsPageBase {
                TabLoader { tabIndex: 0; sourceComponent: PlaybackTab {} }
                TabLoader { tabIndex: 1; sourceComponent: ConfigurationTab {} }
                component TabLoader: Loader {
                    required property int tabIndex
                }
            }
        )qml"));

        writeTextFile(dir.filePath(QStringLiteral("Pages/Internet/WiredDeviceCard.qml")), QStringLiteral(R"qml(
            SettingsCard {
                title: qsTr("Wired")
                SettingRow { label: qsTr("Autoconnect:"); description: qsTr("Connect automatically.") }
            }
        )qml"));
        writeTextFile(dir.filePath(QStringLiteral("Pages/Internet/ConnectionEditorView.qml")), QStringLiteral(R"qml(
            Item {
                ConfirmDialog { title: qsTr("Discard Changes?") }
                SettingsCard { title: qsTr("Hidden Modal Card") }
            }
        )qml"));
        writeTextFile(dir.filePath(QStringLiteral("Pages/InternetPage.qml")), QStringLiteral(R"qml(
            import "./Internet"
            Item {
                Loader {
                    active: root.isEditing
                    sourceComponent: ConnectionEditorView {}
                }
                WiredDeviceCard {}
                SettingsCard {
                    title: qsTr("Wi-Fi")
                    SettingRow { label: qsTr("Enable Wi-Fi:") }
                }
            }
        )qml"));

        vast::SettingsPageDescriptor volPage;
        volPage.pageIndex = 10;
        volPage.pageLabel = QStringLiteral("Audio");
        volPage.qmlFile   = QStringLiteral("Pages/VolumePage.qml");

        vast::SettingsPageDescriptor netPage;
        netPage.pageIndex = 15;
        netPage.pageLabel = QStringLiteral("Network & Internet");
        netPage.qmlFile   = QStringLiteral("Pages/InternetPage.qml");

        const auto entries = vast::SettingsQmlScanner::scanPages(dir.path(), {volPage, netPage});
        QVERIFY(hasEntry(entries, QStringLiteral("Playback"), QString()));
        QVERIFY(hasEntry(entries, QStringLiteral("Level Meters"), QStringLiteral("Show Audio Level Meters")));
        QVERIFY(hasEntry(entries, QStringLiteral("Wired"), QStringLiteral("Autoconnect")));
        QVERIFY(hasEntry(entries, QStringLiteral("Wi-Fi"), QStringLiteral("Enable Wi-Fi")));
        // Modal Loader contents must NOT be indexed
        QVERIFY(!hasEntry(entries, QStringLiteral("Hidden Modal Card"), QString()));
        QVERIFY(!hasEntry(entries, QStringLiteral("Discard Changes?"), QString()));
    }

    void scannerCoversRealRepositorySettings() {
        const QString                                   settingsDir = QStringLiteral(VAST_SOURCE_DIR) + QStringLiteral("/Qml/Modules/Settings");

        const std::vector<vast::SettingsPageDescriptor> pages = {
            makePage(0, QStringLiteral("General"), QStringLiteral("Pages/GeneralPage.qml")),
            makePage(1, QStringLiteral("Language"), QStringLiteral("Pages/LanguagePage.qml")),
            makePage(2, QStringLiteral("Appearance"), QStringLiteral("Pages/AppearancePage.qml")),
            makePage(3, QStringLiteral("Wallpaper"), QStringLiteral("Pages/WallpaperPage.qml")),
            makePage(4, QStringLiteral("Top Bar"), QStringLiteral("Pages/BarPage.qml")),
            makePage(5, QStringLiteral("Media Player"), QStringLiteral("Pages/MediaPlayerPage.qml")),
            makePage(6, QStringLiteral("Weather"), QStringLiteral("Pages/WeatherPage.qml")),
            makePage(7, QStringLiteral("Notification"), QStringLiteral("Pages/NotificationPage.qml")),
            makePage(8, QStringLiteral("Clipboard"), QStringLiteral("Pages/ClipboardPage.qml")),
            makePage(9, QStringLiteral("Capture Video"), QStringLiteral("Pages/CaptureScreenVideoPage.qml")),
            makePage(10, QStringLiteral("Audio"), QStringLiteral("Pages/VolumePage.qml")),
            makePage(11, QStringLiteral("Privacy Nodes"), QStringLiteral("Pages/PrivacyNodesPage.qml")),
            makePage(12, QStringLiteral("Dock"), QStringLiteral("Pages/DockPage.qml")),
            makePage(13, QStringLiteral("Templates"), QStringLiteral("Pages/TemplatesPage.qml")),
            makePage(14, QStringLiteral("Overview"), QStringLiteral("Pages/OverviewPage.qml")),
            makePage(15, QStringLiteral("Network & Internet"), QStringLiteral("Pages/InternetPage.qml")),
            makePage(16, QStringLiteral("Bluetooth"), QStringLiteral("Pages/BluetoothPage.qml")),
            makePage(17, QStringLiteral("KDE Connect"), QStringLiteral("Pages/KDEConnectPage.qml")),
            makePage(18, QStringLiteral("Greeter"), QStringLiteral("Pages/GreeterPage.qml")),
            makePage(19, QStringLiteral("Idle"), QStringLiteral("Pages/IdlePage.qml")),
            makePage(20, QStringLiteral("Lockscreen"), QStringLiteral("Pages/LockscreenPage.qml")),
            makePage(21, QStringLiteral("About"), QStringLiteral("Pages/AboutPage.qml")),
            makePage(22, QStringLiteral("System Monitor"), QStringLiteral("Pages/PerformancePage.qml")),
            makePage(23, QStringLiteral("Monitors"), QStringLiteral("Pages/Hyprland/MonitorsPage.qml")),
            makePage(34, QStringLiteral("Window Rules"), QStringLiteral("Pages/Hyprland/WindowRulesPage.qml")),
            makePage(35, QStringLiteral("Layer Rules"), QStringLiteral("Pages/Hyprland/LayerRulesPage.qml")),
            makePage(36, QStringLiteral("Environment"), QStringLiteral("Pages/Hyprland/EnvironmentPage.qml")),
        };

        const auto entries = vast::SettingsQmlScanner::scanPages(settingsDir, pages);
        QVERIFY2(entries.size() >= 100, qPrintable(QStringLiteral("Unexpectedly few entries: %1").arg(entries.size())));

        // Every page must produce at least one indexed entry.
        for (const auto& p : pages) {
            const bool foundPage = std::ranges::any_of(entries, [&](const vast::SettingsRawEntry& e) { return e.pageIndex == p.pageIndex; });
            QVERIFY2(foundPage, qPrintable(QStringLiteral("No entries indexed for page %1 (%2)").arg(p.pageIndex).arg(p.qmlFile)));
        }

        // Previously missing or drifted items are automatically discovered:
        QVERIFY(hasEntry(entries, QStringLiteral("Window & Focus"), QStringLiteral("OSD Timer")));
        QVERIFY(hasEntry(entries, QStringLiteral("Preview Settings"), QStringLiteral("Show Truncated Notice")));
        QVERIFY(hasEntry(entries, QStringLiteral("Layout & Behavior"), QStringLiteral("Show All Workspaces")));
        QVERIFY(hasEntry(entries, QStringLiteral("Behavior & Appearance"), QStringLiteral("Blur Downsample Scale")));
        QVERIFY(hasEntry(entries, QStringLiteral("Player Preferences"), QStringLiteral("Lyrics timing offset (ms)")));
        QVERIFY(hasEntry(entries, QStringLiteral("Level Meters"), QStringLiteral("Show Audio Level Meters")));
        QVERIFY(hasEntry(entries, QStringLiteral("Monitors"), QStringLiteral("Scale")));
        QVERIFY(hasEntry(entries, QStringLiteral("Wired"), QString()));
        QVERIFY(hasEntry(entries, QStringLiteral("Rules"), QString()));
    }

    void rankingPrecisionAndCrossFieldQueries() {
        const QString                                   settingsDir = QStringLiteral(VAST_SOURCE_DIR) + QStringLiteral("/Qml/Modules/Settings");

        const std::vector<vast::SettingsPageDescriptor> pages = {
            makePage(0, QStringLiteral("General"), QStringLiteral("Pages/GeneralPage.qml"), QStringLiteral("General")),
            makePage(2, QStringLiteral("Appearance"), QStringLiteral("Pages/AppearancePage.qml"), QStringLiteral("Appearance")),
            makePage(3, QStringLiteral("Wallpaper"), QStringLiteral("Pages/WallpaperPage.qml"), QStringLiteral("Appearance")),
            makePage(7, QStringLiteral("Notification"), QStringLiteral("Pages/NotificationPage.qml"), QStringLiteral("Modules")),
            makePage(9, QStringLiteral("Capture Video"), QStringLiteral("Pages/CaptureScreenVideoPage.qml"), QStringLiteral("Modules")),
            makePage(12, QStringLiteral("Dock"), QStringLiteral("Pages/DockPage.qml"), QStringLiteral("Modules")),
            makePage(14, QStringLiteral("Overview"), QStringLiteral("Pages/OverviewPage.qml"), QStringLiteral("Modules")),
            makePage(16, QStringLiteral("Bluetooth"), QStringLiteral("Pages/BluetoothPage.qml"), QStringLiteral("Connectivity")),
            makePage(20, QStringLiteral("Lockscreen"), QStringLiteral("Pages/LockscreenPage.qml"), QStringLiteral("Session")),
        };

        auto entries = vast::SettingsQmlScanner::scanPages(settingsDir, pages);

        // Add representative dynamic Hyprland schema entries
        vast::SettingsRawEntry gapsEntry;
        gapsEntry.pageIndex    = 24;
        gapsEntry.pageLabel    = QStringLiteral("General");
        gapsEntry.groupLabel   = QStringLiteral("Hyprland Configurations");
        gapsEntry.cardKey      = QStringLiteral("Windows");
        gapsEntry.cardTitle    = QStringLiteral("Windows");
        gapsEntry.optionKey    = QStringLiteral("general.gaps_in");
        gapsEntry.optionLabel  = QStringLiteral("Gaps In");
        gapsEntry.description  = QStringLiteral("Gaps between windows");
        gapsEntry.technicalKey = QStringLiteral("general.gaps_in");
        gapsEntry.isDynamic    = true;
        entries.push_back(std::move(gapsEntry));

        vast::SettingsRawEntry gdkEntry;
        gdkEntry.pageIndex    = 36;
        gdkEntry.pageLabel    = QStringLiteral("Environment");
        gdkEntry.groupLabel   = QStringLiteral("Hyprland Configurations");
        gdkEntry.cardKey      = QStringLiteral("Environment Variables");
        gdkEntry.cardTitle    = QStringLiteral("Environment Variables");
        gdkEntry.optionKey    = QStringLiteral("GDK_BACKEND");
        gdkEntry.optionLabel  = QStringLiteral("GDK_BACKEND");
        gdkEntry.description  = QStringLiteral("GTK: use Wayland if available, otherwise fall back to X11.");
        gdkEntry.technicalKey = QStringLiteral("GDK_BACKEND");
        gdkEntry.isDynamic    = true;
        entries.push_back(std::move(gdkEntry));

        vast::SettingsSearchIndex index;
        index.setEntries(std::move(entries));

        // 1. Cross-field multi-word: "lockscreen blur" -> Lockscreen blur option first
        const auto lockBlur = index.search(QStringLiteral("lockscreen blur"), 5);
        QVERIFY(!lockBlur.empty());
        QCOMPARE(lockBlur.front().pageIndex, 20);
        QVERIFY(lockBlur.front().optionLabel.contains(QStringLiteral("Blur"), Qt::CaseInsensitive));

        // 2. Multi-word exact label (previously broken by threshold bug)
        const auto workspaces = index.search(QStringLiteral("show all workspaces"), 5);
        QVERIFY(!workspaces.empty());
        QCOMPARE(workspaces.front().pageIndex, 12);
        QCOMPARE(workspaces.front().optionLabel, QStringLiteral("Show All Workspaces"));

        // 3. Cross-field + specific row: "screen border shadow blur"
        const auto shadowBlur = index.search(QStringLiteral("screen border shadow blur"), 5);
        QVERIFY(!shadowBlur.empty());
        QCOMPARE(shadowBlur.front().pageIndex, 0);
        QCOMPARE(shadowBlur.front().optionLabel, QStringLiteral("Shadow Blur"));

        // 4. Description-intent query: "fps" -> Frame Rate (and "translucent" -> Enable Transparent Mode)
        const auto fpsHits = index.search(QStringLiteral("fps"), 5);
        QVERIFY(!fpsHits.empty());
        QCOMPARE(fpsHits.front().pageIndex, 9);
        QCOMPARE(fpsHits.front().optionLabel, QStringLiteral("Frame Rate"));

        const auto translucentHits = index.search(QStringLiteral("translucent"), 5);
        QVERIFY(!translucentHits.empty());
        QCOMPARE(translucentHits.front().pageIndex, 0);
        QCOMPARE(translucentHits.front().optionLabel, QStringLiteral("Enable Transparent Mode"));

        // 5. SplitButton choice auto-extracted: "av1" -> Video Codec
        const auto av1Hits = index.search(QStringLiteral("av1"), 5);
        QVERIFY(!av1Hits.empty());
        QCOMPARE(av1Hits.front().pageIndex, 9);
        QCOMPARE(av1Hits.front().optionLabel, QStringLiteral("Video Codec"));

        // 6. Technical Hyprland & Env keys
        const auto gapsHits = index.search(QStringLiteral("gaps_in"), 5);
        QVERIFY(!gapsHits.empty());
        QCOMPARE(gapsHits.front().pageIndex, 24);
        QCOMPARE(gapsHits.front().optionKey, QStringLiteral("general.gaps_in"));

        const auto gdkHits = index.search(QStringLiteral("GDK_BACKEND"), 5);
        QVERIFY(!gdkHits.empty());
        QCOMPARE(gdkHits.front().pageIndex, 36);

        // 7. Noise rejection: "osd" must rank OSD Timer #1 and not return long unrelated descriptions
        const auto osdHits = index.search(QStringLiteral("osd"), 10);
        QVERIFY(!osdHits.empty());
        QCOMPARE(osdHits.front().optionLabel, QStringLiteral("OSD Timer"));
        QVERIFY2(osdHits.size() <= 3, qPrintable(QStringLiteral("Too many noisy hits for 'osd': %1").arg(osdHits.size())));

        // 8. Typo tolerance (substitutions, deletions, and OSA transpositions):
        const auto btHits = index.search(QStringLiteral("blutooth"), 5);
        QVERIFY(!btHits.empty());
        QCOMPARE(btHits.front().pageIndex, 16);

        const auto btSwapHits = index.search(QStringLiteral("bluetooh"), 5);
        QVERIFY(!btSwapHits.empty());
        QCOMPARE(btSwapHits.front().pageIndex, 16);

        const auto wpHits = index.search(QStringLiteral("walpaper"), 5);
        QVERIFY(!wpHits.empty());
        QCOMPARE(wpHits.front().pageIndex, 3);

        const auto wpSwapHits = index.search(QStringLiteral("walpapre"), 5);
        QVERIFY(!wpSwapHits.empty());
        QCOMPARE(wpSwapHits.front().pageIndex, 3);

        const auto notifHits = index.search(QStringLiteral("notificaton"), 5);
        QVERIFY(!notifHits.empty());
        QCOMPARE(notifHits.front().pageIndex, 7);

        const auto notifSwapHits = index.search(QStringLiteral("notificaiton"), 5);
        QVERIFY(!notifSwapHits.empty());
        QCOMPARE(notifSwapHits.front().pageIndex, 7);
    }

    void dualLanguageRetranslate() {
        vast::SettingsRawEntry entry;
        entry.pageIndex          = 0;
        entry.pageLabel          = QStringLiteral("Umum");
        entry.sourcePageLabel    = QStringLiteral("General");
        entry.translationContext = QStringLiteral("GeneralPage");
        entry.cardKey            = QStringLiteral("Screen Border Shadow");
        entry.cardTitle          = QStringLiteral("Screen Border Shadow");
        entry.optionKey          = QStringLiteral("Shadow Blur");
        entry.optionLabel        = QStringLiteral("Shadow Blur:");
        entry.description        = QStringLiteral("Blur radius of the screen border and drawer shadow in pixels.");

        vast::SettingsSearchIndex index;
        index.setEntries({entry});

        StubTranslator translator;
        translator.map.insert(QStringLiteral("GeneralPage|Screen Border Shadow"), QStringLiteral("Bayangan Tepi Layar"));
        translator.map.insert(QStringLiteral("GeneralPage|Shadow Blur:"), QStringLiteral("Buram Bayangan:"));
        QCoreApplication::installTranslator(&translator);

        index.retranslate();

        // Indonesian query matches localized text
        const auto idHits = index.search(QStringLiteral("buram bayangan"), 5);
        QVERIFY(!idHits.empty());
        QCOMPARE(idHits.front().optionLabel, QStringLiteral("Buram Bayangan"));
        QCOMPARE(idHits.front().cardTitle, QStringLiteral("Bayangan Tepi Layar"));
        // Canonical cardKey stays English for locale-proof reveal
        QCOMPARE(idHits.front().cardKey, QStringLiteral("Screen Border Shadow"));

        // Canonical English query STILL matches even while Indonesian is active
        const auto enHits = index.search(QStringLiteral("shadow blur"), 5);
        QVERIFY(!enHits.empty());
        QCOMPARE(enHits.front().optionLabel, QStringLiteral("Buram Bayangan"));

        QCoreApplication::removeTranslator(&translator);
    }

    void multiWordHighlighting() {
        const QString html = vast::SettingsSearchIndex::highlightHtml(QStringLiteral("Blur Radius & <Alpha>"), QStringLiteral("lockscreen blur"), QStringLiteral("#ff00aa"));
        QVERIFY(html.contains(QStringLiteral("<span style=\"color:#ff00aa;font-weight:600;\">Blur</span>")));
        QVERIFY(html.contains(QStringLiteral("&amp;")));
        QVERIFY(html.contains(QStringLiteral("&lt;Alpha&gt;")));

        // Transposition typo highlights the full aligned word cleanly.
        const QString swapHtml = vast::SettingsSearchIndex::highlightHtml(QStringLiteral("Wallpaper & Style"), QStringLiteral("wallpapre"), QStringLiteral("#ff00aa"));
        QVERIFY(swapHtml.contains(QStringLiteral("<span style=\"color:#ff00aa;font-weight:600;\">Wallpaper</span>")));
        QVERIFY(swapHtml.contains(QStringLiteral("&amp; Style")));

        // 2-edit typo (dropped 'l' + swap 'er') still highlights matched letters.
        const QString typoHtml = vast::SettingsSearchIndex::highlightHtml(QStringLiteral("Wallpaper & Style"), QStringLiteral("walpapre"), QStringLiteral("#ff00aa"));
        QVERIFY(typoHtml.contains(QStringLiteral("<span style=\"color:#ff00aa;font-weight:600;\">")));
        QVERIFY(typoHtml.contains(QStringLiteral("paper</span>")));
    }

    void asyncModelLifecycleAndSignals() {
        const QString             settingsDir = QStringLiteral(VAST_SOURCE_DIR) + QStringLiteral("/Qml/Modules/Settings");

        vast::SettingsSearchModel model;
        QSignalSpy                indexedSpy(&model, &vast::SettingsSearchModel::indexedCountChanged);

        const QVariantList        pages = {
            QVariantMap{
                       {QStringLiteral("pageIndex"), 0},
                       {QStringLiteral("pageLabel"), QStringLiteral("General")},
                       {QStringLiteral("groupLabel"), QStringLiteral("General")},
                       {QStringLiteral("pageIcon"), QStringLiteral("settings")},
                       {QStringLiteral("qmlFile"), QStringLiteral("Pages/GeneralPage.qml")},
            },
        };

        model.indexSettings(settingsDir, pages);
        QVERIFY(spinUntil([&]() { return !model.indexing() && model.indexedCount() > 0; }));
        QVERIFY(indexedSpy.count() >= 1);

        model.setQuery(QStringLiteral("osd timer"));
        QCOMPARE(model.rowCount(), 1);
        QCOMPARE(model.count(), 1);

        const QVariantMap hit = model.entryAt(0);
        QCOMPARE(hit.value(QStringLiteral("pageIndex")).toInt(), 0);
        QCOMPARE(hit.value(QStringLiteral("optionLabel")).toString(), QStringLiteral("OSD Timer"));
        QCOMPARE(model.data(model.index(0, 0), static_cast<int>(vast::SettingsSearchModel::Roles::PageIconRole)).toString(), QStringLiteral("settings"));

        model.clear();
        QCOMPARE(model.count(), 0);

        // Destruction safety: destroy model while an async index is in flight
        auto transient = std::make_unique<vast::SettingsSearchModel>();
        transient->indexSettings(settingsDir, pages);
        transient.reset();
        QCoreApplication::processEvents(QEventLoop::AllEvents, 50);
    }
};

QTEST_MAIN(TestSettingsSearch)
#include "tst_settings_search.moc"
