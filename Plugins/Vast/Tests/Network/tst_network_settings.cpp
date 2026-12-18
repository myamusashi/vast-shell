#include "../../Network/NetworkSettingsCodec.hpp"

#include <qbytearray.h>
#include <qjsengine.h>
#include <qjsvalue.h>
#include <qmetatype.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtest.h>
#include <qvariant.h>

#include <bit>

using namespace vast;

class tst_NetworkSettings final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void testIpv4ValidationAndCodec();
    void testIpv6ValidationAndCodec();
    void testParseCsvList();
    void testReadFormStateAndRoundTrip();
    void testBuildWritePatchAndNullSemantics();
    void testValidateFormState();
};

void tst_NetworkSettings::testIpv4ValidationAndCodec() {
    CNetworkSettingsCodec codec;

    QVERIFY(codec.isValidIpv4(QStringLiteral("192.168.1.1")));
    QVERIFY(codec.isValidIpv4(QStringLiteral("0.0.0.0")));
    QVERIFY(codec.isValidIpv4(QStringLiteral("255.255.255.255")));
    QVERIFY(!codec.isValidIpv4(QStringLiteral("192.168.01.1")));
    QVERIFY(!codec.isValidIpv4(QStringLiteral("256.0.0.1")));
    QVERIFY(!codec.isValidIpv4(QStringLiteral("1.2.3")));
    QVERIFY(!codec.isValidIpv4(QStringLiteral("")));

    const quint32 encoded = codec.encodeIpv4Uint32(QStringLiteral("192.168.1.10"));
    if constexpr (std::endian::native == std::endian::little)
        QCOMPARE(encoded, static_cast<quint32>(192U | (168U << 8U) | (1U << 16U) | (10U << 24U)));
    else
        QCOMPARE(encoded, static_cast<quint32>((192U << 24U) | (168U << 16U) | (1U << 8U) | 10U));

    QCOMPARE(codec.decodeIpv4Uint32(QVariant::fromValue(encoded)), QStringLiteral("192.168.1.10"));
    QCOMPARE(codec.decodeIpv4Uint32(QStringLiteral(" 8.8.8.8 ")), QStringLiteral("8.8.8.8"));
    QCOMPARE(codec.decodeIpv4Uint32(QVariant(QStringLiteral("not-an-ip"))), QStringLiteral("not-an-ip"));
    QCOMPARE(codec.encodeIpv4Uint32(QStringLiteral("bad")), static_cast<quint32>(0));
}

void tst_NetworkSettings::testIpv6ValidationAndCodec() {
    CNetworkSettingsCodec codec;

    QVERIFY(codec.isValidIpv6(QStringLiteral("::1")));
    QVERIFY(codec.isValidIpv6(QStringLiteral("2001:db8::1")));
    QVERIFY(codec.isValidIpv6(QStringLiteral("fe80::1ff:fe23:4567:890a")));
    QVERIFY(codec.isValidIpv6(QStringLiteral("::ffff:192.168.1.1")));
    QVERIFY(!codec.isValidIpv6(QStringLiteral("2001::db8::1")));
    QVERIFY(!codec.isValidIpv6(QStringLiteral("2001:db8:1:2:3:4:5:6:7")));
    QVERIFY(!codec.isValidIpv6(QStringLiteral("gggg::1")));

    const QByteArray bytes = codec.encodeIpv6Bytes(QStringLiteral("2001:db8::1"));
    QCOMPARE(bytes.size(), 16);
    QCOMPARE(static_cast<uint8_t>(bytes[0]), static_cast<uint8_t>(0x20));
    QCOMPARE(static_cast<uint8_t>(bytes[1]), static_cast<uint8_t>(0x01));
    QCOMPARE(static_cast<uint8_t>(bytes[2]), static_cast<uint8_t>(0x0d));
    QCOMPARE(static_cast<uint8_t>(bytes[3]), static_cast<uint8_t>(0xb8));
    QCOMPARE(static_cast<uint8_t>(bytes[15]), static_cast<uint8_t>(0x01));
    QCOMPARE(codec.decodeIpv6Bytes(bytes), QStringLiteral("2001:db8::1"));

    // Verify QVariantList input (16 byte ints)
    QVariantList byteList;
    for (qsizetype i = 0; i < 16; ++i)
        byteList.append(static_cast<int>(static_cast<uint8_t>(bytes[i])));
    QCOMPARE(codec.decodeIpv6Bytes(byteList), QStringLiteral("2001:db8::1"));

    QCOMPARE(codec.decodeIpv6Bytes(codec.encodeIpv6Bytes(QStringLiteral("::1"))), QStringLiteral("::1"));
    QCOMPARE(codec.decodeIpv6Bytes(codec.encodeIpv6Bytes(QStringLiteral("2001:0db8:0000:0001:0000:0000:0000:0001"))), QStringLiteral("2001:db8:0:1::1"));
}

