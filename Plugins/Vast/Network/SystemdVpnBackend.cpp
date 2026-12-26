#include "SystemdVpnBackend.hpp"

#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qdbuspendingreply.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qnetworkinterface.h>
#include <qtimer.h>

#include <utility>

namespace vast {

    namespace {

        constexpr int             K_SYSTEMD_DEBOUNCE_MS = 120;

        [[nodiscard]] QStringList vpnUnitPatterns() {
            return {
                QStringLiteral("wg-quick-*.service"), QStringLiteral("wg-quick@*.service"),       QStringLiteral("wireguard-*.service"),
                QStringLiteral("openvpn-*.service"),  QStringLiteral("openvpn-client@*.service"), QStringLiteral("warp-svc.service"),
            };
        }

        [[nodiscard]] EVpnState mapSystemdActiveState(const QString& activeState) {
            if (activeState == u"active")
                return EVpnState::Connected;
            if (activeState == u"activating" || activeState == u"reloading")
                return EVpnState::Connecting;
            if (activeState == u"deactivating")
                return EVpnState::Disconnecting;
            if (activeState == u"failed")
                return EVpnState::Failed;
            return EVpnState::Disconnected;
        }

        void populateLiveInterfaceAddresses(const QString& interfaceName, QString& ipv4Out, QString& ipv6Out) {
            if (interfaceName.isEmpty())
                return;
            const QNetworkInterface iface = QNetworkInterface::interfaceFromName(interfaceName);
            if (!iface.isValid())
                return;

            QString    fallbackV6;
            const auto entries = iface.addressEntries();
            for (const QNetworkAddressEntry& entry : entries) {
                const QHostAddress ip = entry.ip();
                if (ip.isNull() || ip.isLoopback())
                    continue;
                const int     prefix    = entry.prefixLength();
                const QString formatted = prefix > 0 ? QStringLiteral("%1/%2").arg(ip.toString()).arg(prefix) : ip.toString();
                if (ip.protocol() == QAbstractSocket::IPv4Protocol) {
                    if (ipv4Out.isEmpty())
                        ipv4Out = formatted;
                } else if (ip.protocol() == QAbstractSocket::IPv6Protocol) {
                    if (!ip.isLinkLocal()) {
                        if (ipv6Out.isEmpty())
                            ipv6Out = formatted;
                    } else if (fallbackV6.isEmpty()) {
                        fallbackV6 = formatted;
                    }
                }
            }
            if (ipv6Out.isEmpty() && !fallbackV6.isEmpty())
                ipv6Out = fallbackV6;
        }

    } // namespace

    CSystemdVpnBackend::CSystemdVpnBackend(QObject* parent, QDBusConnection bus, QString serviceName, QString persistentToggleRoot) :
        QObject(parent), mBus(std::move(bus)), mServiceName(std::move(serviceName)), mPersistentToggleRoot(std::move(persistentToggleRoot)), mDebounceTimer(new QTimer(this)),
        mIsNixOs(QFile::exists(QStringLiteral("/etc/NIXOS"))) {
        registerVpnDBusMetaTypes();
        mDebounceTimer->setSingleShot(true);
        mDebounceTimer->setInterval(K_SYSTEMD_DEBOUNCE_MS);
        connect(mDebounceTimer, &QTimer::timeout, this, &CSystemdVpnBackend::refresh);
        connectSignals();
    }

    bool CSystemdVpnBackend::isManagedVpnUnitName(const QString& unitName) {
        if (!unitName.endsWith(QStringLiteral(".service")))
            return false;
        const QString stem = unitName.left(unitName.size() - 8);

        if (stem.startsWith(QStringLiteral("wg-quick-")))
            return stem.size() > 9;
        if (stem.startsWith(QStringLiteral("wg-quick@")))
            return stem.size() > 9;
        if (stem.startsWith(QStringLiteral("wireguard-"))) {
            if (stem.size() <= 10)
                return false;
            if (stem.contains(QStringLiteral("-peer-")) || stem.endsWith(QStringLiteral("-key")))
                return false;
            return true;
        }
        if (stem.startsWith(QStringLiteral("openvpn-client@")))
            return stem.size() > 15;
        if (stem.startsWith(QStringLiteral("openvpn-")))
            return stem.size() > 8 && !stem.startsWith(QStringLiteral("openvpn-server@"));
        return false;
    }

