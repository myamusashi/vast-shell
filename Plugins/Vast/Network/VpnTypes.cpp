#include "VpnTypes.hpp"

#include <qdbusmetatype.h>

#include <mutex>

namespace vast {

    QDBusArgument& operator<<(QDBusArgument& arg, const SSystemdUnitInfo& info) {
        arg.beginStructure();
        arg << info.name << info.description << info.loadState << info.activeState << info.subState << info.following << info.unitPath << info.jobId << info.jobType
            << info.jobPath;
        arg.endStructure();
        return arg;
    }

    const QDBusArgument& operator>>(const QDBusArgument& arg, SSystemdUnitInfo& info) {
        arg.beginStructure();
        arg >> info.name >> info.description >> info.loadState >> info.activeState >> info.subState >> info.following >> info.unitPath >> info.jobId >> info.jobType >>
            info.jobPath;
        arg.endStructure();
        return arg;
    }

    QDBusArgument& operator<<(QDBusArgument& arg, const SSystemdUnitFileInfo& info) {
        arg.beginStructure();
        arg << info.path << info.state;
        arg.endStructure();
        return arg;
    }

    const QDBusArgument& operator>>(const QDBusArgument& arg, SSystemdUnitFileInfo& info) {
        arg.beginStructure();
        arg >> info.path >> info.state;
        arg.endStructure();
        return arg;
    }

    QDBusArgument& operator<<(QDBusArgument& arg, const SSystemdUnitFileChange& change) {
        arg.beginStructure();
        arg << change.type << change.symlinkFile << change.destination;
        arg.endStructure();
        return arg;
    }

    const QDBusArgument& operator>>(const QDBusArgument& arg, SSystemdUnitFileChange& change) {
        arg.beginStructure();
        arg >> change.type >> change.symlinkFile >> change.destination;
        arg.endStructure();
        return arg;
    }

    void registerVpnDBusMetaTypes() {
        static std::once_flag onceFlag;
        std::call_once(onceFlag, []() {
            qDBusRegisterMetaType<NmConnectionSettings>();
            qDBusRegisterMetaType<NmStringMap>();
            qDBusRegisterMetaType<NmVariantMapList>();
            qDBusRegisterMetaType<SSystemdUnitInfo>();
            qDBusRegisterMetaType<SSystemdUnitFileInfo>();
            qDBusRegisterMetaType<SSystemdUnitFileChange>();
            qDBusRegisterMetaType<SystemdUnitInfoList>();
            qDBusRegisterMetaType<SystemdUnitFileInfoList>();
            qDBusRegisterMetaType<SystemdUnitFileChangeList>();
        });
    }

    QString vpnBackendKey(EVpnBackend backend) {
        switch (backend) {
            case EVpnBackend::NetworkManager: return QStringLiteral("networkmanager");
            case EVpnBackend::SystemdUnit: return QStringLiteral("systemd");
            case EVpnBackend::CloudflareWarp: return QStringLiteral("warp");
            case EVpnBackend::Tailscale: return QStringLiteral("tailscale");
        }
        return QStringLiteral("networkmanager");
    }

    QString vpnBackendLabel(EVpnBackend backend) {
        switch (backend) {
            case EVpnBackend::NetworkManager: return QStringLiteral("NetworkManager");
            case EVpnBackend::SystemdUnit: return QStringLiteral("systemd");
            case EVpnBackend::CloudflareWarp: return QStringLiteral("Cloudflare WARP");
            case EVpnBackend::Tailscale: return QStringLiteral("Tailscale");
        }
        return QStringLiteral("NetworkManager");
    }

    QString vpnProtocolKey(EVpnProtocol protocol) {
        switch (protocol) {
            case EVpnProtocol::WireGuard: return QStringLiteral("wireguard");
            case EVpnProtocol::OpenVpn: return QStringLiteral("openvpn");
            case EVpnProtocol::CloudflareWarp: return QStringLiteral("warp");
            case EVpnProtocol::Tailscale: return QStringLiteral("tailscale");
            case EVpnProtocol::OpenConnect: return QStringLiteral("openconnect");
            case EVpnProtocol::StrongSwan: return QStringLiteral("strongswan");
            case EVpnProtocol::L2tp: return QStringLiteral("l2tp");
            case EVpnProtocol::Vpnc: return QStringLiteral("vpnc");
            case EVpnProtocol::Pptp: return QStringLiteral("pptp");
            case EVpnProtocol::Other: return QStringLiteral("other");
        }
        return QStringLiteral("other");
    }

