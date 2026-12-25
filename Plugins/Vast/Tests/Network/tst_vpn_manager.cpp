#include "../../Network/ExternalVpnBackend.hpp"
#include "../../Network/NmVpnBackend.hpp"
#include "../../Network/SystemdVpnBackend.hpp"
#include "../../Network/TailscaleVpnClient.hpp"
#include "../../Network/VpnManager.hpp"
#include "../../Network/VpnProfileModel.hpp"

#include <qdir.h>
#include <qfile.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qtemporarydir.h>
#include <qtest.h>

using namespace vast;

class tst_VpnManager final : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void testSystemdUnitFilteringAndMetadata();
    void testSystemdPersistentNixOsToggleMarker();
    void testNmPluginScanning();
    void testExternalParsers();
    void testProfileModelSortingAndUpdates();
    void testVpnManagerOfflineSafety();
};

void tst_VpnManager::testSystemdUnitFilteringAndMetadata() {
    QVERIFY(CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("wg-quick-wg0.service")));
    QVERIFY(CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("wg-quick@wg0.service")));
    QVERIFY(CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("wireguard-wg0.service")));
    QVERIFY(CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("openvpn-corp.service")));
    QVERIFY(CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("openvpn-client@home.service")));

    // Helper & template units must be ignored
    QVERIFY(!CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("wg-quick@.service")));
    QVERIFY(!CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("wireguard-wg0-peer-abc123.service")));
    QVERIFY(!CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("wireguard-wg0-key.service")));
    QVERIFY(!CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("openvpn-client@.service")));
    QVERIFY(!CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("openvpn-server@corp.service")));
    QVERIFY(!CSystemdVpnBackend::isManagedVpnUnitName(QStringLiteral("warp-svc.service")));

    EVpnProtocol proto = EVpnProtocol::Other;
    QString      iface;
    QString      display;
    QVERIFY(CSystemdVpnBackend::parseVpnUnitMeta(QStringLiteral("wg-quick-wg0.service"), proto, iface, display));
    QCOMPARE(proto, EVpnProtocol::WireGuard);
    QCOMPARE(iface, QStringLiteral("wg0"));
    QCOMPARE(display, QStringLiteral("wg0"));

    QVERIFY(CSystemdVpnBackend::parseVpnUnitMeta(QStringLiteral("wireguard-office.service"), proto, iface, display));
    QCOMPARE(proto, EVpnProtocol::WireGuard);
    QCOMPARE(iface, QStringLiteral("office"));

    QVERIFY(CSystemdVpnBackend::parseVpnUnitMeta(QStringLiteral("openvpn-client@work.service"), proto, iface, display));
    QCOMPARE(proto, EVpnProtocol::OpenVpn);
    QCOMPARE(display, QStringLiteral("work"));

    QVERIFY(CSystemdVpnBackend::isUnitPathImmutableNix(QStringLiteral("/nix/store/abc-unit/wg-quick-wg0.service"), false));
    QVERIFY(CSystemdVpnBackend::isUnitPathImmutableNix(QStringLiteral("/etc/systemd/system/wg-quick-wg0.service"), true));
    QVERIFY(!CSystemdVpnBackend::isUnitPathImmutableNix(QStringLiteral("/etc/systemd/system/wg-quick-wg0.service"), false));
}

void tst_VpnManager::testSystemdPersistentNixOsToggleMarker() {
    QTemporaryDir tempRoot;
    QVERIFY(tempRoot.isValid());
    QVERIFY(QDir(tempRoot.path()).mkpath(QStringLiteral("disabled")));

    QFile manifest(tempRoot.filePath(QStringLiteral("managed-units")));
    QVERIFY(manifest.open(QIODevice::WriteOnly | QIODevice::Text));
    manifest.write("wg-quick-wg0.service\n");
    manifest.close();

    CSystemdVpnBackend backend(nullptr, QDBusConnection(QStringLiteral("invalid-test-bus")), QStringLiteral("org.freedesktop.systemd1"), tempRoot.path());
    backend.setIsNixOsOverride(true);

    QSignalSpy    okSpy(&backend, &CSystemdVpnBackend::operationSucceeded);
    const QString marker = tempRoot.filePath(QStringLiteral("disabled/wg-quick-wg0.service"));

    backend.setAutostart(QStringLiteral("systemd:wg-quick-wg0.service"), QStringLiteral("wg-quick-wg0.service"), false);
    QCOMPARE(okSpy.count(), 1);
    QVERIFY(QFile::exists(marker));

    backend.setAutostart(QStringLiteral("systemd:wg-quick-wg0.service"), QStringLiteral("wg-quick-wg0.service"), true);
    QCOMPARE(okSpy.count(), 2);
    QVERIFY(!QFile::exists(marker));
}