void tst_NetworkSettings::testParseCsvList() {
    CNetworkSettingsCodec codec;
    QCOMPARE(codec.parseCsvList(QStringLiteral("1.1.1.1, 8.8.8.8; 9.9.9.9   4.2.2.1")),
             (QStringList{QStringLiteral("1.1.1.1"), QStringLiteral("8.8.8.8"), QStringLiteral("9.9.9.9"), QStringLiteral("4.2.2.1")}));
    QVERIFY(codec.parseCsvList(QStringLiteral(" , ; ")).isEmpty());
}

void tst_NetworkSettings::testReadFormStateAndRoundTrip() {
    CNetworkSettingsCodec codec;
    const quint32         dnsV4 = codec.encodeIpv4Uint32(QStringLiteral("1.1.1.1"));
    const QByteArray      dnsV6 = codec.encodeIpv6Bytes(QStringLiteral("2606:4700:4700::1111"));

    const QVariantMap     raw{
            {QStringLiteral("connection"),
             QVariantMap{
                 {QStringLiteral("id"), QStringLiteral("HomeWiFi")},
                 {QStringLiteral("autoconnect"), true},
                 {QStringLiteral("autoconnect-priority"), 5},
                 {QStringLiteral("metered"), 2},
         }},
            {QStringLiteral("802-11-wireless"), QVariantMap{{QStringLiteral("band"), QStringLiteral("a")}}},
            {QStringLiteral("802-11-wireless-security"), QVariantMap{{QStringLiteral("key-mgmt"), QStringLiteral("wpa-psk")}}},
            {QStringLiteral("ipv4"),
             QVariantMap{
                 {QStringLiteral("method"), QStringLiteral("manual")},
                 {QStringLiteral("address-data"), QVariantList{QVariantMap{{QStringLiteral("address"), QStringLiteral("192.168.1.50")}, {QStringLiteral("prefix"), 24}}}},
                 {QStringLiteral("gateway"), QStringLiteral("192.168.1.1")},
                 {QStringLiteral("dns"), QVariantList{dnsV4}},
         }},
            {QStringLiteral("ipv6"),
             QVariantMap{
                 {QStringLiteral("method"), QStringLiteral("auto")},
                 {QStringLiteral("dns"), QVariantList{dnsV6}},
                 {QStringLiteral("ip6-privacy"), 2},
         }},
    };

    const QVariantMap state = codec.readFormState(raw, QStringLiteral("fallback"), QStringLiteral("uuid-1"), true);
    QCOMPARE(state.value(QStringLiteral("connection")).toMap().value(QStringLiteral("id")).toString(), QStringLiteral("HomeWiFi"));
    QCOMPARE(state.value(QStringLiteral("connection")).toMap().value(QStringLiteral("uuid")).toString(), QStringLiteral("uuid-1"));
    QVERIFY(state.value(QStringLiteral("wifi")).toMap().value(QStringLiteral("supportsPsk")).toBool());
    QCOMPARE(state.value(QStringLiteral("ipv4")).toMap().value(QStringLiteral("dnsText")).toString(), QStringLiteral("1.1.1.1"));
    QCOMPARE(state.value(QStringLiteral("ipv6")).toMap().value(QStringLiteral("dnsText")).toString(), QStringLiteral("2606:4700:4700::1111"));
    QVERIFY(codec.statesEqual(state, state, true));
}