    QString vpnProtocolLabel(EVpnProtocol protocol) {
        switch (protocol) {
            case EVpnProtocol::WireGuard: return QStringLiteral("WireGuard");
            case EVpnProtocol::OpenVpn: return QStringLiteral("OpenVPN");
            case EVpnProtocol::CloudflareWarp: return QStringLiteral("1.1.1.1 WARP");
            case EVpnProtocol::Tailscale: return QStringLiteral("Tailscale");
            case EVpnProtocol::OpenConnect: return QStringLiteral("OpenConnect");
            case EVpnProtocol::StrongSwan: return QStringLiteral("strongSwan");
            case EVpnProtocol::L2tp: return QStringLiteral("L2TP");
            case EVpnProtocol::Vpnc: return QStringLiteral("VPNC");
            case EVpnProtocol::Pptp: return QStringLiteral("PPTP");
            case EVpnProtocol::Other: return QStringLiteral("VPN");
        }
        return QStringLiteral("VPN");
    }

    EVpnProtocol vpnProtocolFromNmServiceType(const QString& serviceType) {
        const QString lower = serviceType.trimmed().toLower();
        if (lower.endsWith(u".openvpn"))
            return EVpnProtocol::OpenVpn;
        if (lower.endsWith(u".openconnect"))
            return EVpnProtocol::OpenConnect;
        if (lower.endsWith(u".strongswan"))
            return EVpnProtocol::StrongSwan;
        if (lower.endsWith(u".l2tp"))
            return EVpnProtocol::L2tp;
        if (lower.endsWith(u".vpnc"))
            return EVpnProtocol::Vpnc;
        if (lower.endsWith(u".pptp"))
            return EVpnProtocol::Pptp;
        if (lower.endsWith(u".wireguard"))
            return EVpnProtocol::WireGuard;
        return EVpnProtocol::Other;
    }

    QString nmServiceTypeFromProtocolKey(const QString& protocolKey) {
        const QString lower = protocolKey.trimmed().toLower();
        if (lower == u"openvpn")
            return QStringLiteral("org.freedesktop.NetworkManager.openvpn");
        if (lower == u"openconnect")
            return QStringLiteral("org.freedesktop.NetworkManager.openconnect");
        if (lower == u"strongswan")
            return QStringLiteral("org.freedesktop.NetworkManager.strongswan");
        if (lower == u"l2tp")
            return QStringLiteral("org.freedesktop.NetworkManager.l2tp");
        if (lower == u"vpnc")
            return QStringLiteral("org.freedesktop.NetworkManager.vpnc");
        if (lower == u"pptp")
            return QStringLiteral("org.freedesktop.NetworkManager.pptp");
        return {};
    }

    QString vpnStateKey(EVpnState state) {
        switch (state) {
            case EVpnState::Disconnected: return QStringLiteral("disconnected");
            case EVpnState::Connecting: return QStringLiteral("connecting");
            case EVpnState::NeedAuth: return QStringLiteral("needAuth");
            case EVpnState::Connected: return QStringLiteral("connected");
            case EVpnState::Disconnecting: return QStringLiteral("disconnecting");
            case EVpnState::Failed: return QStringLiteral("failed");
        }
        return QStringLiteral("disconnected");
    }

    QString vpnAutostartModeKey(EVpnAutostartMode mode) {
        switch (mode) {
            case EVpnAutostartMode::Unsupported: return QStringLiteral("unsupported");
            case EVpnAutostartMode::ManagedByNixOs: return QStringLiteral("managedByNixOs");
            case EVpnAutostartMode::Disabled: return QStringLiteral("disabled");
            case EVpnAutostartMode::Enabled: return QStringLiteral("enabled");
            case EVpnAutostartMode::MaskedRuntime: return QStringLiteral("maskedRuntime");
        }
        return QStringLiteral("unsupported");
    }

} // namespace vast