void tst_VpnManager::testNmPluginScanning() {
    QTemporaryDir tempDir;
    QVERIFY(tempDir.isValid());

    QFile ovpn(tempDir.filePath(QStringLiteral("nm-openvpn-service.name")));
    QVERIFY(ovpn.open(QIODevice::WriteOnly | QIODevice::Text));
    ovpn.write("[VPN Connection]\nname=openvpn\nservice=org.freedesktop.NetworkManager.openvpn\n");
    ovpn.close();

    QFile oc(tempDir.filePath(QStringLiteral("nm-openconnect-service.name")));
    QVERIFY(oc.open(QIODevice::WriteOnly | QIODevice::Text));
    oc.write("[VPN Connection]\nname=openconnect\nservice=org.freedesktop.NetworkManager.openconnect\n");
    oc.close();

    const QList<SNmVpnPluginInfo> plugins = CNmVpnBackend::scanInstalledPlugins({tempDir.path()});
    QCOMPARE(plugins.size(), 2);
    QCOMPARE(plugins[0].protocolKey, QStringLiteral("openconnect"));
    QCOMPARE(plugins[1].protocolKey, QStringLiteral("openvpn"));

    QVERIFY(!CNmVpnBackend::isEphemeralConnectionFlags(0x0U));
    QVERIFY(!CNmVpnBackend::isEphemeralConnectionFlags(0x1U));
    QVERIFY(!CNmVpnBackend::isEphemeralConnectionFlags(0x2U));
    QVERIFY(CNmVpnBackend::isEphemeralConnectionFlags(0x4U));
    QVERIFY(CNmVpnBackend::isEphemeralConnectionFlags(0x8U));
    QVERIFY(CNmVpnBackend::isEphemeralConnectionFlags(0xDU));
}

void tst_VpnManager::testExternalParsers() {
    EVpnState state = EVpnState::Disconnected;
    QString   detail;

    QVERIFY(CExternalVpnBackend::parseWarpStatusOutput(QByteArrayLiteral(R"({"status":"Connected"})"), state, detail));
    QCOMPARE(state, EVpnState::Connected);

    QVERIFY(CExternalVpnBackend::parseWarpStatusOutput(QByteArrayLiteral("Status update: Disconnected\nReason: Manual"), state, detail));
    QCOMPARE(state, EVpnState::Disconnected);

    QVERIFY(CExternalVpnBackend::parseWarpStatusOutput(QByteArrayLiteral("Status update: Registration Missing"), state, detail));
    QCOMPARE(state, EVpnState::Failed);
    QVERIFY(!detail.isEmpty());

    QCOMPARE(CExternalVpnBackend::parseWarpModeOutput(QByteArrayLiteral(R"({"mode":"warp+doh"})")), QStringLiteral("warp+doh"));
    QCOMPARE(CExternalVpnBackend::parseWarpModeOutput(QByteArrayLiteral("Mode: doh\nProtocol: WireGuard\n")), QStringLiteral("doh"));

    QString          ipv4;
    QString          ipv6;
    QString          selfName;
    QString          err;
    const QByteArray tsJson = QByteArrayLiteral(R"({
        "BackendState": "Running",
        "Self": {
            "HostName": "nixos-laptop",
            "TailscaleIPs": ["100.64.0.10", "fd7a:115c:a1e0::10"]
        }
    })");
    QVERIFY(CExternalVpnBackend::parseTailscaleStatusJson(tsJson, state, ipv4, ipv6, selfName, err));
    QCOMPARE(state, EVpnState::Connected);
    QCOMPARE(ipv4, QStringLiteral("100.64.0.10"));
    QCOMPARE(ipv6, QStringLiteral("fd7a:115c:a1e0::10"));
    QCOMPARE(selfName, QStringLiteral("nixos-laptop"));

    QVERIFY(CTailscaleVpnClient::isPermissionDeniedError(QStringLiteral("Access denied: down access denied")));
    QVERIFY(CTailscaleVpnClient::isPermissionDeniedError(QStringLiteral("permission denied connecting to tailscaled.sock")));
    QVERIFY(CTailscaleVpnClient::isPermissionDeniedError(QStringLiteral("must be run as root or with --operator")));
    QVERIFY(!CTailscaleVpnClient::isPermissionDeniedError(QStringLiteral("network unreachable")));
}

