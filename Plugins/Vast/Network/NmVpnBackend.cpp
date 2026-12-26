#include "NmVpnBackend.hpp"

#include "NmDBusUtils.hpp"
#include "VpnConfigParser.hpp"

#include <qdbusextratypes.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qdbuspendingreply.h>
#include <qdir.h>
#include <qfile.h>
#include <qtimer.h>

#include <utility>

namespace vast {

    namespace {

        constexpr quint32       K_NM_UPDATE2_FLAG_TO_DISK = 0x1U;
        constexpr quint32       K_NM_CONN_FLAG_VOLATILE   = 0x4U;
        constexpr quint32       K_NM_CONN_FLAG_EXTERNAL   = 0x8U;
        constexpr int           K_REFRESH_DEBOUNCE_MS     = 120;

        [[nodiscard]] EVpnState mapNmActiveState(quint32 nmState) {
            switch (nmState) {
                case 1U: return EVpnState::Connecting;
                case 2U: return EVpnState::Connected;
                case 3U: return EVpnState::Disconnecting;
                default: return EVpnState::Disconnected;
            }
        }

        [[nodiscard]] EVpnState mapNmVpnState(quint32 vpnState) {
            switch (vpnState) {
                case 1U:
                case 3U:
                case 4U: return EVpnState::Connecting;
                case 2U: return EVpnState::NeedAuth;
                case 5U: return EVpnState::Connected;
                case 6U: return EVpnState::Failed;
                default: return EVpnState::Disconnected;
            }
        }

    } // namespace

    CNmVpnBackend::CNmVpnBackend(QObject* parent, QDBusConnection bus, QString serviceName) :
        QObject(parent), mBus(std::move(bus)), mServiceName(std::move(serviceName)), mDebounceTimer(new QTimer(this)) {
        registerVpnDBusMetaTypes();
        mDebounceTimer->setSingleShot(true);
        mDebounceTimer->setInterval(K_REFRESH_DEBOUNCE_MS);
        connect(mDebounceTimer, &QTimer::timeout, this, &CNmVpnBackend::refresh);

        mInstalledPlugins = scanInstalledPlugins();
        connectSignals();
    }

    bool CNmVpnBackend::available() const noexcept {
        return mAvailable;
    }

    bool CNmVpnBackend::refreshing() const noexcept {
        return mRefreshing;
    }

    const QList<SVpnProfile>& CNmVpnBackend::profiles() const noexcept {
        return mProfiles;
    }

    const QList<SNmVpnPluginInfo>& CNmVpnBackend::installedPlugins() const noexcept {
        return mInstalledPlugins;
    }

    bool CNmVpnBackend::isEphemeralConnectionFlags(quint32 flags) noexcept {
        return (flags & (K_NM_CONN_FLAG_VOLATILE | K_NM_CONN_FLAG_EXTERNAL)) != 0U;
    }

    QList<SNmVpnPluginInfo> CNmVpnBackend::scanInstalledPlugins(const QStringList& searchDirs) {
        const QStringList       dirs = searchDirs.isEmpty() ?
                  QStringList{
                QStringLiteral("/run/current-system/sw/lib/NetworkManager/VPN"),
                QStringLiteral("/etc/NetworkManager/VPN"),
                QStringLiteral("/usr/lib/NetworkManager/VPN"),
                QStringLiteral("/usr/lib64/NetworkManager/VPN"),
            } :
                  searchDirs;

        QList<SNmVpnPluginInfo> plugins;
        QStringList             seenServices;

        for (const QString& dirPath : dirs) {
            const QDir dir(dirPath);
            if (!dir.exists())
                continue;
            const QStringList nameFiles = dir.entryList({QStringLiteral("*.name")}, QDir::Files | QDir::Readable, QDir::Name);
            for (const QString& fileName : nameFiles) {
                QFile file(dir.filePath(fileName));
                if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
                    continue;
                QString name;
                QString service;
                bool    inVpnSection = false;
                while (!file.atEnd()) {
                    const QString line = QString::fromUtf8(file.readLine()).trimmed();
                    if (line.isEmpty() || line.startsWith(u'#') || line.startsWith(u';'))
                        continue;
                    if (line.startsWith(u'[') && line.endsWith(u']')) {
                        inVpnSection = (line == u"[VPN Connection]");
                        continue;
                    }
                    if (!inVpnSection)
                        continue;
                    const qsizetype eq = line.indexOf(u'=');
                    if (eq <= 0)
                        continue;
                    const QString k = line.left(eq).trimmed();
                    const QString v = line.mid(eq + 1).trimmed();
                    if (k == u"name")
                        name = v;
                    else if (k == u"service")
                        service = v;
                }
                if (service.isEmpty() || seenServices.contains(service))
                    continue;
                seenServices.append(service);

                const EVpnProtocol proto = vpnProtocolFromNmServiceType(service);
                plugins.append(SNmVpnPluginInfo{
                    .serviceType = service,
                    .displayName = name.isEmpty() ? vpnProtocolLabel(proto) : name,
                    .protocolKey = vpnProtocolKey(proto),
                });
            }
        }
        return plugins;
    }

