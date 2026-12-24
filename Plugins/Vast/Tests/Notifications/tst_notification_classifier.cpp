#include <qstring.h>
#include <qtest.h>
#include <qvariant.h>

#include "../../Notifications/NotificationClassifier.hpp"

class TestNotificationClassifier : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void discordChannelMessagesStackTogether();
    void discordChannelAlternateSummaryFormat();
    void discordDirectMessage();
    void telegramGroupBothFormatsMatchSameGroupKey();
    void telegramBoldHtmlSenderPrefix();
    void telegramDirectMessage();
    void elementSlackWhatsappPatterns();
    void browserOriginSplitsWebApps();
    void chromiumBodyOriginWhatsAppWeb();
    void zapfastAndSereinMessengers();
    void explicitHintOverridesHeuristics();
    void genericAppStacksByAppKey();
    void guardsAgainstUrlsTimestampsAndNoiseParentheticals();
    void emptyAppFallsBackGracefully();
};

void TestNotificationClassifier::discordChannelMessagesStackTogether() {
    const auto a = vast::NotificationClassifier::classifyNotification(QStringLiteral("Vesktop"), QStringLiteral("vesktop.desktop"), QStringLiteral("Alice (#general, Vast Shell)"),
                                                                      QStringLiteral("Check out the PR"), {}, false);
    const auto b = vast::NotificationClassifier::classifyNotification(QStringLiteral("Vesktop"), QStringLiteral("vesktop"), QStringLiteral("Bob (#general, Vast Shell)"),
                                                                      QStringLiteral("Looks great!"), {}, false);

    QVERIFY(a.isConversation);
    QVERIFY(b.isConversation);
    QCOMPARE(a.groupKey, b.groupKey);
    QCOMPARE(a.groupTitle, QStringLiteral("#general · Vast Shell"));
    QCOMPARE(a.senderName, QStringLiteral("Alice"));
    QCOMPARE(b.senderName, QStringLiteral("Bob"));
    QCOMPARE(a.displayBody, QStringLiteral("Check out the PR"));
}

void TestNotificationClassifier::discordChannelAlternateSummaryFormat() {
    const auto info = vast::NotificationClassifier::classifyNotification(QStringLiteral("Discord"), QStringLiteral("discord"), QStringLiteral("#dev (Vast Shell)"),
                                                                         QStringLiteral("Alice: Shipped it"), {}, false);

    QVERIFY(info.isConversation);
    QCOMPARE(info.groupTitle, QStringLiteral("#dev · Vast Shell"));
    QCOMPARE(info.senderName, QStringLiteral("Alice"));
    QCOMPARE(info.displayBody, QStringLiteral("Shipped it"));
}

void TestNotificationClassifier::discordDirectMessage() {
    const auto info = vast::NotificationClassifier::classifyNotification(QStringLiteral("Discord"), QStringLiteral("discord"), QStringLiteral("Alice"),
                                                                         QStringLiteral("Are you online?"), {}, true);

    QVERIFY(info.isConversation);
    QCOMPARE(info.groupKey, QStringLiteral("discord::dm::alice"));
    QCOMPARE(info.groupTitle, QStringLiteral("Alice"));
    QCOMPARE(info.senderName, QStringLiteral("Alice"));
    QCOMPARE(info.displayBody, QStringLiteral("Are you online?"));
}

void TestNotificationClassifier::telegramGroupBothFormatsMatchSameGroupKey() {
    const auto formatA = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"),
                                                                            QStringLiteral("Arch Linux Group"), QStringLiteral("Alice: Anyone on kernel 6.14?"), {}, true);
    const auto formatB = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"),
                                                                            QStringLiteral("Bob (Arch Linux Group)"), QStringLiteral("Running smoothly here"), {}, true);

    QVERIFY(formatA.isConversation);
    QVERIFY(formatB.isConversation);
    QCOMPARE(formatA.groupKey, formatB.groupKey);
    QCOMPARE(formatA.groupTitle, QStringLiteral("Arch Linux Group"));
    QCOMPARE(formatB.groupTitle, QStringLiteral("Arch Linux Group"));
    QCOMPARE(formatA.senderName, QStringLiteral("Alice"));
    QCOMPARE(formatA.displayBody, QStringLiteral("Anyone on kernel 6.14?"));
    QCOMPARE(formatB.senderName, QStringLiteral("Bob"));
    QCOMPARE(formatB.displayBody, QStringLiteral("Running smoothly here"));
}