void tst_VpnManager::testProfileModelSortingAndUpdates() {
    CVpnProfileModel model;
    QSignalSpy       dataChangedSpy(&model, &QAbstractItemModel::dataChanged);
    QSignalSpy       resetSpy(&model, &QAbstractItemModel::modelReset);

    SVpnProfile      p1;
    p1.id      = QStringLiteral("nm:1");
    p1.name    = QStringLiteral("Zeta");
    p1.backend = EVpnBackend::NetworkManager;
    p1.state   = EVpnState::Disconnected;

    SVpnProfile p2;
    p2.id      = QStringLiteral("systemd:wg-quick-wg0.service");
    p2.name    = QStringLiteral("wg0");
    p2.backend = EVpnBackend::SystemdUnit;
    p2.state   = EVpnState::Connected;

    model.setProfiles({p1, p2});
    QCOMPARE(model.rowCount(), 2);
    // Connected profile sorts first regardless of backend
    QCOMPARE(model.data(model.index(0), CVpnProfileModel::IdRole).toString(), p2.id);
    QCOMPARE(model.data(model.index(1), CVpnProfileModel::IdRole).toString(), p1.id);
    QCOMPARE(resetSpy.count(), 1);

    // Same ordering with modified property emits targeted dataChanged without reset
    p2.ipv4Address = QStringLiteral("10.0.0.2/32");
    model.setProfiles({p1, p2});
    QCOMPARE(resetSpy.count(), 1);
    QCOMPARE(dataChangedSpy.count(), 1);
    QCOMPARE(model.data(model.index(0), CVpnProfileModel::Ipv4AddressRole).toString(), QStringLiteral("10.0.0.2/32"));
    QVERIFY(model.findById(p1.id) != nullptr);
    QVERIFY(model.findById(QStringLiteral("missing")) == nullptr);
}

void tst_VpnManager::testVpnManagerOfflineSafety() {
    QTemporaryDir tempDir;
    QVERIFY(tempDir.isValid());

    CVpnManager mgr(nullptr, QDBusConnection(QStringLiteral("invalid-nm-bus")), QStringLiteral("org.freedesktop.NetworkManager"), QDBusConnection(QStringLiteral("invalid-sd-bus")),
                    QStringLiteral("org.freedesktop.systemd1"), QStringLiteral("nonexistent-warp-cli-binary"), QStringLiteral("nonexistent-tailscale-binary"),
                    tempDir.filePath(QStringLiteral("certs")), tempDir.filePath(QStringLiteral("toggle")));

    QVERIFY(!mgr.nmAvailable());
    QVERIFY(!mgr.systemdAvailable());
    QVERIFY(!mgr.warpAvailable());
    QVERIFY(!mgr.tailscaleAvailable());
    QVERIFY(mgr.hasNmPlugin(QStringLiteral("wireguard")));
    QCOMPARE(mgr.profileCount(), 0);
    QCOMPARE(mgr.activeCount(), 0);
    QVERIFY(!mgr.anyConnected());

    QSignalSpy failSpy(&mgr, &CVpnManager::operationFailed);
    mgr.connectProfile(QStringLiteral("does-not-exist"));
    QCOMPARE(failSpy.count(), 1);
    QVERIFY(!mgr.lastError().isEmpty());
    mgr.clearError();
    QVERIFY(mgr.lastError().isEmpty());
}

QTEST_MAIN(tst_VpnManager)
#include "tst_vpn_manager.moc"