    void CNmVpnBackend::connectSignals() {
        if (mSignalsConnected || !mBus.isConnected())
            return;
        mSignalsConnected = true;

        mBus.connect(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"), this,
                     SLOT(onNmPropertiesChanged(QString, QVariantMap, QStringList)));
        mBus.connect(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager/Settings"), QStringLiteral("org.freedesktop.NetworkManager.Settings"),
                     QStringLiteral("NewConnection"), this, SLOT(onSettingsTopologyChanged()));
        mBus.connect(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager/Settings"), QStringLiteral("org.freedesktop.NetworkManager.Settings"),
                     QStringLiteral("ConnectionRemoved"), this, SLOT(onSettingsTopologyChanged()));
        mBus.connect(mServiceName, QString(), QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("Updated"), this,
                     SLOT(onSettingsTopologyChanged()));
        mBus.connect(mServiceName, QString(), QStringLiteral("org.freedesktop.NetworkManager.VPN.Connection"), QStringLiteral("VpnStateChanged"), this,
                     SLOT(onSettingsTopologyChanged()));
    }

    void CNmVpnBackend::onNmPropertiesChanged(const QString& interfaceName, const QVariantMap& changedProperties, const QStringList& /*invalidatedProperties*/) {
        if (interfaceName == u"org.freedesktop.NetworkManager" && changedProperties.contains(QStringLiteral("ActiveConnections")))
            scheduleRefresh();
    }

    void CNmVpnBackend::onSettingsTopologyChanged() {
        scheduleRefresh();
    }

    void CNmVpnBackend::scheduleRefresh() {
        if (!mDebounceTimer->isActive())
            mDebounceTimer->start();
    }

    void CNmVpnBackend::setAvailable(bool available) {
        if (mAvailable == available)
            return;
        mAvailable = available;
        Q_EMIT availableChanged(mAvailable);
    }

    void CNmVpnBackend::refresh() {
        if (!mBus.isConnected()) {
            setAvailable(false);
            if (!mProfiles.isEmpty()) {
                mProfiles.clear();
                Q_EMIT profilesUpdated();
            }
            return;
        }

        connectSignals();

        ++mGeneration;
        const quint64 generation = mGeneration;
        mPendingProfiles.clear();
        mPendingActive.clear();
        mPendingCalls = 2;
        mRefreshing   = true;

        queryConnections(generation);
        queryActiveConnections(generation);
    }

    void CNmVpnBackend::queryConnections(quint64 generation) {
        auto  msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager/Settings"),
                                                   QStringLiteral("org.freedesktop.NetworkManager.Settings"), QStringLiteral("ListConnections"));

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<QList<QDBusObjectPath>> reply(*callWatcher);
            if (!reply.isValid()) {
                setAvailable(false);
                completePending(generation);
                return;
            }