void TestNotificationClassifier::telegramBoldHtmlSenderPrefix() {
    const auto info = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"), QStringLiteral("Dev Team"),
                                                                         QStringLiteral("<b>Charlie</b>: Ready to merge"), {}, true);

    QVERIFY(info.isConversation);
    QCOMPARE(info.groupTitle, QStringLiteral("Dev Team"));
    QCOMPARE(info.senderName, QStringLiteral("Charlie"));
    QCOMPARE(info.displayBody, QStringLiteral("Ready to merge"));
}

void TestNotificationClassifier::telegramDirectMessage() {
    const auto a = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"), QStringLiteral("Mom"),
                                                                      QStringLiteral("Call me later"), {}, true);
    const auto b = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"), QStringLiteral("Dev Team"),
                                                                      QStringLiteral("Alice: Hello"), {}, true);

    QVERIFY(a.isConversation);
    QVERIFY(a.groupKey != b.groupKey);
    QCOMPARE(a.groupTitle, QStringLiteral("Mom"));
    QCOMPARE(a.displayBody, QStringLiteral("Call me later"));
}

void TestNotificationClassifier::elementSlackWhatsappPatterns() {
    const auto element = vast::NotificationClassifier::classifyNotification(QStringLiteral("Element"), QStringLiteral("element-desktop"), QStringLiteral("Alice in #design"),
                                                                            QStringLiteral("Updated mockups"), {}, false);
    QVERIFY(element.isConversation);
    QCOMPARE(element.groupTitle, QStringLiteral("#design"));
    QCOMPARE(element.senderName, QStringLiteral("Alice"));

    const auto atGroup = vast::NotificationClassifier::classifyNotification(QStringLiteral("Signal"), QStringLiteral("signal-desktop"), QStringLiteral("Bob @ Weekend Crew"),
                                                                            QStringLiteral("See you at 8"), {}, false);
    QVERIFY(atGroup.isConversation);
    QCOMPARE(atGroup.groupTitle, QStringLiteral("Weekend Crew"));
    QCOMPARE(atGroup.senderName, QStringLiteral("Bob"));

    const auto colonGroup = vast::NotificationClassifier::classifyNotification(QStringLiteral("Slack"), QStringLiteral("slack"), QStringLiteral("Engineering: Dana"),
                                                                               QStringLiteral("Deploy done"), {}, false);
    QVERIFY(colonGroup.isConversation);
    QCOMPARE(colonGroup.groupTitle, QStringLiteral("Engineering"));
    QCOMPARE(colonGroup.senderName, QStringLiteral("Dana"));
}

void TestNotificationClassifier::browserOriginSplitsWebApps() {
    const QVariantMap waHints{{QStringLiteral("x-kde-origin-name"), QStringLiteral("https://web.whatsapp.com/chat")}};
    const QVariantMap ghHints{{QStringLiteral("x-kde-origin-name"), QStringLiteral("github.com")}};

    const auto        wa = vast::NotificationClassifier::classifyNotification(QStringLiteral("Firefox"), QStringLiteral("firefox"), QStringLiteral("Family"),
                                                                              QStringLiteral("Dad: Dinner at 7"), waHints, false);
    const auto        gh = vast::NotificationClassifier::classifyNotification(QStringLiteral("Firefox"), QStringLiteral("firefox"), QStringLiteral("PR #42 merged"),
                                                                              QStringLiteral("vast-shell"), ghHints, false);

    QVERIFY(wa.isConversation);
    QCOMPARE(wa.appDisplayName, QStringLiteral("WhatsApp"));
    QCOMPARE(wa.groupTitle, QStringLiteral("Family"));
    QCOMPARE(wa.senderName, QStringLiteral("Dad"));
    QCOMPARE(wa.displayBody, QStringLiteral("Dinner at 7"));

    QVERIFY(!gh.isConversation);
    QCOMPARE(gh.appDisplayName, QStringLiteral("github.com"));
    QVERIFY(wa.appKey != gh.appKey);
    QVERIFY(wa.groupKey != gh.groupKey);
}

