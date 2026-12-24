#include "NetworkDeviceInspector.hpp"

#include "NetworkSettingsCodec.hpp"

#include <qbytearray.h>
#include <qdbusargument.h>
#include <qdbusextratypes.h>
#include <qdbusmessage.h>
#include <qdbusmetatype.h>
#include <qdbuspendingcall.h>
#include <qdbuspendingreply.h>
#include <qlist.h>
#include <qmetatype.h>

#include <mutex>
#include <utility>

namespace vast {

    namespace {

        void ensureNmMetaTypesRegistered() {
            static std::once_flag onceFlag;
            std::call_once(onceFlag, []() { qDBusRegisterMetaType<NmConnectionSettings>(); });
        }

        [[nodiscard]] bool isValidPsk(const QString& password) {
            const qsizetype len = password.size();
            if (len >= 8 && len <= 63)
                return true;
            if (len == 64) {
                for (const QChar ch : password) {
                    const ushort u     = ch.unicode();
                    const bool   isHex = (u >= '0' && u <= '9') || (u >= 'a' && u <= 'f') || (u >= 'A' && u <= 'F');
                    if (!isHex)
                        return false;
                }
                return true;
            }
            return false;
        }

        [[nodiscard]] QList<QVariantMap> extractVariantMapList(const QVariant& value) {
            QList<QVariantMap> items;
            if (!value.isValid() || value.isNull())
                return items;

            if (value.canConvert<QDBusArgument>()) {
                const auto arg = value.value<QDBusArgument>();
                if (arg.currentType() == QDBusArgument::ArrayType) {
                    arg.beginArray();
                    while (!arg.atEnd()) {
                        QVariantMap entry;
                        arg >> entry;
                        items.append(entry);
                    }
                    arg.endArray();
                }
                return items;
            }

            const QVariantList list = value.toList();
            for (const QVariant& entry : list)
                items.append(entry.toMap());
            return items;
        }

        [[nodiscard]] QList<QByteArray> extractByteArrayList(const QVariant& value) {
            QList<QByteArray> items;
            if (!value.isValid() || value.isNull())
                return items;

            if (value.canConvert<QDBusArgument>()) {
                const auto arg = value.value<QDBusArgument>();
                if (arg.currentType() == QDBusArgument::ArrayType) {
                    arg.beginArray();
                    while (!arg.atEnd()) {
                        QByteArray bytes;
                        arg >> bytes;
                        items.append(bytes);
                    }
                    arg.endArray();
                }
                return items;
            }

            const QVariantList list = value.toList();
            for (const QVariant& entry : list)
                items.append(entry.toByteArray());
            return items;
        }

        [[nodiscard]] QString pickPrimaryAddress(const QList<QVariantMap>& entries, bool ipv6) {
            QString fallback;
            for (const QVariantMap& entry : entries) {
                const QString addr = entry.value(QStringLiteral("address")).toString().trimmed();
                if (addr.isEmpty())
                    continue;
                const uint    prefix    = entry.value(QStringLiteral("prefix")).toUInt();
                const QString formatted = prefix > 0 ? QStringLiteral("%1/%2").arg(addr).arg(prefix) : addr;
                if (!ipv6)
                    return formatted;
                if (!addr.startsWith(QStringLiteral("fe80:"), Qt::CaseInsensitive))
                    return formatted;
                if (fallback.isEmpty())
                    fallback = formatted;
            }
            return fallback;
        }

        [[nodiscard]] QStringList extractDnsServers(const QVariantMap& props, bool ipv6) {
            QStringList servers;
            const auto  nsData = extractVariantMapList(props.value(QStringLiteral("NameserverData")));
            for (const QVariantMap& entry : nsData) {
                const QString addr = entry.value(QStringLiteral("address")).toString().trimmed();
                if (!addr.isEmpty() && !servers.contains(addr))
                    servers.append(addr);
            }
            if (!servers.isEmpty() || !ipv6)
                return servers;

            const CNetworkSettingsCodec codec;
            const auto                  rawV6 = extractByteArrayList(props.value(QStringLiteral("Nameservers")));
            for (const QByteArray& bytes : rawV6) {
                if (bytes.size() != 16)
                    continue;
                const QString addr = codec.decodeIpv6Bytes(bytes);
                if (!addr.isEmpty() && !servers.contains(addr))
                    servers.append(addr);
            }
            return servers;
        }