            setAvailable(true);
            const QList<QDBusObjectPath> paths = reply.value();
            for (const QDBusObjectPath& path : paths) {
                if (!nm_dbus::isValidObjectPath(path.path()))
                    continue;
                ++mPendingCalls;
                queryConnectionSettings(path.path(), generation);
            }
            completePending(generation);
        });
    }

    void CNmVpnBackend::queryConnectionSettings(const QString& connPath, quint64 generation) {
        auto  msg = QDBusMessage::createMethodCall(mServiceName, connPath, QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("GetSettings"));

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, connPath, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<NmConnectionSettings> reply(*callWatcher);
            if (reply.isValid()) {
                const NmConnectionSettings settings = reply.value();
                const QVariantMap          conn     = settings.value(QStringLiteral("connection"));
                const QString              type     = conn.value(QStringLiteral("type")).toString();

                if (type == u"wireguard" || type == u"vpn") {
                    SVpnProfile profile;
                    profile.settingsPath       = connPath;
                    profile.uuid               = conn.value(QStringLiteral("uuid")).toString();
                    profile.id                 = QStringLiteral("nm:%1").arg(profile.uuid.isEmpty() ? connPath : profile.uuid);
                    profile.name               = conn.value(QStringLiteral("id")).toString();
                    profile.backend            = EVpnBackend::NetworkManager;
                    profile.interfaceName      = conn.value(QStringLiteral("interface-name")).toString();
                    profile.autostart          = conn.value(QStringLiteral("autoconnect"), false).toBool();
                    profile.autostartMode      = profile.autostart ? EVpnAutostartMode::Enabled : EVpnAutostartMode::Disabled;
                    profile.canToggleAutostart = true;
                    profile.canMaskRuntime     = false;
                    profile.canEdit            = true;
                    profile.canDelete          = true;

                    if (type == u"wireguard") {
                        profile.protocol             = EVpnProtocol::WireGuard;
                        profile.protocolLabel        = vpnProtocolLabel(EVpnProtocol::WireGuard);
                        const QVariantMap      wg    = settings.value(QStringLiteral("wireguard"));
                        const NmVariantMapList peers = nm_dbus::extractVariantMapList(wg.value(QStringLiteral("peers")));
                        for (const QVariantMap& peer : peers) {
                            const QString ep = peer.value(QStringLiteral("endpoint")).toString().trimmed();
                            if (!ep.isEmpty()) {
                                profile.endpoint = ep;
                                break;
                            }
                        }
                    } else {
                        const QVariantMap vpn  = settings.value(QStringLiteral("vpn"));
                        const QString     svc  = vpn.value(QStringLiteral("service-type")).toString();
                        const NmStringMap data = nm_dbus::extractStringMap(vpn.value(QStringLiteral("data")));
                        profile.serviceType    = svc;
                        profile.protocol       = vpnProtocolFromNmServiceType(svc);
                        profile.protocolLabel  = vpnProtocolLabel(profile.protocol);
                        if (data.contains(QStringLiteral("remote")))
                            profile.endpoint = data.value(QStringLiteral("remote"));
                        else if (data.contains(QStringLiteral("gateway")))
                            profile.endpoint = data.value(QStringLiteral("gateway"));
                        else if (data.contains(QStringLiteral("address")))
                            profile.endpoint = data.value(QStringLiteral("address"));
                    }

                    ++mPendingCalls;
                    queryConnectionFlagsAndStore(connPath, std::move(profile), generation);
                }
            }
            completePending(generation);
        });
    }

    void CNmVpnBackend::queryConnectionFlagsAndStore(const QString& connPath, SVpnProfile profile, quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, connPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
        msg << QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection") << QStringLiteral("Flags");

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, connPath, profile = std::move(profile), generation](QDBusPendingCallWatcher* callWatcher) mutable {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<QDBusVariant> reply(*callWatcher);
            const quint32                         flags = reply.isValid() ? reply.value().variant().toUInt() : 0U;
            if (!isEphemeralConnectionFlags(flags))
                mPendingProfiles.insert(connPath, std::move(profile));

            completePending(generation);
        });
    }

    void CNmVpnBackend::queryActiveConnections(quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.DBus.Properties"),
                                                  QStringLiteral("Get"));
        msg << QStringLiteral("org.freedesktop.NetworkManager") << QStringLiteral("ActiveConnections");

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<QDBusVariant> reply(*callWatcher);
            if (reply.isValid()) {
                const QList<QDBusObjectPath> activePaths = nm_dbus::extractObjectPathList(reply.value().variant());
                for (const QDBusObjectPath& path : activePaths) {
                    if (!nm_dbus::isValidObjectPath(path.path()))
                        continue;
                    ++mPendingCalls;
                    queryActiveConnectionProps(path.path(), generation);
                }
            }
            completePending(generation);
        });
    }

    void CNmVpnBackend::queryActiveConnectionProps(const QString& activePath, quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, activePath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        msg << QStringLiteral("org.freedesktop.NetworkManager.Connection.Active");

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, activePath, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (reply.isValid()) {
                const QVariantMap props = reply.value();
                const QString     type  = props.value(QStringLiteral("Type")).toString();
                const bool        isVpn = props.value(QStringLiteral("Vpn")).toBool();
                if (type == u"wireguard" || type == u"vpn" || isVpn) {
                    SActiveInfo info;
                    info.activePath     = activePath;
                    info.connectionPath = props.value(QStringLiteral("Connection")).value<QDBusObjectPath>().path();
                    info.uuid           = props.value(QStringLiteral("Uuid")).toString();
                    info.type           = type;
                    info.isVpn          = isVpn;
                    info.state          = mapNmActiveState(props.value(QStringLiteral("State")).toUInt());
                    info.ip4ConfigPath  = props.value(QStringLiteral("Ip4Config")).value<QDBusObjectPath>().path();
                    info.ip6ConfigPath  = props.value(QStringLiteral("Ip6Config")).value<QDBusObjectPath>().path();
                    mPendingActive.insert(activePath, info);

                    if (isVpn) {
                        ++mPendingCalls;
                        queryVpnState(activePath, generation);
                    }
                    if (nm_dbus::isValidObjectPath(info.ip4ConfigPath)) {
                        ++mPendingCalls;
                        queryIpConfig(activePath, info.ip4ConfigPath, false, generation);
                    }
                    if (nm_dbus::isValidObjectPath(info.ip6ConfigPath)) {
                        ++mPendingCalls;
                        queryIpConfig(activePath, info.ip6ConfigPath, true, generation);
                    }
                }
            }
            completePending(generation);
        });
    }

    void CNmVpnBackend::queryVpnState(const QString& activePath, quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, activePath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
        msg << QStringLiteral("org.freedesktop.NetworkManager.VPN.Connection") << QStringLiteral("VpnState");

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, activePath, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<QDBusVariant> reply(*callWatcher);
            if (reply.isValid()) {
                auto it = mPendingActive.find(activePath);
                if (it != mPendingActive.end())
                    it->state = mapNmVpnState(reply.value().variant().toUInt());
            }
            completePending(generation);
        });
    }

    void CNmVpnBackend::queryIpConfig(const QString& activePath, const QString& configPath, bool ipv6, quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, configPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        msg << (ipv6 ? QStringLiteral("org.freedesktop.NetworkManager.IP6Config") : QStringLiteral("org.freedesktop.NetworkManager.IP4Config"));

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, activePath, ipv6, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (reply.isValid()) {
                auto it = mPendingActive.find(activePath);
                if (it != mPendingActive.end()) {
                    const QVariantMap      props   = reply.value();
                    const NmVariantMapList entries = nm_dbus::extractVariantMapList(props.value(QStringLiteral("AddressData")));
                    const QString          addr    = nm_dbus::pickPrimaryAddress(entries, ipv6);
                    if (ipv6)
                        it->ipv6Address = addr;
                    else
                        it->ipv4Address = addr;

                    const QStringList dnsServers = nm_dbus::extractDnsServers(props, ipv6);
                    for (const QString& dns : dnsServers) {
                        if (!it->dnsServers.contains(dns))
                            it->dnsServers.append(dns);
                    }
                }
            }
            completePending(generation);
        });
    }

    void CNmVpnBackend::completePending(quint64 generation) {
        if (generation != mGeneration)
            return;
        if (mPendingCalls > 0)
            --mPendingCalls;
        if (mPendingCalls == 0)
            finalizeRefresh();
    }

    void CNmVpnBackend::finalizeRefresh() {
        mRefreshing = false;

        for (const SActiveInfo& active : std::as_const(mPendingActive)) {
            QString matchedKey;
            if (mPendingProfiles.contains(active.connectionPath)) {
                matchedKey = active.connectionPath;
            } else if (!active.uuid.isEmpty()) {
                for (auto cand = mPendingProfiles.cbegin(); cand != mPendingProfiles.cend(); ++cand) {
                    if (cand.value().uuid == active.uuid) {
                        matchedKey = cand.key();
                        break;
                    }
                }
            }
            if (!matchedKey.isEmpty()) {
                SVpnProfile& profile = mPendingProfiles[matchedKey];
                profile.activePath   = active.activePath;
                profile.state        = active.state;
                profile.ipv4Address  = active.ipv4Address;
                profile.ipv6Address  = active.ipv6Address;
                profile.dnsServers   = active.dnsServers;
            }
        }

        mProfiles = mPendingProfiles.values();
        Q_EMIT profilesUpdated();
    }

    void CNmVpnBackend::activate(const QString& profileId, const QString& settingsPath) {
        if (!mBus.isConnected() || !nm_dbus::isValidObjectPath(settingsPath)) {
            Q_EMIT operationFailed(QStringLiteral("connect"), profileId, QStringLiteral("NetworkManager D-Bus unavailable."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.NetworkManager"),
                                                  QStringLiteral("ActivateConnection"));
        msg << QVariant::fromValue(QDBusObjectPath(settingsPath)) << QVariant::fromValue(QDBusObjectPath(QStringLiteral("/")))
            << QVariant::fromValue(QDBusObjectPath(QStringLiteral("/")));
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QDBusObjectPath> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("connect"), profileId, reply.error().message());
                return;
            }
            Q_EMIT operationSucceeded(QStringLiteral("connect"), profileId, reply.value().path());
            scheduleRefresh();
        });
    }

    void CNmVpnBackend::deactivate(const QString& profileId, const QString& activePath) {
        if (!mBus.isConnected() || !nm_dbus::isValidObjectPath(activePath)) {
            Q_EMIT operationFailed(QStringLiteral("disconnect"), profileId, QStringLiteral("No active NetworkManager VPN connection."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.NetworkManager"),
                                                  QStringLiteral("DeactivateConnection"));
        msg << QVariant::fromValue(QDBusObjectPath(activePath));
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("disconnect"), profileId, reply.error().message());
                return;
            }
            Q_EMIT operationSucceeded(QStringLiteral("disconnect"), profileId, {});
            scheduleRefresh();
        });
    }

    void CNmVpnBackend::setAutoconnect(const QString& profileId, const QString& settingsPath, bool enabled) {
        if (!mBus.isConnected() || !nm_dbus::isValidObjectPath(settingsPath)) {
            Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, QStringLiteral("Invalid NetworkManager profile path."));
            return;
        }

        auto getMsg =
            QDBusMessage::createMethodCall(mServiceName, settingsPath, QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("GetSettings"));
        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(getMsg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId, settingsPath, enabled](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<NmConnectionSettings> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, reply.error().message());
                return;
            }

            NmConnectionSettings updated = reply.value();
            QVariantMap          conn    = updated.value(QStringLiteral("connection"));
            conn.insert(QStringLiteral("autoconnect"), enabled);
            updated.insert(QStringLiteral("connection"), conn);
            updateConnection(profileId, settingsPath, updated);
        });
    }

    void CNmVpnBackend::addConnection(const NmConnectionSettings& settings, const QString& displayName) {
        if (!mBus.isConnected()) {
            Q_EMIT operationFailed(QStringLiteral("create"), displayName, QStringLiteral("NetworkManager D-Bus unavailable."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager/Settings"),
                                                  QStringLiteral("org.freedesktop.NetworkManager.Settings"), QStringLiteral("AddConnection"));
        msg << QVariant::fromValue(settings);
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, displayName](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QDBusObjectPath> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("create"), displayName, reply.error().message());
                return;
            }
            Q_EMIT operationSucceeded(QStringLiteral("create"), displayName, reply.value().path());
            scheduleRefresh();
        });
    }

    void CNmVpnBackend::updateConnection(const QString& profileId, const QString& settingsPath, const NmConnectionSettings& settings) {
        if (!mBus.isConnected() || !nm_dbus::isValidObjectPath(settingsPath)) {
            Q_EMIT operationFailed(QStringLiteral("update"), profileId, QStringLiteral("Invalid NetworkManager profile path."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, settingsPath, QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("Update2"));
        msg << QVariant::fromValue(settings) << QVariant::fromValue(K_NM_UPDATE2_FLAG_TO_DISK) << QVariant::fromValue(QVariantMap{});
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("update"), profileId, reply.error().message());
                return;
            }
            Q_EMIT operationSucceeded(QStringLiteral("update"), profileId, {});
            scheduleRefresh();
        });
    }

    void CNmVpnBackend::deleteConnection(const QString& profileId, const QString& settingsPath) {
        if (!mBus.isConnected() || !nm_dbus::isValidObjectPath(settingsPath)) {
            Q_EMIT operationFailed(QStringLiteral("delete"), profileId, QStringLiteral("Invalid NetworkManager profile path."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, settingsPath, QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("Delete"));
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("delete"), profileId, reply.error().message());
                return;
            }
            Q_EMIT operationSucceeded(QStringLiteral("delete"), profileId, {});
            scheduleRefresh();
        });
    }

    void CNmVpnBackend::fetchForEdit(const QString& profileId, const QString& settingsPath, EVpnProtocol protocol) {
        if (!mBus.isConnected() || !nm_dbus::isValidObjectPath(settingsPath)) {
            Q_EMIT operationFailed(QStringLiteral("edit"), profileId, QStringLiteral("Invalid NetworkManager profile path."));
            return;
        }

        auto getMsg =
            QDBusMessage::createMethodCall(mServiceName, settingsPath, QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("GetSettings"));
        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(getMsg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId, settingsPath, protocol](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<NmConnectionSettings> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("edit"), profileId, reply.error().message());
                return;
            }

            const NmConnectionSettings settings    = reply.value();
            const QString              secretGroup = (protocol == EVpnProtocol::WireGuard) ? QStringLiteral("wireguard") : QStringLiteral("vpn");

            auto                       secMsg =
                QDBusMessage::createMethodCall(mServiceName, settingsPath, QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection"), QStringLiteral("GetSecrets"));
            secMsg << secretGroup;
            secMsg.setInteractiveAuthorizationAllowed(true);

            auto* secWatcher = new QDBusPendingCallWatcher(mBus.asyncCall(secMsg), this);
            connect(secWatcher, &QDBusPendingCallWatcher::finished, this, [this, profileId, protocol, settings](QDBusPendingCallWatcher* secCall) {
                secCall->deleteLater();
                const QDBusPendingReply<NmConnectionSettings> secReply(*secCall);
                const NmConnectionSettings                    secrets = secReply.isValid() ? secReply.value() : NmConnectionSettings{};

                QVariantMap                                   form;
                if (protocol == EVpnProtocol::WireGuard)
                    form = CVpnConfigParser::readWireGuardForm(settings, secrets);
                else if (protocol == EVpnProtocol::OpenVpn)
                    form = CVpnConfigParser::readOpenVpnForm(settings, secrets);
                else
                    form = CVpnConfigParser::readGenericNmVpnForm(settings, secrets);

                Q_EMIT profileLoadedForEdit(profileId, vpnProtocolKey(protocol), form);
            });
        });
    }

} // namespace vast