    bool CSystemdVpnBackend::parseVpnUnitMeta(const QString& unitName, EVpnProtocol& protocolOut, QString& interfaceOut, QString& displayNameOut) {
        if (!isManagedVpnUnitName(unitName))
            return false;

        const QString stem = unitName.left(unitName.size() - 8);
        if (stem.startsWith(QStringLiteral("wg-quick-"))) {
            const QString iface = stem.mid(9);
            protocolOut         = EVpnProtocol::WireGuard;
            interfaceOut        = iface;
            displayNameOut      = iface;
            return true;
        }
        if (stem.startsWith(QStringLiteral("wg-quick@"))) {
            const QString iface = stem.mid(9);
            protocolOut         = EVpnProtocol::WireGuard;
            interfaceOut        = iface;
            displayNameOut      = iface;
            return true;
        }
        if (stem.startsWith(QStringLiteral("wireguard-"))) {
            const QString iface = stem.mid(10);
            protocolOut         = EVpnProtocol::WireGuard;
            interfaceOut        = iface;
            displayNameOut      = iface;
            return true;
        }
        if (stem.startsWith(QStringLiteral("openvpn-client@"))) {
            const QString name = stem.mid(15);
            protocolOut        = EVpnProtocol::OpenVpn;
            interfaceOut.clear();
            displayNameOut = name;
            return true;
        }
        if (stem.startsWith(QStringLiteral("openvpn-"))) {
            const QString name = stem.mid(8);
            protocolOut        = EVpnProtocol::OpenVpn;
            interfaceOut.clear();
            displayNameOut = name;
            return true;
        }
        return false;
    }

    bool CSystemdVpnBackend::isUnitPathImmutableNix(const QString& unitFilePath, bool isNixOs) {
        if (unitFilePath.startsWith(QStringLiteral("/nix/store/")))
            return true;
        if (isNixOs && unitFilePath.startsWith(QStringLiteral("/etc/systemd/system/")))
            return true;
        return false;
    }

    bool CSystemdVpnBackend::available() const noexcept {
        return mAvailable;
    }

    bool CSystemdVpnBackend::warpServiceActive() const noexcept {
        return mWarpServiceActive;
    }

    bool CSystemdVpnBackend::warpServicePresent() const noexcept {
        return mWarpServicePresent;
    }

    const QList<SVpnProfile>& CSystemdVpnBackend::profiles() const noexcept {
        return mProfiles;
    }

    void CSystemdVpnBackend::setIsNixOsOverride(bool isNixOs) {
        mIsNixOs = isNixOs;
    }

    void CSystemdVpnBackend::connectSignals() {
        if (mSignalsConnected || !mBus.isConnected())
            return;
        mSignalsConnected = true;

        auto subMsg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                     QStringLiteral("Subscribe"));
        mBus.asyncCall(subMsg);