        [[nodiscard]] bool isValidObjectPath(const QString& path) {
            return !path.isEmpty() && path != QStringLiteral("/");
        }

    } // namespace

    CNetworkDeviceInspector::CNetworkDeviceInspector(QObject* parent, QDBusConnection bus, QString serviceName) :
        QObject(parent), mBus(std::move(bus)), mServiceName(std::move(serviceName)) {
        ensureNmMetaTypesRegistered();
    }

    QString CNetworkDeviceInspector::interfaceName() const {
        return mInterfaceName;
    }

    QString CNetworkDeviceInspector::ipv4Address() const {
        return mIpv4Address;
    }

    QString CNetworkDeviceInspector::ipv4Gateway() const {
        return mIpv4Gateway;
    }

    QStringList CNetworkDeviceInspector::ipv4Dns() const {
        return mIpv4Dns;
    }

    QString CNetworkDeviceInspector::ipv6Address() const {
        return mIpv6Address;
    }

    QString CNetworkDeviceInspector::ipv6Gateway() const {
        return mIpv6Gateway;
    }

    QStringList CNetworkDeviceInspector::ipv6Dns() const {
        return mIpv6Dns;
    }

    int CNetworkDeviceInspector::frequencyMhz() const {
        return mFrequencyMhz;
    }

    int CNetworkDeviceInspector::channel() const {
        return mChannel;
    }

    QString CNetworkDeviceInspector::band() const {
        return mBand;
    }

    QString CNetworkDeviceInspector::bssid() const {
        return mBssid;
    }

    int CNetworkDeviceInspector::bitrateMbps() const {
        return mBitrateMbps;
    }

    bool CNetworkDeviceInspector::refreshing() const {
        return mRefreshing;
    }

    bool CNetworkDeviceInspector::connectingHidden() const {
        return mConnectingHidden;
    }

    QString CNetworkDeviceInspector::hiddenConnectError() const {
        return mHiddenConnectError;
    }

    QString CNetworkDeviceInspector::frequencyToBand(int frequencyMhz) const {
        if (frequencyMhz >= 2400 && frequencyMhz <= 2500)
            return QStringLiteral("2.4 GHz");
        if (frequencyMhz >= 4900 && frequencyMhz <= 5900)
            return QStringLiteral("5 GHz");
        if (frequencyMhz >= 5925 && frequencyMhz <= 7125)
            return QStringLiteral("6 GHz");
        return {};
    }

    int CNetworkDeviceInspector::frequencyToChannel(int frequencyMhz) const {
        if (frequencyMhz == 2484)
            return 14;
        if (frequencyMhz >= 2412 && frequencyMhz <= 2472 && ((frequencyMhz - 2407) % 5) == 0)
            return (frequencyMhz - 2407) / 5;
        if (frequencyMhz >= 5000 && frequencyMhz <= 5900 && ((frequencyMhz - 5000) % 5) == 0)
            return (frequencyMhz - 5000) / 5;
        if (frequencyMhz == 5935)
            return 2;
        if (frequencyMhz >= 5955 && frequencyMhz <= 7115 && ((frequencyMhz - 5950) % 5) == 0)
            return (frequencyMhz - 5950) / 5;
        return 0;
    }

    QString CNetworkDeviceInspector::validateHiddenNetworkRequest(const QString& interfaceName, const QString& ssid, const QString& securityMode, const QString& password) const {
        if (interfaceName.trimmed().isEmpty())
            return QStringLiteral("noInterface");

        const QString trimmedSsid = ssid.trimmed();
        if (trimmedSsid.isEmpty())
            return QStringLiteral("emptySsid");
        if (trimmedSsid.toUtf8().size() > 32)
            return QStringLiteral("ssidTooLong");

        if (securityMode != QStringLiteral("none") && securityMode != QStringLiteral("wpa-psk") && securityMode != QStringLiteral("sae"))
            return QStringLiteral("unsupportedSecurity");

        if (securityMode != QStringLiteral("none") && !isValidPsk(password))
            return QStringLiteral("invalidPsk");

        return {};
    }

