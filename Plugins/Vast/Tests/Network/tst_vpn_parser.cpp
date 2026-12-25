#include "../../Network/VpnConfigParser.hpp"

#include <qbytearray.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qmetatype.h>
#include <qstring.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qvariant.h>

using namespace vast;

namespace {

    // Valid 32-byte Base64 test keys (synthetic test fixtures only, never real secrets).
    QString makeSyntheticWgKey(char fillByte) {
        return QString::fromLatin1(QByteArray(32, fillByte).toBase64());
    }

} // namespace

class tst_VpnParser final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void testKeyAndEndpointValidation();
    void testParseWireGuardConfAndRoundTrip();
    void testParseWireGuardErrors();
    void testParseOpenVpnWithInlineCertsAndRoundTrip();
    void testBuildGenericNmVpn();
    void testParseConfigFileAutoDetection();
};

void tst_VpnParser::testKeyAndEndpointValidation() {
    const QString validKey = makeSyntheticWgKey('A');
    QVERIFY(CVpnConfigParser::isValidWireGuardKey(validKey));
    QVERIFY(!CVpnConfigParser::isValidWireGuardKey(QStringLiteral("short")));
    QVERIFY(!CVpnConfigParser::isValidWireGuardKey(QString(44, u'A')));
    QVERIFY(!CVpnConfigParser::isValidWireGuardKey(QStringLiteral("not-valid-base64!!!!!!!!!!!!!!!!!!!!!!!!!!!=")));

    bool isV6 = false;
    QVERIFY(CVpnConfigParser::isValidCidr(QStringLiteral("10.0.0.2/32"), &isV6));
    QVERIFY(!isV6);
    QVERIFY(CVpnConfigParser::isValidCidr(QStringLiteral("fd00::2/128"), &isV6));
    QVERIFY(isV6);
    QVERIFY(!CVpnConfigParser::isValidCidr(QStringLiteral("10.0.0.2/33")));
    QVERIFY(!CVpnConfigParser::isValidCidr(QStringLiteral("not-an-ip/24")));

    QVERIFY(CVpnConfigParser::isValidEndpoint(QStringLiteral("vpn.example.com:51820")));
    QVERIFY(CVpnConfigParser::isValidEndpoint(QStringLiteral("198.51.100.10:51820")));
    QVERIFY(CVpnConfigParser::isValidEndpoint(QStringLiteral("[2001:db8::1]:51820")));
    QVERIFY(!CVpnConfigParser::isValidEndpoint(QStringLiteral("vpn.example.com")));
    QVERIFY(!CVpnConfigParser::isValidEndpoint(QStringLiteral("vpn.example.com:99999")));

    QCOMPARE(CVpnConfigParser::sanitizeInterfaceName(QStringLiteral("My Work VPN #1 (Long Interface)")), QStringLiteral("my-work-vpn-1-l"));
}

void tst_VpnParser::testParseWireGuardConfAndRoundTrip() {
    const QString privKey = makeSyntheticWgKey('1');
    const QString pubKey  = makeSyntheticWgKey('2');
    const QString pskKey  = makeSyntheticWgKey('3');

    const QString conf = QStringLiteral("[Interface]\n"
                                        "PrivateKey = %1\n"
                                        "Address = 172.16.0.2/32, 2606:4700:110::2/128\n"
                                        "DNS = 1.1.1.1, 2606:4700:4700::1111\n"
                                        "MTU = 1280\n"
                                        "ListenPort = 51820\n"
                                        "\n"
                                        "[Peer]\n"
                                        "# Cloudflare WARP wgcf-style peer\n"
                                        "PublicKey = %2\n"
                                        "PresharedKey = %3\n"
                                        "AllowedIPs = 0.0.0.0/0, ::/0\n"
                                        "Endpoint = engage.cloudflareclient.com:2408\n"
                                        "PersistentKeepalive = 25\n")
                             .arg(privKey, pubKey, pskKey);

    const SVpnParseResult parsed = CVpnConfigParser::parseWireGuardConfig(conf, QStringLiteral("wgcf-warp"));
    QVERIFY2(parsed.ok, qPrintable(parsed.errorCode + QStringLiteral(": ") + parsed.errorDetail));
    QCOMPARE(parsed.protocol, EVpnProtocol::WireGuard);
    QCOMPARE(parsed.name, QStringLiteral("wgcf-warp"));

    const QVariantMap conn = parsed.settings.value(QStringLiteral("connection"));
    QCOMPARE(conn.value(QStringLiteral("type")).toString(), QStringLiteral("wireguard"));
    QCOMPARE(conn.value(QStringLiteral("interface-name")).toString(), QStringLiteral("wgcf-warp"));

    const QVariantMap wg = parsed.settings.value(QStringLiteral("wireguard"));
    QCOMPARE(wg.value(QStringLiteral("private-key")).toString(), privKey);
    QCOMPARE(wg.value(QStringLiteral("mtu")).typeId(), QMetaType::UInt);
    QCOMPARE(wg.value(QStringLiteral("mtu")).toUInt(), 1280U);
    QCOMPARE(wg.value(QStringLiteral("listen-port")).typeId(), QMetaType::UInt);
    QCOMPARE(wg.value(QStringLiteral("listen-port")).toUInt(), 51820U);

    const NmVariantMapList peers = wg.value(QStringLiteral("peers")).value<NmVariantMapList>();
    QCOMPARE(peers.size(), 1);
    QCOMPARE(peers.first().value(QStringLiteral("public-key")).toString(), pubKey);
    QCOMPARE(peers.first().value(QStringLiteral("preshared-key")).toString(), pskKey);
    QCOMPARE(peers.first().value(QStringLiteral("endpoint")).toString(), QStringLiteral("engage.cloudflareclient.com:2408"));
    QCOMPARE(peers.first().value(QStringLiteral("persistent-keepalive")).toUInt(), 25U);

    const QVariantMap form = CVpnConfigParser::readWireGuardForm(parsed.settings, {});
    QCOMPARE(form.value(QStringLiteral("name")).toString(), QStringLiteral("wgcf-warp"));
    QCOMPARE(form.value(QStringLiteral("privateKey")).toString(), privKey);
    QCOMPARE(form.value(QStringLiteral("mtu")).toString(), QStringLiteral("1280"));
    QVERIFY(form.value(QStringLiteral("addresses")).toString().contains(QStringLiteral("172.16.0.2/32")));
    QVERIFY(form.value(QStringLiteral("dns")).toString().contains(QStringLiteral("1.1.1.1")));
    QCOMPARE(form.value(QStringLiteral("peers")).toList().size(), 1);
}