        mBus.connect(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"), QStringLiteral("JobRemoved"), this,
                     SLOT(onJobRemoved(quint32, QDBusObjectPath, QString, QString)));
        mBus.connect(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"), QStringLiteral("UnitNew"), this,
                     SLOT(onUnitTopologyChanged(QString, QDBusObjectPath)));
        mBus.connect(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"), QStringLiteral("UnitRemoved"), this,
                     SLOT(onUnitTopologyChanged(QString, QDBusObjectPath)));
    }

    void CSystemdVpnBackend::onJobRemoved(quint32 /*id*/, const QDBusObjectPath& /*job*/, const QString& unit, const QString& /*result*/) {
        if (isManagedVpnUnitName(unit) || unit == u"warp-svc.service")
            scheduleRefresh();
    }

    void CSystemdVpnBackend::onUnitTopologyChanged(const QString& unit, const QDBusObjectPath& /*path*/) {
        if (isManagedVpnUnitName(unit) || unit == u"warp-svc.service")
            scheduleRefresh();
    }

    void CSystemdVpnBackend::scheduleRefresh() {
        if (!mDebounceTimer->isActive())
            mDebounceTimer->start();
    }

    void CSystemdVpnBackend::setAvailable(bool available) {
        if (mAvailable == available)
            return;
        mAvailable = available;
        Q_EMIT availableChanged(mAvailable);
    }

    QSet<QString> CSystemdVpnBackend::loadManagedToggleUnits() const {
        QSet<QString> units;
        QFile         manifest(QDir(mPersistentToggleRoot).filePath(QStringLiteral("managed-units")));
        if (!manifest.open(QIODevice::ReadOnly | QIODevice::Text))
            return units;
        while (!manifest.atEnd()) {
            const QString line = QString::fromUtf8(manifest.readLine()).trimmed();
            if (!line.isEmpty() && !line.startsWith(u'#'))
                units.insert(line);
        }
        return units;
    }

    QString CSystemdVpnBackend::disabledMarkerPath(const QString& unitName) const {
        return QDir(mPersistentToggleRoot).filePath(QStringLiteral("disabled/%1").arg(unitName));
    }

    bool CSystemdVpnBackend::hasPersistentToggleForUnit(const QString& unitName, const QSet<QString>& managedUnits) const {
        const QFileInfo disabledDir(QDir(mPersistentToggleRoot).filePath(QStringLiteral("disabled")));
        if (!disabledDir.exists() || !disabledDir.isDir() || !disabledDir.isWritable())
            return false;
        return managedUnits.contains(unitName) || managedUnits.contains(QStringLiteral("*"));
    }

    void CSystemdVpnBackend::refresh() {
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
        mPendingUnits.clear();
        mPendingUnitFiles.clear();
        mPendingCalls = 2;

        queryUnits(generation);
        queryUnitFiles(generation);
    }

    void CSystemdVpnBackend::queryUnits(quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                  QStringLiteral("ListUnitsByPatterns"));
        msg << QStringList{} << vpnUnitPatterns();

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<SystemdUnitInfoList> reply(*callWatcher);
            if (!reply.isValid()) {
                setAvailable(false);
                completePending(generation);
                return;
            }

            setAvailable(true);
            const SystemdUnitInfoList units = reply.value();
            for (const SSystemdUnitInfo& unit : units) {
                if (unit.loadState == u"not-found")
                    continue;
                mPendingUnits.insert(unit.name, unit);
            }
            completePending(generation);
        });
    }

    void CSystemdVpnBackend::queryUnitFiles(quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                  QStringLiteral("ListUnitFilesByPatterns"));
        msg << QStringList{} << vpnUnitPatterns();

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mGeneration)
                return;

            const QDBusPendingReply<SystemdUnitFileInfoList> reply(*callWatcher);
            if (reply.isValid()) {
                const SystemdUnitFileInfoList files = reply.value();
                for (const SSystemdUnitFileInfo& fileInfo : files) {
                    const QString unitName = QFileInfo(fileInfo.path).fileName();
                    if (!unitName.isEmpty())
                        mPendingUnitFiles.insert(unitName, fileInfo);
                }
            }
            completePending(generation);
        });
    }

    void CSystemdVpnBackend::completePending(quint64 generation) {
        if (generation != mGeneration)
            return;
        if (mPendingCalls > 0)
            --mPendingCalls;
        if (mPendingCalls == 0)
            finalizeRefresh();
    }

    void CSystemdVpnBackend::finalizeRefresh() {
        const bool newWarpPresent = mPendingUnits.contains(QStringLiteral("warp-svc.service")) || mPendingUnitFiles.contains(QStringLiteral("warp-svc.service"));
        const bool newWarpActive  = mPendingUnits.contains(QStringLiteral("warp-svc.service")) && mPendingUnits.value(QStringLiteral("warp-svc.service")).activeState == u"active";
        if (newWarpPresent != mWarpServicePresent || newWarpActive != mWarpServiceActive) {
            mWarpServicePresent = newWarpPresent;
            mWarpServiceActive  = newWarpActive;
            Q_EMIT warpServiceStateChanged(mWarpServicePresent, mWarpServiceActive);
        }

        QSet<QString> allUnitNames;
        for (auto it = mPendingUnits.constBegin(); it != mPendingUnits.constEnd(); ++it) {
            if (isManagedVpnUnitName(it.key()))
                allUnitNames.insert(it.key());
        }
        for (auto it = mPendingUnitFiles.constBegin(); it != mPendingUnitFiles.constEnd(); ++it) {
            if (isManagedVpnUnitName(it.key()))
                allUnitNames.insert(it.key());
        }

        const QSet<QString> managedToggleUnits = loadManagedToggleUnits();
        QList<SVpnProfile>  result;
        result.reserve(allUnitNames.size());

        for (const QString& unitName : std::as_const(allUnitNames)) {
            EVpnProtocol protocol = EVpnProtocol::Other;
            QString      ifaceName;
            QString      displayName;
            if (!parseVpnUnitMeta(unitName, protocol, ifaceName, displayName))
                continue;

            const SSystemdUnitInfo     unitInfo = mPendingUnits.value(unitName);
            const SSystemdUnitFileInfo fileInfo = mPendingUnitFiles.value(unitName);

            SVpnProfile                profile;
            profile.id            = QStringLiteral("systemd:%1").arg(unitName);
            profile.name          = displayName;
            profile.backend       = EVpnBackend::SystemdUnit;
            profile.protocol      = protocol;
            profile.protocolLabel = vpnProtocolLabel(protocol);
            profile.unitName      = unitName;
            profile.interfaceName = ifaceName;
            profile.state         = mPendingUnits.contains(unitName) ? mapSystemdActiveState(unitInfo.activeState) : EVpnState::Disconnected;
            profile.canEdit       = false;
            profile.canDelete     = false;

            const bool immutableNix  = isUnitPathImmutableNix(fileInfo.path, mIsNixOs);
            const bool maskedRuntime = (fileInfo.state == u"masked-runtime" || unitInfo.loadState == u"masked");
            const bool fileEnabled   = (fileInfo.state == u"enabled" || fileInfo.state == u"enabled-runtime" || fileInfo.state == u"linked" || fileInfo.state == u"linked-runtime");
            const bool persistentAvail = hasPersistentToggleForUnit(unitName, managedToggleUnits);

            if (maskedRuntime) {
                profile.autostart          = false;
                profile.autostartMode      = EVpnAutostartMode::MaskedRuntime;
                profile.canToggleAutostart = false;
                profile.canMaskRuntime     = true;
                profile.readOnlyReason     = QStringLiteral("Runtime-masked until next reboot.");
            } else if (persistentAvail) {
                const bool disabledByMarker = QFile::exists(disabledMarkerPath(unitName));
                profile.autostart           = !disabledByMarker;
                profile.autostartMode       = profile.autostart ? EVpnAutostartMode::Enabled : EVpnAutostartMode::Disabled;
                profile.canToggleAutostart  = true;
                profile.canMaskRuntime      = true;
                profile.readOnlyReason      = QStringLiteral("Declarative NixOS unit (persistent boot toggle enabled).");
            } else if (immutableNix) {
                profile.autostart          = fileEnabled;
                profile.autostartMode      = EVpnAutostartMode::ManagedByNixOs;
                profile.canToggleAutostart = false;
                profile.canMaskRuntime     = true;
                profile.readOnlyReason     = QStringLiteral("Declarative NixOS unit (boot autostart managed in Nix).");
            } else {
                const bool isStatic        = (fileInfo.state == u"static" || fileInfo.state == u"indirect" || fileInfo.state.isEmpty());
                profile.autostart          = fileEnabled;
                profile.autostartMode      = isStatic ? EVpnAutostartMode::Unsupported : (fileEnabled ? EVpnAutostartMode::Enabled : EVpnAutostartMode::Disabled);
                profile.canToggleAutostart = !isStatic;
                profile.canMaskRuntime     = true;
                profile.readOnlyReason     = QStringLiteral("Managed by systemd unit %1.").arg(unitName);
            }

            if (profile.state == EVpnState::Connected && !profile.interfaceName.isEmpty())
                populateLiveInterfaceAddresses(profile.interfaceName, profile.ipv4Address, profile.ipv6Address);

            result.append(std::move(profile));
        }

        mProfiles = std::move(result);
        Q_EMIT profilesUpdated();
    }

    void CSystemdVpnBackend::startUnit(const QString& profileId, const QString& unitName) {
        if (!mBus.isConnected() || unitName.isEmpty()) {
            Q_EMIT operationFailed(QStringLiteral("connect"), profileId, QStringLiteral("systemd D-Bus unavailable."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                  QStringLiteral("StartUnit"));
        msg << unitName << QStringLiteral("replace");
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

    void CSystemdVpnBackend::stopUnit(const QString& profileId, const QString& unitName) {
        if (!mBus.isConnected() || unitName.isEmpty()) {
            Q_EMIT operationFailed(QStringLiteral("disconnect"), profileId, QStringLiteral("systemd D-Bus unavailable."));
            return;
        }

        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                  QStringLiteral("StopUnit"));
        msg << unitName << QStringLiteral("replace");
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QDBusObjectPath> reply(*callWatcher);
            if (!reply.isValid()) {
                Q_EMIT operationFailed(QStringLiteral("disconnect"), profileId, reply.error().message());
                return;
            }
            Q_EMIT operationSucceeded(QStringLiteral("disconnect"), profileId, reply.value().path());
            scheduleRefresh();
        });
    }

    void CSystemdVpnBackend::setAutostart(const QString& profileId, const QString& unitName, bool enabled) {
        if (unitName.isEmpty()) {
            Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, QStringLiteral("Empty systemd unit name."));
            return;
        }

        const QSet<QString> managedToggleUnits = loadManagedToggleUnits();
        if (hasPersistentToggleForUnit(unitName, managedToggleUnits)) {
            const QString marker = disabledMarkerPath(unitName);
            if (enabled) {
                if (QFile::exists(marker) && !QFile::remove(marker)) {
                    Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, QStringLiteral("Failed to remove boot-disable marker %1.").arg(marker));
                    return;
                }
            } else {
                QFile file(marker);
                if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                    Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, QStringLiteral("Failed to create boot-disable marker %1.").arg(marker));
                    return;
                }
                file.close();
            }
            Q_EMIT operationSucceeded(QStringLiteral("autostart"), profileId, enabled ? QStringLiteral("enabled") : QStringLiteral("disabled"));
            scheduleRefresh();
            return;
        }

        if (!mBus.isConnected()) {
            Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, QStringLiteral("systemd D-Bus unavailable."));
            return;
        }

        QDBusMessage msg;
        if (enabled) {
            msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                 QStringLiteral("EnableUnitFiles"));
            msg << QStringList{unitName} << false << false;
        } else {
            msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                 QStringLiteral("DisableUnitFiles"));
            msg << QStringList{unitName} << false;
        }
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId, enabled](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusMessage reply = callWatcher->reply();
            if (reply.type() == QDBusMessage::ErrorMessage) {
                Q_EMIT operationFailed(QStringLiteral("autostart"), profileId, reply.errorMessage());
                return;
            }
            reloadDaemon();
            Q_EMIT operationSucceeded(QStringLiteral("autostart"), profileId, enabled ? QStringLiteral("enabled") : QStringLiteral("disabled"));
            scheduleRefresh();
        });
    }

    void CSystemdVpnBackend::setRuntimeMasked(const QString& profileId, const QString& unitName, bool masked) {
        if (!mBus.isConnected() || unitName.isEmpty()) {
            Q_EMIT operationFailed(QStringLiteral("mask"), profileId, QStringLiteral("systemd D-Bus unavailable."));
            return;
        }

        QDBusMessage msg;
        if (masked) {
            msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                 QStringLiteral("MaskUnitFiles"));
            msg << QStringList{unitName} << true << true;
        } else {
            msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"),
                                                 QStringLiteral("UnmaskUnitFiles"));
            msg << QStringList{unitName} << true;
        }
        msg.setInteractiveAuthorizationAllowed(true);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, profileId, masked](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusMessage reply = callWatcher->reply();
            if (reply.type() == QDBusMessage::ErrorMessage) {
                Q_EMIT operationFailed(QStringLiteral("mask"), profileId, reply.errorMessage());
                return;
            }
            reloadDaemon();
            Q_EMIT operationSucceeded(QStringLiteral("mask"), profileId, masked ? QStringLiteral("masked") : QStringLiteral("unmasked"));
            scheduleRefresh();
        });
    }

    void CSystemdVpnBackend::reloadDaemon() {
        auto msg =
            QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/systemd1"), QStringLiteral("org.freedesktop.systemd1.Manager"), QStringLiteral("Reload"));
        msg.setInteractiveAuthorizationAllowed(true);
        mBus.asyncCall(msg);
    }

} // namespace vast