    NmConnectionSettings CNetworkDeviceInspector::buildHiddenConnectionSettings(const QString& interfaceName, const QString& ssid, const QString& securityMode,
                                                                                const QString& password) const {
        const QString        trimmedSsid = ssid.trimmed();
        NmConnectionSettings settings;

        settings.insert(QStringLiteral("connection"),
                        QVariantMap{
                            {QStringLiteral("id"), trimmedSsid},
                            {QStringLiteral("type"), QStringLiteral("802-11-wireless")},
                            {QStringLiteral("autoconnect"), true},
                            {QStringLiteral("interface-name"), interfaceName.trimmed()},
                        });

        settings.insert(QStringLiteral("802-11-wireless"),
                        QVariantMap{
                            {QStringLiteral("ssid"), trimmedSsid.toUtf8()},
                            {QStringLiteral("mode"), QStringLiteral("infrastructure")},
                            {QStringLiteral("hidden"), true},
                        });

        if (securityMode != QStringLiteral("none")) {
            settings.insert(QStringLiteral("802-11-wireless-security"),
                            QVariantMap{
                                {QStringLiteral("key-mgmt"), securityMode},
                                {QStringLiteral("psk"), password},
                            });
        }

        settings.insert(QStringLiteral("ipv4"), QVariantMap{{QStringLiteral("method"), QStringLiteral("auto")}});
        settings.insert(QStringLiteral("ipv6"), QVariantMap{{QStringLiteral("method"), QStringLiteral("auto")}});
        return settings;
    }

    void CNetworkDeviceInspector::clear() {
        ++mRefreshGeneration;
        mPendingQueries = 0;
        setRefreshing(false);

        const bool hadValues = !mInterfaceName.isEmpty() || !mIpv4Address.isEmpty() || !mIpv4Gateway.isEmpty() || !mIpv4Dns.isEmpty() || !mIpv6Address.isEmpty() ||
            !mIpv6Gateway.isEmpty() || !mIpv6Dns.isEmpty() || mFrequencyMhz != 0 || mChannel != 0 || !mBand.isEmpty() || !mBssid.isEmpty() || mBitrateMbps != 0;

        mInterfaceName.clear();
        mIpv4Address.clear();
        mIpv4Gateway.clear();
        mIpv4Dns.clear();
        mIpv6Address.clear();
        mIpv6Gateway.clear();
        mIpv6Dns.clear();
        mFrequencyMhz = 0;
        mChannel      = 0;
        mBand.clear();
        mBssid.clear();
        mBitrateMbps = 0;

        if (hadValues)
            Q_EMIT detailsChanged();
    }

    void CNetworkDeviceInspector::refresh(const QString& interfaceName) {
        const QString trimmed = interfaceName.trimmed();
        if (trimmed.isEmpty()) {
            clear();
            return;
        }

        if (!mBus.isConnected()) {
            clear();
            return;
        }

        ++mRefreshGeneration;
        const quint64 generation = mRefreshGeneration;
        if (mInterfaceName != trimmed) {
            mInterfaceName = trimmed;
            mIpv4Address.clear();
            mIpv4Gateway.clear();
            mIpv4Dns.clear();
            mIpv6Address.clear();
            mIpv6Gateway.clear();
            mIpv6Dns.clear();
            mFrequencyMhz = 0;
            mChannel      = 0;
            mBand.clear();
            mBssid.clear();
            mBitrateMbps = 0;
            Q_EMIT detailsChanged();
        }

        mPendingQueries = 0;
        setRefreshing(true);
        resolveDeviceForRefresh(trimmed, generation);
    }

    void CNetworkDeviceInspector::resolveDeviceForRefresh(const QString& interfaceName, quint64 generation) {
        const auto cached = mDevicePaths.find(interfaceName);
        if (cached != mDevicePaths.end()) {
            queryDeviceProperties(interfaceName, cached.value(), generation);
            return;
        }

        auto message = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.NetworkManager"),
                                                      QStringLiteral("GetDeviceByIpIface"));
        message << interfaceName;

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(message), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, interfaceName, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<QDBusObjectPath> reply(*callWatcher);
            if (!reply.isValid() || !isValidObjectPath(reply.value().path())) {
                setRefreshing(false);
                return;
            }

