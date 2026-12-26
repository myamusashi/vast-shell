#include "BluetoothInspector.hpp"

#include <qdbusargument.h>
#include <qdbusmetatype.h>
#include <qdbuspendingcall.h>
#include <qdbuspendingreply.h>
#include <qmetatype.h>

#include <mutex>
#include <utility>

namespace vast {

    namespace {

        void ensureBluezMetaTypesRegistered() {
            static std::once_flag onceFlag;
            std::call_once(onceFlag, []() {
                qDBusRegisterMetaType<BluezInterfaceMap>();
                qDBusRegisterMetaType<BluezManagedObjects>();
            });
        }

        [[nodiscard]] bool isValidObjectPath(const QString& path) {
            return !path.isEmpty() && path != QStringLiteral("/") && path.startsWith(QLatin1Char('/'));
        }

        [[nodiscard]] QVariantMap unpackVariantMap(const QVariant& value) {
            if (!value.isValid() || value.isNull())
                return {};
            if (value.canConvert<QDBusArgument>()) {
                QVariantMap map;
                const auto  arg = value.value<QDBusArgument>();
                arg >> map;
                return map;
            }
            return value.toMap();
        }

        [[nodiscard]] QStringList buildProfilesList(const QStringList& uuids) {
            QStringList profiles;
            profiles.reserve(uuids.size());
            for (const QString& uuid : uuids) {
                const QString name = CBluetoothInspector::profileNameForUuid(uuid);
                if (!name.isEmpty() && !profiles.contains(name))
                    profiles.append(name);
            }
            return profiles;
        }

        [[nodiscard]] QString normalizedShortUuid(const QString& uuid) {
            QString lower = uuid.trimmed().toLower();
            if (lower.size() == 36 && lower.endsWith(QLatin1StringView("-0000-1000-8000-00805f9b34fb")) && lower.startsWith(QLatin1StringView("0000")))
                return lower.mid(4, 4);
            if (lower.size() == 4)
                return lower;
            return {};
        }

    } // namespace

    CBluetoothInspector::CBluetoothInspector(QObject* parent, QDBusConnection bus, QString serviceName) :
        QObject(parent), mBus(std::move(bus)), mServiceName(std::move(serviceName)) {
        ensureBluezMetaTypesRegistered();

        if (mBus.isConnected()) {
            mBus.connect(mServiceName, QString(), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"), this,
                         SLOT(onPropertiesChanged(QDBusMessage)));
            mBus.connect(mServiceName, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("InterfacesRemoved"), this,
                         SLOT(onInterfacesRemoved(QDBusObjectPath, QStringList)));
        }
    }

    QString CBluetoothInspector::adapterPath() const {
        return mAdapterPath;
    }

    QString CBluetoothInspector::adapterAddress() const {
        return mAdapterAddress;
    }

    QString CBluetoothInspector::adapterAddressType() const {
        return mAdapterAddressType;
    }

    QString CBluetoothInspector::adapterAlias() const {
        return mAdapterAlias;
    }

    QString CBluetoothInspector::adapterSystemName() const {
        return mAdapterSystemName;
    }

    QString CBluetoothInspector::adapterModalias() const {
        return mAdapterModalias;
    }

    bool CBluetoothInspector::refreshing() const {
        return mRefreshing;
    }

    QVariantMap CBluetoothInspector::busyActions() const {
        QVariantMap map;
        for (auto it = mBusyActions.cbegin(); it != mBusyActions.cend(); ++it)
            map.insert(it.key(), it.value());
        return map;
    }

    int CBluetoothInspector::deviceDetailsRevision() const {
        return mDeviceDetailsRevision;
    }