void tst_VpnParser::testParseWireGuardErrors() {
    const SVpnParseResult noIface = CVpnConfigParser::parseWireGuardConfig(QStringLiteral("[Peer]\nPublicKey = abc\n"), QStringLiteral("bad"));
    QVERIFY(!noIface.ok);
    QCOMPARE(noIface.errorCode, QStringLiteral("invalidWireGuardConfig"));

    const SVpnParseResult badKey =
        CVpnConfigParser::parseWireGuardConfig(QStringLiteral("[Interface]\nPrivateKey = invalid\n[Peer]\nPublicKey = invalid\n"), QStringLiteral("bad"));
    QVERIFY(!badKey.ok);
    QCOMPARE(badKey.errorCode, QStringLiteral("invalidPrivateKey"));

    const SVpnParseResult noPeers = CVpnConfigParser::parseWireGuardConfig(QStringLiteral("[Interface]\nPrivateKey = %1\n").arg(makeSyntheticWgKey('A')), QStringLiteral("bad"));
    QVERIFY(!noPeers.ok);
    QCOMPARE(noPeers.errorCode, QStringLiteral("noPeers"));
}

void tst_VpnParser::testParseOpenVpnWithInlineCertsAndRoundTrip() {
    QTemporaryDir tempDir;
    QVERIFY(tempDir.isValid());

    const QString         ovpn = QStringLiteral("client\n"
                                                        "dev tun\n"
                                                        "proto tcp\n"
                                                        "remote vpn.corp.example 443\n"
                                                        "cipher AES-256-GCM\n"
                                                        "auth SHA256\n"
                                                        "auth-user-pass\n"
                                                        "key-direction 1\n"
                                                        "<ca>\n"
                                                        "-----BEGIN CERTIFICATE-----\n"
                                                        "MOCKCA\n"
                                                        "-----END CERTIFICATE-----\n"
                                                        "</ca>\n"
                                                        "<cert>\n"
                                                        "-----BEGIN CERTIFICATE-----\n"
                                                        "MOCKCERT\n"
                                                        "-----END CERTIFICATE-----\n"
                                                        "</cert>\n"
                                                        "<key>\n"
                                                        "-----BEGIN PRIVATE KEY-----\n"
                                                        "MOCKKEY\n"
                                                        "-----END PRIVATE KEY-----\n"
                                                        "</key>\n"
                                                        "<tls-crypt>\n"
                                                        "-----BEGIN OpenVPN Static key V1-----\n"
                                                        "MOCKTLSCRYPT\n"
                                                        "-----END OpenVPN Static key V1-----\n"
                                                        "</tls-crypt>\n");

    const SVpnParseResult parsed = CVpnConfigParser::parseOpenVpnConfig(ovpn, QStringLiteral("CorpVPN"), tempDir.path());
    QVERIFY2(parsed.ok, qPrintable(parsed.errorCode + QStringLiteral(": ") + parsed.errorDetail));
    QCOMPARE(parsed.protocol, EVpnProtocol::OpenVpn);
    QCOMPARE(parsed.createdFiles.size(), 4);

    for (const QString& filePath : parsed.createdFiles) {
        QFileInfo info(filePath);
        QVERIFY(info.exists());
        const auto perms = info.permissions();
        QVERIFY(perms.testFlag(QFileDevice::ReadOwner));
        QVERIFY(perms.testFlag(QFileDevice::WriteOwner));
        QVERIFY(!perms.testFlag(QFileDevice::ReadOther));
        QVERIFY(!perms.testFlag(QFileDevice::ReadGroup));
    }

    const QVariantMap vpn  = parsed.settings.value(QStringLiteral("vpn"));
    const NmStringMap data = vpn.value(QStringLiteral("data")).value<NmStringMap>();
    QCOMPARE(vpn.value(QStringLiteral("service-type")).toString(), QStringLiteral("org.freedesktop.NetworkManager.openvpn"));
    QCOMPARE(data.value(QStringLiteral("remote")), QStringLiteral("vpn.corp.example"));
    QCOMPARE(data.value(QStringLiteral("port")), QStringLiteral("443"));
    QCOMPARE(data.value(QStringLiteral("proto-tcp")), QStringLiteral("yes"));
    QCOMPARE(data.value(QStringLiteral("connection-type")), QStringLiteral("password-tls"));
    QVERIFY(!data.value(QStringLiteral("ca")).isEmpty());
    QVERIFY(!data.value(QStringLiteral("tls-crypt")).isEmpty());

    const QVariantMap form = CVpnConfigParser::readOpenVpnForm(parsed.settings, {});
    QCOMPARE(form.value(QStringLiteral("remote")).toString(), QStringLiteral("vpn.corp.example"));
    QCOMPARE(form.value(QStringLiteral("protocolMode")).toString(), QStringLiteral("tcp"));
    QCOMPARE(form.value(QStringLiteral("connectionType")).toString(), QStringLiteral("password-tls"));
}