            const QString devicePath = reply.value().path();
            mDevicePaths.insert(interfaceName, devicePath);
            queryDeviceProperties(interfaceName, devicePath, generation);
        });
    }

    void CNetworkDeviceInspector::queryDeviceProperties(const QString& interfaceName, const QString& devicePath, quint64 generation) {
        mPendingQueries = 2;

        auto devMsg = QDBusMessage::createMethodCall(mServiceName, devicePath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        devMsg << QStringLiteral("org.freedesktop.NetworkManager.Device");

        auto* devWatcher = new QDBusPendingCallWatcher(mBus.asyncCall(devMsg), this);
        connect(devWatcher, &QDBusPendingCallWatcher::finished, this, [this, interfaceName, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (!reply.isValid()) {
                mDevicePaths.remove(interfaceName);
                completeSubQuery(generation);
                return;
            }

            const QVariantMap props   = reply.value();
            const QString     ip4Path = props.value(QStringLiteral("Ip4Config")).value<QDBusObjectPath>().path();
            const QString     ip6Path = props.value(QStringLiteral("Ip6Config")).value<QDBusObjectPath>().path();

            if (isValidObjectPath(ip4Path)) {
                ++mPendingQueries;
                queryIpConfig(ip4Path, false, generation);
            } else {
                mIpv4Address.clear();
                mIpv4Gateway.clear();
                mIpv4Dns.clear();
            }

            if (isValidObjectPath(ip6Path)) {
                ++mPendingQueries;
                queryIpConfig(ip6Path, true, generation);
            } else {
                mIpv6Address.clear();
                mIpv6Gateway.clear();
                mIpv6Dns.clear();
            }

            completeSubQuery(generation);
        });

        queryWirelessProperties(devicePath, generation);
    }

    void CNetworkDeviceInspector::queryWirelessProperties(const QString& devicePath, quint64 generation) {
        auto wifiMsg = QDBusMessage::createMethodCall(mServiceName, devicePath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        wifiMsg << QStringLiteral("org.freedesktop.NetworkManager.Device.Wireless");

        auto* wifiWatcher = new QDBusPendingCallWatcher(mBus.asyncCall(wifiMsg), this);
        connect(wifiWatcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (!reply.isValid()) {
                mFrequencyMhz = 0;
                mChannel      = 0;
                mBand.clear();
                mBssid.clear();
                mBitrateMbps = 0;
                completeSubQuery(generation);
                return;
            }

            const QVariantMap props       = reply.value();
            const quint32     bitrateKbps = props.value(QStringLiteral("Bitrate")).toUInt();
            mBitrateMbps                  = static_cast<int>(bitrateKbps / 1000U);

            const QString apPath = props.value(QStringLiteral("ActiveAccessPoint")).value<QDBusObjectPath>().path();
            if (isValidObjectPath(apPath)) {
                ++mPendingQueries;
                queryAccessPoint(apPath, generation);
            } else {
                mFrequencyMhz = 0;
                mChannel      = 0;
                mBand.clear();
                mBssid.clear();
            }

            completeSubQuery(generation);
        });
    }

    void CNetworkDeviceInspector::queryAccessPoint(const QString& apPath, quint64 generation) {
        auto apMsg = QDBusMessage::createMethodCall(mServiceName, apPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        apMsg << QStringLiteral("org.freedesktop.NetworkManager.AccessPoint");

        auto* apWatcher = new QDBusPendingCallWatcher(mBus.asyncCall(apMsg), this);
        connect(apWatcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (reply.isValid()) {
                const QVariantMap props = reply.value();
                mFrequencyMhz           = static_cast<int>(props.value(QStringLiteral("Frequency")).toUInt());
                mChannel                = frequencyToChannel(mFrequencyMhz);
                mBand                   = frequencyToBand(mFrequencyMhz);
                mBssid                  = props.value(QStringLiteral("HwAddress")).toString().trimmed();
            }

            completeSubQuery(generation);
        });
    }

    void CNetworkDeviceInspector::queryIpConfig(const QString& configPath, bool ipv6, quint64 generation) {
        auto ipMsg = QDBusMessage::createMethodCall(mServiceName, configPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        ipMsg << (ipv6 ? QStringLiteral("org.freedesktop.NetworkManager.IP6Config") : QStringLiteral("org.freedesktop.NetworkManager.IP4Config"));

        auto* ipWatcher = new QDBusPendingCallWatcher(mBus.asyncCall(ipMsg), this);
        connect(ipWatcher, &QDBusPendingCallWatcher::finished, this, [this, ipv6, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (reply.isValid()) {
                const QVariantMap props   = reply.value();
                const auto        entries = extractVariantMapList(props.value(QStringLiteral("AddressData")));
                const QString     address = pickPrimaryAddress(entries, ipv6);
                const QString     gateway = props.value(QStringLiteral("Gateway")).toString().trimmed();
                const QStringList dns     = extractDnsServers(props, ipv6);

                if (ipv6) {
                    mIpv6Address = address;
                    mIpv6Gateway = gateway;
                    mIpv6Dns     = dns;
                } else {
                    mIpv4Address = address;
                    mIpv4Gateway = gateway;
                    mIpv4Dns     = dns;
                }
            }

            completeSubQuery(generation);
        });
    }

    void CNetworkDeviceInspector::completeSubQuery(quint64 generation) {
        if (generation != mRefreshGeneration)
            return;

        if (mPendingQueries > 0)
            --mPendingQueries;

        if (mPendingQueries == 0) {
            setRefreshing(false);
            Q_EMIT detailsChanged();
        }
    }

    void CNetworkDeviceInspector::setRefreshing(bool active) {
        if (mRefreshing == active)
            return;
        mRefreshing = active;
        Q_EMIT refreshingChanged();
    }

    void CNetworkDeviceInspector::clearHiddenConnectError() {
        if (mHiddenConnectError.isEmpty())
            return;
        mHiddenConnectError.clear();
        Q_EMIT hiddenConnectStateChanged();
    }

    void CNetworkDeviceInspector::connectHiddenNetwork(const QString& interfaceName, const QString& ssid, const QString& securityMode, const QString& password) {
        if (mConnectingHidden)
            return;

        const QString validationCode = validateHiddenNetworkRequest(interfaceName, ssid, securityMode, password);
        if (!validationCode.isEmpty()) {
            finishHiddenConnect(ssid.trimmed(), validationCode);
            return;
        }

        if (!mBus.isConnected()) {
            finishHiddenConnect(ssid.trimmed(), QStringLiteral("dbusUnavailable"));
            return;
        }

        mConnectingHidden = true;
        mHiddenConnectError.clear();
        Q_EMIT hiddenConnectStateChanged();

        const QString trimmedIface = interfaceName.trimmed();
        const QString trimmedSsid  = ssid.trimmed();
        const auto    cached       = mDevicePaths.find(trimmedIface);
        if (cached != mDevicePaths.end()) {
            activateHiddenOnDevice(trimmedIface, cached.value(), trimmedSsid, securityMode, password);
            return;
        }

        auto message = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.NetworkManager"),
                                                      QStringLiteral("GetDeviceByIpIface"));
        message << trimmedIface;

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(message), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, trimmedIface, trimmedSsid, securityMode, password](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QDBusObjectPath> reply(*callWatcher);
            if (!reply.isValid() || !isValidObjectPath(reply.value().path())) {
                finishHiddenConnect(trimmedSsid, reply.isError() ? reply.error().message() : QStringLiteral("deviceNotFound"));
                return;
            }

            const QString devicePath = reply.value().path();
            mDevicePaths.insert(trimmedIface, devicePath);
            activateHiddenOnDevice(trimmedIface, devicePath, trimmedSsid, securityMode, password);
        });
    }

    void CNetworkDeviceInspector::activateHiddenOnDevice(const QString& interfaceName, const QString& devicePath, const QString& ssid, const QString& securityMode,
                                                         const QString& password) {
        const NmConnectionSettings settings = buildHiddenConnectionSettings(interfaceName, ssid, securityMode, password);

        auto message = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/org/freedesktop/NetworkManager"), QStringLiteral("org.freedesktop.NetworkManager"),
                                                      QStringLiteral("AddAndActivateConnection"));
        message << QVariant::fromValue(settings) << QVariant::fromValue(QDBusObjectPath(devicePath)) << QVariant::fromValue(QDBusObjectPath(QStringLiteral("/")));

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(message), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, interfaceName, ssid](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QDBusObjectPath, QDBusObjectPath> reply(*callWatcher);
            if (!reply.isValid()) {
                mDevicePaths.remove(interfaceName);
                finishHiddenConnect(ssid, reply.error().message().isEmpty() ? QStringLiteral("activationFailed") : reply.error().message());
                return;
            }

            finishHiddenConnect(ssid, {});
        });
    }

    void CNetworkDeviceInspector::finishHiddenConnect(const QString& ssid, const QString& errorMessage) {
        mConnectingHidden   = false;
        mHiddenConnectError = errorMessage;
        Q_EMIT hiddenConnectStateChanged();

        if (errorMessage.isEmpty())
            Q_EMIT hiddenNetworkConnected(ssid);
        else
            Q_EMIT hiddenNetworkFailed(ssid, errorMessage);
    }

} // namespace vast