    QString CBluetoothInspector::profileNameForUuid(const QString& uuid) {
        const QString shortId = normalizedShortUuid(uuid);
        if (shortId.isEmpty())
            return {};

        if (shortId == QLatin1StringView("110b"))
            return QStringLiteral("Audio Sink (A2DP)");
        if (shortId == QLatin1StringView("110a"))
            return QStringLiteral("Audio Source (A2DP)");
        if (shortId == QLatin1StringView("110d"))
            return QStringLiteral("Advanced Audio");
        if (shortId == QLatin1StringView("111e") || shortId == QLatin1StringView("111f"))
            return QStringLiteral("Handsfree (HFP)");
        if (shortId == QLatin1StringView("1108") || shortId == QLatin1StringView("1112") || shortId == QLatin1StringView("1131"))
            return QStringLiteral("Headset (HSP)");
        if (shortId == QLatin1StringView("110c") || shortId == QLatin1StringView("110e") || shortId == QLatin1StringView("110f"))
            return QStringLiteral("Media Control (AVRCP)");
        if (shortId == QLatin1StringView("1124") || shortId == QLatin1StringView("1812"))
            return QStringLiteral("Input Device (HID)");
        if (shortId == QLatin1StringView("180f"))
            return QStringLiteral("Battery Service");
        if (shortId == QLatin1StringView("1105"))
            return QStringLiteral("File Transfer (OBEX Push)");
        if (shortId == QLatin1StringView("1106"))
            return QStringLiteral("File Transfer (OBEX FTP)");
        if (shortId == QLatin1StringView("112f") || shortId == QLatin1StringView("112e"))
            return QStringLiteral("Phonebook Access (PBAP)");
        if (shortId == QLatin1StringView("1132") || shortId == QLatin1StringView("1133"))
            return QStringLiteral("Message Access (MAP)");
        if (shortId == QLatin1StringView("1101"))
            return QStringLiteral("Serial Port (SPP)");
        if (shortId == QLatin1StringView("1115") || shortId == QLatin1StringView("1116") || shortId == QLatin1StringView("1117"))
            return QStringLiteral("Network (PAN)");
        if (shortId == QLatin1StringView("184e") || shortId == QLatin1StringView("184f") || shortId == QLatin1StringView("1850") || shortId == QLatin1StringView("1853"))
            return QStringLiteral("LE Audio");
        if (shortId == QLatin1StringView("180a"))
            return QStringLiteral("Device Information");
        if (shortId == QLatin1StringView("180d"))
            return QStringLiteral("Heart Rate");
        return {};
    }

    QString CBluetoothInspector::formatBluezError(const QString& errorName, const QString& errorMessage) {
        const QString nameLower = errorName.trimmed().toLower();
        const QString msgLower  = errorMessage.trimmed().toLower();

        if (msgLower.contains(QLatin1StringView("page-timeout")) || msgLower.contains(QLatin1StringView("host is down")) ||
            msgLower.contains(QLatin1StringView("le-connection-abort-by-local")))
            return QStringLiteral("Device did not respond. Make sure it is powered on and in range.");
        if (msgLower.contains(QLatin1StringView("profile-unavailable")))
            return QStringLiteral("No compatible Bluetooth profile is available (check PipeWire/audio service).");
        if (msgLower.contains(QLatin1StringView("connection-refused")) || msgLower.contains(QLatin1StringView("refused")))
            return QStringLiteral("Connection refused by the device.");
        if (msgLower.contains(QLatin1StringView("connection-canceled")) || nameLower == QLatin1StringView("org.bluez.error.authenticationcanceled"))
            return QStringLiteral("Operation was cancelled.");
        if (nameLower == QLatin1StringView("org.bluez.error.authenticationfailed"))
            return QStringLiteral("Authentication failed. Verify the passkey or PIN and try again.");
        if (nameLower == QLatin1StringView("org.bluez.error.authenticationrejected"))
            return QStringLiteral("Pairing was rejected.");
        if (nameLower == QLatin1StringView("org.bluez.error.authenticationtimeout"))
            return QStringLiteral("Pairing timed out.");
        if (nameLower == QLatin1StringView("org.bluez.error.notready"))
            return QStringLiteral("Bluetooth adapter is not ready or powered off.");
        if (nameLower == QLatin1StringView("org.bluez.error.inprogress"))
            return QStringLiteral("Another Bluetooth operation is already in progress.");
        if (nameLower == QLatin1StringView("org.bluez.error.alreadyconnected"))
            return QStringLiteral("Device is already connected.");
        if (nameLower == QLatin1StringView("org.bluez.error.alreadyexists"))
            return QStringLiteral("Device is already paired.");
        if (nameLower == QLatin1StringView("org.bluez.error.notconnected"))
            return QStringLiteral("Device is not connected.");
        if (nameLower == QLatin1StringView("org.bluez.error.connectionattemptfailed"))
            return QStringLiteral("Connection attempt failed. Put the device in range or pairing mode and retry.");
        if (nameLower == QLatin1StringView("org.bluez.error.doesnotexist"))
            return QStringLiteral("Bluetooth device is no longer available.");
        if (nameLower == QLatin1StringView("org.freedesktop.dbus.error.serviceunknown") || nameLower == QLatin1StringView("org.freedesktop.dbus.error.namehasnoowner"))
            return QStringLiteral("BlueZ service is unavailable.");

        QString trimmedMsg = errorMessage.trimmed();
        if (!trimmedMsg.isEmpty())
            return trimmedMsg;
        if (!errorName.trimmed().isEmpty())
            return errorName.trimmed();
        return QStringLiteral("Bluetooth request failed.");
    }

