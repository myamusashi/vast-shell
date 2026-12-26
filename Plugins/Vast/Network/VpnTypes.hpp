#pragma once

#include <qdbusargument.h>
#include <qdbusextratypes.h>
#include <qlist.h>
#include <qmap.h>
#include <qmetatype.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtypes.h>
#include <qvariant.h>

#include <cstdint>

namespace vast {

    using NmConnectionSettings = QMap<QString, QVariantMap>;
    using NmStringMap          = QMap<QString, QString>;
    using NmVariantMapList     = QList<QVariantMap>;

    // Wire structure for org.freedesktop.systemd1.Manager.ListUnitsByPatterns -> a(ssssssouso).
    struct SSystemdUnitInfo {
        QString         name;
        QString         description;
        QString         loadState;
        QString         activeState;
        QString         subState;
        QString         following;
        QDBusObjectPath unitPath;
        quint32         jobId{0};
        QString         jobType;
        QDBusObjectPath jobPath;
    };

    // Wire structure for org.freedesktop.systemd1.Manager.ListUnitFilesByPatterns -> a(ss).
    struct SSystemdUnitFileInfo {
        QString path;
        QString state;
    };

    // Wire structure for EnableUnitFiles / DisableUnitFiles / MaskUnitFiles changes -> a(sss).
    struct SSystemdUnitFileChange {
        QString type;
        QString symlinkFile;
        QString destination;
    };

    using SystemdUnitInfoList       = QList<SSystemdUnitInfo>;
    using SystemdUnitFileInfoList   = QList<SSystemdUnitFileInfo>;
    using SystemdUnitFileChangeList = QList<SSystemdUnitFileChange>;

    QDBusArgument&       operator<<(QDBusArgument& arg, const SSystemdUnitInfo& info);
    const QDBusArgument& operator>>(const QDBusArgument& arg, SSystemdUnitInfo& info);
    QDBusArgument&       operator<<(QDBusArgument& arg, const SSystemdUnitFileInfo& info);
    const QDBusArgument& operator>>(const QDBusArgument& arg, SSystemdUnitFileInfo& info);
    QDBusArgument&       operator<<(QDBusArgument& arg, const SSystemdUnitFileChange& change);
    const QDBusArgument& operator>>(const QDBusArgument& arg, SSystemdUnitFileChange& change);

    enum class EVpnBackend : std::uint8_t {
        NetworkManager = 0,
        SystemdUnit    = 1,
        CloudflareWarp = 2,
        Tailscale      = 3,
    };

    enum class EVpnProtocol : std::uint8_t {
        WireGuard      = 0,
        OpenVpn        = 1,
        CloudflareWarp = 2,
        Tailscale      = 3,
        OpenConnect    = 4,
        StrongSwan     = 5,
        L2tp           = 6,
        Vpnc           = 7,
        Pptp           = 8,
        Other          = 9,
    };

    enum class EVpnState : std::uint8_t {
        Disconnected  = 0,
        Connecting    = 1,
        NeedAuth      = 2,
        Connected     = 3,
        Disconnecting = 4,
        Failed        = 5,
    };

    enum class EVpnAutostartMode : std::uint8_t {
        Unsupported    = 0,
        ManagedByNixOs = 1,
        Disabled       = 2,
        Enabled        = 3,
        MaskedRuntime  = 4,
    };

    struct SVpnPeer {
        QString     publicKey;
        QString     presharedKey;
        QString     endpoint;
        QStringList allowedIps;
        quint32     persistentKeepalive{0};

        bool        operator==(const SVpnPeer& other) const = default;
    };

    struct SVpnProfile {
        QString           id;
        QString           name;
        EVpnBackend       backend{EVpnBackend::NetworkManager};
        EVpnProtocol      protocol{EVpnProtocol::Other};
        QString           protocolLabel;
        EVpnState         state{EVpnState::Disconnected};
        QString           interfaceName;
        QString           activePath;
        QString           settingsPath;
        QString           uuid;
        QString           unitName;
        QString           serviceType;
        QString           endpoint;
        QString           ipv4Address;
        QString           ipv6Address;
        QStringList       dnsServers;
        bool              autostart{false};
        EVpnAutostartMode autostartMode{EVpnAutostartMode::Unsupported};
        bool              canToggleAutostart{false};
        bool              canMaskRuntime{false};
        bool              canEdit{false};
        bool              canDelete{false};
        bool              busy{false};
        QString           readOnlyReason;
        QString           lastError;
        QString           warpMode;

        bool              operator==(const SVpnProfile& other) const = default;
    };

    struct SNmVpnPluginInfo {
        QString serviceType;
        QString displayName;
        QString protocolKey;

        bool    operator==(const SNmVpnPluginInfo& other) const = default;
    };

    void                       registerVpnDBusMetaTypes();
    [[nodiscard]] QString      vpnBackendKey(EVpnBackend backend);
    [[nodiscard]] QString      vpnBackendLabel(EVpnBackend backend);
    [[nodiscard]] QString      vpnProtocolKey(EVpnProtocol protocol);
    [[nodiscard]] QString      vpnProtocolLabel(EVpnProtocol protocol);
    [[nodiscard]] EVpnProtocol vpnProtocolFromNmServiceType(const QString& serviceType);
    [[nodiscard]] QString      nmServiceTypeFromProtocolKey(const QString& protocolKey);
    [[nodiscard]] QString      vpnStateKey(EVpnState state);
    [[nodiscard]] QString      vpnAutostartModeKey(EVpnAutostartMode mode);

} // namespace vast

Q_DECLARE_METATYPE(vast::NmConnectionSettings)
Q_DECLARE_METATYPE(vast::NmStringMap)
Q_DECLARE_METATYPE(vast::NmVariantMapList)
Q_DECLARE_METATYPE(vast::SSystemdUnitInfo)
Q_DECLARE_METATYPE(vast::SSystemdUnitFileInfo)
Q_DECLARE_METATYPE(vast::SSystemdUnitFileChange)
Q_DECLARE_METATYPE(vast::SystemdUnitInfoList)
Q_DECLARE_METATYPE(vast::SystemdUnitFileInfoList)
Q_DECLARE_METATYPE(vast::SystemdUnitFileChangeList)