void TestNotificationClassifier::chromiumBodyOriginWhatsAppWeb() {
    const auto plain = vast::NotificationClassifier::classifyNotification(QStringLiteral("Chromium"), QStringLiteral("chromium"), QStringLiteral("Family Group"),
                                                                          QStringLiteral("web.whatsapp.com\n\nDad: Dinner at 7"), {}, false);
    QVERIFY(plain.isConversation);
    QCOMPARE(plain.appDisplayName, QStringLiteral("WhatsApp"));
    QCOMPARE(plain.groupTitle, QStringLiteral("Family Group"));
    QCOMPARE(plain.senderName, QStringLiteral("Dad"));
    QCOMPARE(plain.displayBody, QStringLiteral("Dinner at 7"));

    const auto html = vast::NotificationClassifier::classifyNotification(QStringLiteral("Brave"), QStringLiteral("brave-browser"), QStringLiteral("Family Group"),
                                                                         QStringLiteral("<a href=\"https://web.whatsapp.com\">web.whatsapp.com</a>\n\nMom: On my way"), {}, false);
    QVERIFY(html.isConversation);
    QCOMPARE(html.appDisplayName, QStringLiteral("WhatsApp"));
    QCOMPARE(html.groupTitle, QStringLiteral("Family Group"));
    QCOMPARE(html.senderName, QStringLiteral("Mom"));
    QCOMPARE(html.displayBody, QStringLiteral("On my way"));
}

void TestNotificationClassifier::zapfastAndSereinMessengers() {
    const auto zfGroupA = vast::NotificationClassifier::classifyNotification(QStringLiteral("ZapFast"), QStringLiteral("rocks.zapfast.ZapFast"), QStringLiteral("Friends"),
                                                                             QStringLiteral("Alice: Coffee later?"), {}, false);
    const auto zfGroupB = vast::NotificationClassifier::classifyNotification(QStringLiteral("ZapFast"), QStringLiteral("rocks.zapfast.ZapFast"), QStringLiteral("Friends"),
                                                                             QStringLiteral("Bob: Count me in"), {}, false);
    const auto zfDm     = vast::NotificationClassifier::classifyNotification(QStringLiteral("ZapFast"), QStringLiteral("rocks.zapfast.ZapFast"), QStringLiteral("Alice"),
                                                                             QStringLiteral("Sent you the link"), {}, false);

    QVERIFY(zfGroupA.isConversation);
    QCOMPARE(zfGroupA.groupKey, zfGroupB.groupKey);
    QCOMPARE(zfGroupA.groupTitle, QStringLiteral("Friends"));
    QCOMPARE(zfGroupA.senderName, QStringLiteral("Alice"));
    QCOMPARE(zfGroupA.displayBody, QStringLiteral("Coffee later?"));
    QVERIFY(zfDm.isConversation);
    QVERIFY(zfDm.groupKey != zfGroupA.groupKey);

    const auto sereinA = vast::NotificationClassifier::classifyNotification(QStringLiteral("Serein"), QStringLiteral("serein"), QStringLiteral("Alice (#general, Vast)"),
                                                                            QStringLiteral("New release out"), {}, false);
    const auto sereinB = vast::NotificationClassifier::classifyNotification(QStringLiteral("Serein"), QStringLiteral("serein"), QStringLiteral("Bob (#general, Vast)"),
                                                                            QStringLiteral("Awesome!"), {}, false);
    const auto sereinDm =
        vast::NotificationClassifier::classifyNotification(QStringLiteral("Serein"), QStringLiteral("serein"), QStringLiteral("Alice"), QStringLiteral("Hey!"), {}, false);

    QVERIFY(sereinA.isConversation);
    QCOMPARE(sereinA.groupKey, sereinB.groupKey);
    QCOMPARE(sereinA.groupTitle, QStringLiteral("#general · Vast"));
    QCOMPARE(sereinA.senderName, QStringLiteral("Alice"));
    QVERIFY(sereinDm.isConversation);
    QVERIFY(sereinDm.groupKey != sereinA.groupKey);
}