void tst_VpnParser::testBuildGenericNmVpn() {
    const QVariantMap form{
        {QStringLiteral("name"), QStringLiteral("Office OpenConnect")},   {QStringLiteral("protocolKey"), QStringLiteral("openconnect")},
        {QStringLiteral("gateway"), QStringLiteral("gw.office.example")}, {QStringLiteral("username"), QStringLiteral("alice")},
        {QStringLiteral("password"), QStringLiteral("secret")},           {QStringLiteral("autoconnect"), true},
    };

    const SVpnParseResult built = CVpnConfigParser::buildGenericNmVpnSettings(form);
    QVERIFY(built.ok);
    QCOMPARE(built.protocol, EVpnProtocol::OpenConnect);
    const QVariantMap vpn = built.settings.value(QStringLiteral("vpn"));
    QCOMPARE(vpn.value(QStringLiteral("service-type")).toString(), QStringLiteral("org.freedesktop.NetworkManager.openconnect"));
    const NmStringMap data = vpn.value(QStringLiteral("data")).value<NmStringMap>();
    QCOMPARE(data.value(QStringLiteral("gateway")), QStringLiteral("gw.office.example"));
    QCOMPARE(data.value(QStringLiteral("user")), QStringLiteral("alice"));

    const QVariantMap roundTripped = CVpnConfigParser::readGenericNmVpnForm(built.settings, built.settings);
    QCOMPARE(roundTripped.value(QStringLiteral("gateway")).toString(), QStringLiteral("gw.office.example"));
    QCOMPARE(roundTripped.value(QStringLiteral("username")).toString(), QStringLiteral("alice"));
}

void tst_VpnParser::testParseConfigFileAutoDetection() {
    QTemporaryDir tempDir;
    QVERIFY(tempDir.isValid());

    const QString wgPath = tempDir.filePath(QStringLiteral("my-home.conf"));
    QFile         wgFile(wgPath);
    QVERIFY(wgFile.open(QIODevice::WriteOnly | QIODevice::Text));
    wgFile.write(QStringLiteral("[Interface]\nPrivateKey = %1\nAddress = 10.10.0.2/32\n[Peer]\nPublicKey = %2\nAllowedIPs = 0.0.0.0/0\n")
                     .arg(makeSyntheticWgKey('X'), makeSyntheticWgKey('Y'))
                     .toUtf8());
    wgFile.close();

    const SVpnParseResult parsed = CVpnConfigParser::parseConfigFile(wgPath, {}, tempDir.path());
    QVERIFY(parsed.ok);
    QCOMPARE(parsed.protocol, EVpnProtocol::WireGuard);
    QCOMPARE(parsed.name, QStringLiteral("my-home"));
}

QTEST_MAIN(tst_VpnParser)
#include "tst_vpn_parser.moc"