    void CBluetoothInspector::clearAdapter() {
        ++mRefreshGeneration;
        mPendingQueries = 0;
        setRefreshing(false);

        const bool hadValues = !mAdapterPath.isEmpty() || !mAdapterAddress.isEmpty() || !mAdapterAddressType.isEmpty() || !mAdapterAlias.isEmpty() ||
            !mAdapterSystemName.isEmpty() || !mAdapterModalias.isEmpty();

        mAdapterPath.clear();
        mAdapterAddress.clear();
        mAdapterAddressType.clear();
        mAdapterAlias.clear();
        mAdapterSystemName.clear();
        mAdapterModalias.clear();

        if (hadValues)
            Q_EMIT adapterDetailsChanged();
    }

    void CBluetoothInspector::refreshAdapter(const QString& adapterPath) {
        const QString trimmed = adapterPath.trimmed();
        if (!isValidObjectPath(trimmed) || !mBus.isConnected()) {
            clearAdapter();
            return;
        }

        ++mRefreshGeneration;
        const quint64 generation = mRefreshGeneration;
        if (mAdapterPath != trimmed) {
            mAdapterPath = trimmed;
            mAdapterAddress.clear();
            mAdapterAddressType.clear();
            mAdapterAlias.clear();
            mAdapterSystemName.clear();
            mAdapterModalias.clear();
            Q_EMIT adapterDetailsChanged();
        }

        mPendingQueries = 2;
        setRefreshing(true);
        queryAdapterProperties(trimmed, generation);
        queryManagedDevices(trimmed, generation);
    }