void tst_NetworkSettings::testBuildWritePatchAndNullSemantics() {
    CNetworkSettingsCodec codec;
    const QVariantMap     original = codec.readFormState(
        QVariantMap{
                {QStringLiteral("connection"), QVariantMap{{QStringLiteral("id"), QStringLiteral("Wired")}}},
                {QStringLiteral("802-3-ethernet"), QVariantMap{{QStringLiteral("mtu"), 1500}}},
                {QStringLiteral("ipv4"),
                 QVariantMap{
                     {QStringLiteral("method"), QStringLiteral("manual")},
                     {QStringLiteral("address-data"), QVariantList{QVariantMap{{QStringLiteral("address"), QStringLiteral("10.0.0.2")}, {QStringLiteral("prefix"), 24}}}},
                     {QStringLiteral("gateway"), QStringLiteral("10.0.0.1")},
                     {QStringLiteral("dns-data"), QVariantList{QStringLiteral("8.8.8.8")}},
             }},
        },
        {}, {}, false);

    QVariantMap edited    = original;
    QVariantMap editedEth = edited.value(QStringLiteral("ethernet")).toMap();
    editedEth.insert(QStringLiteral("mtu"), QString{});
    edited.insert(QStringLiteral("ethernet"), editedEth);

    QVariantMap editedIpv4 = edited.value(QStringLiteral("ipv4")).toMap();
    editedIpv4.insert(QStringLiteral("method"), QStringLiteral("auto"));
    editedIpv4.insert(QStringLiteral("dnsText"), QString{});
    edited.insert(QStringLiteral("ipv4"), editedIpv4);

    QVERIFY(!codec.statesEqual(original, edited, false));
    const QVariantMap patch = codec.buildWritePatch(original, edited, false);

    // Cleared fields must carry QMetaType::Nullptr so QML receives JS `null` (not `undefined`)
    const QVariantMap ethPatch = patch.value(QStringLiteral("802-3-ethernet")).toMap();
    QVERIFY(ethPatch.contains(QStringLiteral("mtu")));
    QCOMPARE(ethPatch.value(QStringLiteral("mtu")).typeId(), QMetaType::Nullptr);

    const QVariantMap ipv4Patch = patch.value(QStringLiteral("ipv4")).toMap();
    QCOMPARE(ipv4Patch.value(QStringLiteral("method")).toString(), QStringLiteral("auto"));
    QCOMPARE(ipv4Patch.value(QStringLiteral("gateway")).typeId(), QMetaType::Nullptr);
    QCOMPARE(ipv4Patch.value(QStringLiteral("dns")).typeId(), QMetaType::Nullptr);

    // Verify QJSEngine marshals QMetaType::Nullptr as strict JS null
    QJSEngine      engine;
    const QJSValue jsPatch = engine.toScriptValue(ipv4Patch);
    QVERIFY(jsPatch.property(QStringLiteral("gateway")).isNull());
    QVERIFY(!jsPatch.property(QStringLiteral("gateway")).isUndefined());
}

void tst_NetworkSettings::testValidateFormState() {
    CNetworkSettingsCodec codec;
    const QVariantMap     base = codec.readFormState(QVariantMap{{QStringLiteral("connection"), QVariantMap{{QStringLiteral("id"), QStringLiteral("Corp")}}}}, {}, {}, true);

    QVERIFY(codec.validateFormState(base, true).value(QStringLiteral("valid")).toBool());

    QVariantMap emptyName = base;
    QVariantMap conn      = emptyName.value(QStringLiteral("connection")).toMap();
    conn.insert(QStringLiteral("id"), QStringLiteral("   "));
    emptyName.insert(QStringLiteral("connection"), conn);
    QCOMPARE(codec.validateFormState(emptyName, true).value(QStringLiteral("code")).toString(), QStringLiteral("emptyName"));

    QVariantMap badIpv4 = base;
    QVariantMap ipv4    = badIpv4.value(QStringLiteral("ipv4")).toMap();
    ipv4.insert(QStringLiteral("method"), QStringLiteral("manual"));
    ipv4.insert(QStringLiteral("addresses"), QVariantList{QVariantMap{{QStringLiteral("address"), QStringLiteral("10.0.0.1")}, {QStringLiteral("prefix"), QStringLiteral("33")}}});
    badIpv4.insert(QStringLiteral("ipv4"), ipv4);
    const QVariantMap prefixErr = codec.validateFormState(badIpv4, true);
    QVERIFY(!prefixErr.value(QStringLiteral("valid")).toBool());
    QCOMPARE(prefixErr.value(QStringLiteral("code")).toString(), QStringLiteral("prefixOutOfRange"));
    QCOMPARE(prefixErr.value(QStringLiteral("maxPrefix")).toInt(), 32);

    QVariantMap badMtu = base;
    QVariantMap eth    = badMtu.value(QStringLiteral("ethernet")).toMap();
    eth.insert(QStringLiteral("mtu"), QStringLiteral("50"));
    badMtu.insert(QStringLiteral("ethernet"), eth);
    QCOMPARE(codec.validateFormState(badMtu, false).value(QStringLiteral("code")).toString(), QStringLiteral("mtuOutOfRange"));
}

QTEST_MAIN(tst_NetworkSettings)
#include "tst_network_settings.moc"