void TestNotificationClassifier::explicitHintOverridesHeuristics() {
    const QVariantMap hints{{QStringLiteral("x-kde-thread-id"), QStringLiteral("room-42")}, {QStringLiteral("category"), QStringLiteral("im.received")}};
    const auto        a =
        vast::NotificationClassifier::classifyNotification(QStringLiteral("CustomChat"), QString(), QStringLiteral("Topic A"), QStringLiteral("Alice: hi"), hints, false);
    const auto b = vast::NotificationClassifier::classifyNotification(QStringLiteral("CustomChat"), QString(), QStringLiteral("Topic B"), QStringLiteral("Bob: yo"), hints, false);

    QVERIFY(a.isConversation);
    QCOMPARE(a.groupKey, b.groupKey);
    QCOMPARE(a.senderName, QStringLiteral("Alice"));
    QCOMPARE(b.senderName, QStringLiteral("Bob"));
}

void TestNotificationClassifier::genericAppStacksByAppKey() {
    const auto a = vast::NotificationClassifier::classifyNotification(QStringLiteral("Steam"), QStringLiteral("steam"), QStringLiteral("Download complete"),
                                                                      QStringLiteral("Hollow Knight"), {}, false);
    const auto b = vast::NotificationClassifier::classifyNotification(QStringLiteral("Steam"), QStringLiteral("steam"), QStringLiteral("Friend online"),
                                                                      QStringLiteral("PlayerOne (In-Game)"), {}, false);

    QVERIFY(!a.isConversation);
    QVERIFY(!b.isConversation);
    QCOMPARE(a.groupKey, QStringLiteral("steam"));
    QCOMPARE(a.groupKey, b.groupKey);
    QVERIFY(a.groupTitle.isEmpty());
}

void TestNotificationClassifier::guardsAgainstUrlsTimestampsAndNoiseParentheticals() {
    const auto urlBody = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"), QStringLiteral("Alice"),
                                                                            QStringLiteral("https://example.com/test"), {}, true);
    QVERIFY(urlBody.isConversation);
    QCOMPARE(urlBody.groupKey, QStringLiteral("org.telegram.desktop::dm::alice"));
    QCOMPARE(urlBody.displayBody, QStringLiteral("https://example.com/test"));

    const auto noiseParen = vast::NotificationClassifier::classifyNotification(QStringLiteral("Telegram Desktop"), QStringLiteral("org.telegram.desktop"),
                                                                               QStringLiteral("Alice (12:30)"), QStringLiteral("Hello"), {}, true);
    QCOMPARE(noiseParen.groupKey, QStringLiteral("org.telegram.desktop::dm::alice (12:30)"));
}

void TestNotificationClassifier::emptyAppFallsBackGracefully() {
    const auto info = vast::NotificationClassifier::classifyNotification(QString(), QString(), QStringLiteral("Alert"), QStringLiteral("Disk full"), {}, false);

    QCOMPARE(info.appKey, QStringLiteral("unknown"));
    QCOMPARE(info.groupKey, QStringLiteral("unknown"));
    QVERIFY(!info.isConversation);
}

QTEST_GUILESS_MAIN(TestNotificationClassifier)
#include "tst_notification_classifier.moc"