    void CBluetoothInspector::refreshDevice(const QString& devicePath) {
        const QString trimmed = devicePath.trimmed();
        if (!isValidObjectPath(trimmed) || !mBus.isConnected())
            return;

        auto msg = QDBusMessage::createMethodCall(mServiceName, trimmed, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        msg << QStringLiteral("org.bluez.Device1");
        msg.setAutoStartService(false);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, trimmed](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (!reply.isValid())
                return;
            if (applyDeviceProps(trimmed, reply.value())) {
                ++mDeviceDetailsRevision;
                Q_EMIT deviceDetailsChanged();
            }
        });
    }

    void CBluetoothInspector::setAdapterAlias(const QString& adapterPath, const QString& alias) {
        const QString trimmedPath = adapterPath.trimmed();
        if (!isValidObjectPath(trimmedPath) || !mBus.isConnected()) {
            Q_EMIT actionFailed(trimmedPath, QStringLiteral("setAlias"), QStringLiteral("Bluetooth adapter is unavailable."));
            return;
        }

        const QString trimmedAlias = alias.trimmed();
        auto          msg          = QDBusMessage::createMethodCall(mServiceName, trimmedPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Set"));
        msg << QStringLiteral("org.bluez.Adapter1") << QStringLiteral("Alias") << QVariant::fromValue(QDBusVariant(trimmedAlias));
        msg.setAutoStartService(false);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, trimmedPath, trimmedAlias](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            const QDBusPendingReply<> reply(*callWatcher);
            if (reply.isError()) {
                Q_EMIT actionFailed(trimmedPath, QStringLiteral("setAlias"), formatBluezError(reply.error().name(), reply.error().message()));
                return;
            }
            if (trimmedPath == mAdapterPath) {
                const QString effective = trimmedAlias.isEmpty() ? mAdapterSystemName : trimmedAlias;
                if (mAdapterAlias != effective) {
                    mAdapterAlias = effective;
                    Q_EMIT adapterDetailsChanged();
                }
            }
            Q_EMIT adapterAliasUpdated(trimmedPath, trimmedAlias);
        });
    }

    void CBluetoothInspector::connectDevice(const QString& devicePath) {
        invokeDeviceMethod(devicePath, QStringLiteral("Connect"), QStringLiteral("connecting"));
    }

    void CBluetoothInspector::disconnectDevice(const QString& devicePath) {
        invokeDeviceMethod(devicePath, QStringLiteral("Disconnect"), QStringLiteral("disconnecting"));
    }

    void CBluetoothInspector::pairDevice(const QString& devicePath, bool autoConnect) {
        invokeDeviceMethod(devicePath, QStringLiteral("Pair"), QStringLiteral("pairing"), autoConnect);
    }

    void CBluetoothInspector::cancelPair(const QString& devicePath) {
        const QString trimmed = devicePath.trimmed();
        if (!isValidObjectPath(trimmed) || !mBus.isConnected())
            return;

        auto msg = QDBusMessage::createMethodCall(mServiceName, trimmed, QStringLiteral("org.bluez.Device1"), QStringLiteral("CancelPairing"));
        msg.setAutoStartService(false);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, trimmed](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (mBusyActions.value(trimmed) == QLatin1StringView("pairing"))
                clearBusyAction(trimmed);
        });
    }

    QVariantMap CBluetoothInspector::deviceDetails(const QString& devicePath) const {
        const auto it = mDeviceDetails.constFind(devicePath);
        if (it == mDeviceDetails.cend()) {
            return QVariantMap{
                {QStringLiteral("hasRssi"), false},         {QStringLiteral("rssi"), 0},
                {QStringLiteral("uuids"), QStringList{}},   {QStringLiteral("profiles"), QStringList{}},
                {QStringLiteral("addressType"), QString{}}, {QStringLiteral("modalias"), QString{}},
                {QStringLiteral("legacyPairing"), false},
            };
        }
        const SDeviceDetails& d = it.value();
        return QVariantMap{
            {QStringLiteral("hasRssi"), d.mHasRssi},
            {QStringLiteral("rssi"), d.mRssi},
            {QStringLiteral("uuids"), d.mUuids},
            {QStringLiteral("profiles"), d.mProfiles},
            {QStringLiteral("addressType"), d.mAddressType},
            {QStringLiteral("modalias"), d.mModalias},
            {QStringLiteral("legacyPairing"), d.mLegacyPairing},
        };
    }

    int CBluetoothInspector::deviceRssi(const QString& devicePath) const {
        const auto it = mDeviceDetails.constFind(devicePath);
        return (it != mDeviceDetails.cend() && it.value().mHasRssi) ? it.value().mRssi : 0;
    }

    bool CBluetoothInspector::hasDeviceRssi(const QString& devicePath) const {
        const auto it = mDeviceDetails.constFind(devicePath);
        return it != mDeviceDetails.cend() && it.value().mHasRssi;
    }

    QStringList CBluetoothInspector::deviceProfiles(const QString& devicePath) const {
        const auto it = mDeviceDetails.constFind(devicePath);
        return it != mDeviceDetails.cend() ? it.value().mProfiles : QStringList{};
    }

    QString CBluetoothInspector::busyAction(const QString& devicePath) const {
        return mBusyActions.value(devicePath);
    }

    void CBluetoothInspector::onPropertiesChanged(const QDBusMessage& message) {
        const QList<QVariant> args = message.arguments();
        if (args.size() < 2)
            return;

        const QString     interface   = args.at(0).toString();
        const QVariantMap changed     = unpackVariantMap(args.at(1));
        const QStringList invalidated = args.size() >= 3 ? args.at(2).toStringList() : QStringList{};
        const QString     path        = message.path();

        if (interface == QLatin1StringView("org.bluez.Adapter1") && path == mAdapterPath) {
            applyAdapterProps(changed);
            Q_EMIT adapterDetailsChanged();
            return;
        }

        if (interface == QLatin1StringView("org.bluez.Device1")) {
            if (applyDeviceProps(path, changed, invalidated)) {
                ++mDeviceDetailsRevision;
                Q_EMIT deviceDetailsChanged();
            }
        }
    }

    void CBluetoothInspector::onInterfacesRemoved(const QDBusObjectPath& objectPath, const QStringList& interfaces) {
        if (!interfaces.contains(QStringLiteral("org.bluez.Device1")))
            return;

        const QString path = objectPath.path();
        clearBusyAction(path);
        if (mDeviceDetails.remove(path) > 0) {
            ++mDeviceDetailsRevision;
            Q_EMIT deviceDetailsChanged();
        }
    }

    void CBluetoothInspector::queryAdapterProperties(const QString& adapterPath, quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, adapterPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
        msg << QStringLiteral("org.bluez.Adapter1");
        msg.setAutoStartService(false);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<QVariantMap> reply(*callWatcher);
            if (reply.isValid())
                applyAdapterProps(reply.value());

            completeSubQuery(generation);
        });
    }

    void CBluetoothInspector::queryManagedDevices(const QString& adapterPath, quint64 generation) {
        auto msg = QDBusMessage::createMethodCall(mServiceName, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("GetManagedObjects"));
        msg.setAutoStartService(false);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, adapterPath, generation](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            if (generation != mRefreshGeneration)
                return;

            const QDBusPendingReply<BluezManagedObjects> reply(*callWatcher);
            if (reply.isValid()) {
                bool          anyChanged = false;
                const QString prefix     = adapterPath + QLatin1Char('/');
                const auto&   objects    = reply.value();
                for (auto it = objects.cbegin(); it != objects.cend(); ++it) {
                    const QString objPath = it.key().path();
                    if (!objPath.startsWith(prefix))
                        continue;
                    const auto devIt = it.value().constFind(QStringLiteral("org.bluez.Device1"));
                    if (devIt != it.value().cend()) {
                        if (applyDeviceProps(objPath, devIt.value()))
                            anyChanged = true;
                    }
                }
                if (anyChanged) {
                    ++mDeviceDetailsRevision;
                    Q_EMIT deviceDetailsChanged();
                }
            }

            completeSubQuery(generation);
        });
    }

    void CBluetoothInspector::applyAdapterProps(const QVariantMap& props) {
        if (props.contains(QStringLiteral("Address")))
            mAdapterAddress = props.value(QStringLiteral("Address")).toString().trimmed();
        if (props.contains(QStringLiteral("AddressType")))
            mAdapterAddressType = props.value(QStringLiteral("AddressType")).toString().trimmed();
        if (props.contains(QStringLiteral("Alias")))
            mAdapterAlias = props.value(QStringLiteral("Alias")).toString().trimmed();
        if (props.contains(QStringLiteral("Name")))
            mAdapterSystemName = props.value(QStringLiteral("Name")).toString().trimmed();
        if (props.contains(QStringLiteral("Modalias")))
            mAdapterModalias = props.value(QStringLiteral("Modalias")).toString().trimmed();
    }

    bool CBluetoothInspector::applyDeviceProps(const QString& devicePath, const QVariantMap& props, const QStringList& invalidated) {
        SDeviceDetails& details = mDeviceDetails[devicePath];
        bool            changed = false;

        if (invalidated.contains(QStringLiteral("RSSI"))) {
            if (details.mHasRssi) {
                details.mHasRssi = false;
                details.mRssi    = 0;
                changed          = true;
            }
        }
        if (props.contains(QStringLiteral("RSSI"))) {
            const int rssi = props.value(QStringLiteral("RSSI")).toInt();
            if (!details.mHasRssi || details.mRssi != rssi) {
                details.mHasRssi = true;
                details.mRssi    = rssi;
                changed          = true;
            }
        }
        if (props.contains(QStringLiteral("UUIDs"))) {
            const QStringList uuids = props.value(QStringLiteral("UUIDs")).toStringList();
            if (details.mUuids != uuids) {
                details.mUuids    = uuids;
                details.mProfiles = buildProfilesList(uuids);
                changed           = true;
            }
        }
        if (props.contains(QStringLiteral("AddressType"))) {
            const QString addressType = props.value(QStringLiteral("AddressType")).toString().trimmed();
            if (details.mAddressType != addressType) {
                details.mAddressType = addressType;
                changed              = true;
            }
        }
        if (props.contains(QStringLiteral("Modalias"))) {
            const QString modalias = props.value(QStringLiteral("Modalias")).toString().trimmed();
            if (details.mModalias != modalias) {
                details.mModalias = modalias;
                changed           = true;
            }
        }
        if (props.contains(QStringLiteral("LegacyPairing"))) {
            const bool legacy = props.value(QStringLiteral("LegacyPairing")).toBool();
            if (details.mLegacyPairing != legacy) {
                details.mLegacyPairing = legacy;
                changed                = true;
            }
        }

        return changed;
    }

    void CBluetoothInspector::completeSubQuery(quint64 generation) {
        if (generation != mRefreshGeneration)
            return;

        if (mPendingQueries > 0)
            --mPendingQueries;

        if (mPendingQueries == 0) {
            setRefreshing(false);
            Q_EMIT adapterDetailsChanged();
        }
    }

    void CBluetoothInspector::setRefreshing(bool active) {
        if (mRefreshing == active)
            return;
        mRefreshing = active;
        Q_EMIT refreshingChanged();
    }

    void CBluetoothInspector::setBusyAction(const QString& devicePath, const QString& action) {
        if (mBusyActions.value(devicePath) == action)
            return;
        mBusyActions.insert(devicePath, action);
        Q_EMIT busyActionsChanged();
    }

    void CBluetoothInspector::clearBusyAction(const QString& devicePath) {
        if (mBusyActions.remove(devicePath) > 0)
            Q_EMIT busyActionsChanged();
    }

    void CBluetoothInspector::invokeDeviceMethod(const QString& devicePath, const QString& method, const QString& actionName, bool chainConnectOnSuccess) {
        const QString trimmed = devicePath.trimmed();
        if (!isValidObjectPath(trimmed) || !mBus.isConnected()) {
            Q_EMIT actionFailed(trimmed, actionName, QStringLiteral("Bluetooth device or D-Bus service is unavailable."));
            return;
        }
        if (mBusyActions.contains(trimmed))
            return;

        setBusyAction(trimmed, actionName);

        auto msg = QDBusMessage::createMethodCall(mServiceName, trimmed, QStringLiteral("org.bluez.Device1"), method);
        msg.setAutoStartService(false);

        auto* watcher = new QDBusPendingCallWatcher(mBus.asyncCall(msg), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, trimmed, actionName, chainConnectOnSuccess](QDBusPendingCallWatcher* callWatcher) {
            callWatcher->deleteLater();
            clearBusyAction(trimmed);

            const QDBusPendingReply<> reply(*callWatcher);
            if (reply.isError()) {
                // Pairing cancelled by user should not raise a loud error toast.
                const QString errName = reply.error().name();
                if (actionName == QLatin1StringView("pairing") && errName == QLatin1StringView("org.bluez.Error.AuthenticationCanceled"))
                    return;
                Q_EMIT actionFailed(trimmed, actionName, formatBluezError(errName, reply.error().message()));
                return;
            }

            Q_EMIT actionSucceeded(trimmed, actionName);
            refreshDevice(trimmed);

            if (chainConnectOnSuccess)
                connectDevice(trimmed);
        });
    }

} // namespace vast
