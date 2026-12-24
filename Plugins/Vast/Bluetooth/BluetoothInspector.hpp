#pragma once

#include <qdbusconnection.h>
#include <qdbusextratypes.h>
#include <qdbusmessage.h>
#include <qhash.h>
#include <qmap.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <qvariant.h>

namespace vast {

    using BluezInterfaceMap   = QMap<QString, QVariantMap>;
    using BluezManagedObjects = QMap<QDBusObjectPath, BluezInterfaceMap>;

    // Async BlueZ D-Bus inspector and action dispatcher for live adapter
    // details (MAC address, editable alias), per-device metadata (RSSI,
    // supported profiles), and async Connect/Disconnect/Pair calls with
    // human-readable error reporting.
    // Exposed as a QML singleton owned by the QML engine; all
    // QDBusPendingCallWatchers are parented to this object and cleaned up via
    // deleteLater().
    class CBluetoothInspector final : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(BluetoothInspector)
        QML_SINGLETON

        Q_PROPERTY(QString adapterPath READ adapterPath NOTIFY adapterDetailsChanged)
        Q_PROPERTY(QString adapterAddress READ adapterAddress NOTIFY adapterDetailsChanged)
        Q_PROPERTY(QString adapterAddressType READ adapterAddressType NOTIFY adapterDetailsChanged)
        Q_PROPERTY(QString adapterAlias READ adapterAlias NOTIFY adapterDetailsChanged)
        Q_PROPERTY(QString adapterSystemName READ adapterSystemName NOTIFY adapterDetailsChanged)
        Q_PROPERTY(QString adapterModalias READ adapterModalias NOTIFY adapterDetailsChanged)
        Q_PROPERTY(bool refreshing READ refreshing NOTIFY refreshingChanged)
        Q_PROPERTY(QVariantMap busyActions READ busyActions NOTIFY busyActionsChanged)
        Q_PROPERTY(int deviceDetailsRevision READ deviceDetailsRevision NOTIFY deviceDetailsChanged)

      public:
        explicit CBluetoothInspector(QObject* parent = nullptr, QDBusConnection bus = QDBusConnection::systemBus(), QString serviceName = QStringLiteral("org.bluez"));
        ~CBluetoothInspector() override                                           = default;
        CBluetoothInspector(const CBluetoothInspector&)                           = delete;
        CBluetoothInspector& operator=(const CBluetoothInspector&)                = delete;
        CBluetoothInspector(CBluetoothInspector&&)                                = delete;
        CBluetoothInspector&                     operator=(CBluetoothInspector&&) = delete;

        [[nodiscard]] QString                    adapterPath() const;
        [[nodiscard]] QString                    adapterAddress() const;
        [[nodiscard]] QString                    adapterAddressType() const;
        [[nodiscard]] QString                    adapterAlias() const;
        [[nodiscard]] QString                    adapterSystemName() const;
        [[nodiscard]] QString                    adapterModalias() const;
        [[nodiscard]] bool                       refreshing() const;
        [[nodiscard]] QVariantMap                busyActions() const;
        [[nodiscard]] int                        deviceDetailsRevision() const;

        Q_INVOKABLE void                         refreshAdapter(const QString& adapterPath);
        Q_INVOKABLE void                         refreshDevice(const QString& devicePath);
        Q_INVOKABLE void                         clearAdapter();
        Q_INVOKABLE void                         setAdapterAlias(const QString& adapterPath, const QString& alias);

        Q_INVOKABLE void                         connectDevice(const QString& devicePath);
        Q_INVOKABLE void                         disconnectDevice(const QString& devicePath);
        Q_INVOKABLE void                         pairDevice(const QString& devicePath, bool autoConnect = true);
        Q_INVOKABLE void                         cancelPair(const QString& devicePath);

        [[nodiscard]] Q_INVOKABLE QVariantMap    deviceDetails(const QString& devicePath) const;
        [[nodiscard]] Q_INVOKABLE int            deviceRssi(const QString& devicePath) const;
        [[nodiscard]] Q_INVOKABLE bool           hasDeviceRssi(const QString& devicePath) const;
        [[nodiscard]] Q_INVOKABLE QStringList    deviceProfiles(const QString& devicePath) const;
        [[nodiscard]] Q_INVOKABLE QString        busyAction(const QString& devicePath) const;

        [[nodiscard]] Q_INVOKABLE static QString profileNameForUuid(const QString& uuid);
        [[nodiscard]] Q_INVOKABLE static QString formatBluezError(const QString& errorName, const QString& errorMessage);

      Q_SIGNALS:
        void adapterDetailsChanged();
        void deviceDetailsChanged();
        void refreshingChanged();
        void busyActionsChanged();
        void adapterAliasUpdated(const QString& adapterPath, const QString& alias);
        void actionSucceeded(const QString& devicePath, const QString& action);
        void actionFailed(const QString& devicePath, const QString& action, const QString& errorMessage);

      private Q_SLOTS:
        void onPropertiesChanged(const QDBusMessage& message);
        void onInterfacesRemoved(const QDBusObjectPath& objectPath, const QStringList& interfaces);

      private:
        struct SDeviceDetails {
            bool        mHasRssi{false};
            int         mRssi{0};
            QStringList mUuids;
            QStringList mProfiles;
            QString     mAddressType;
            QString     mModalias;
            bool        mLegacyPairing{false};
        };

        void                           queryAdapterProperties(const QString& adapterPath, quint64 generation);
        void                           queryManagedDevices(const QString& adapterPath, quint64 generation);
        void                           applyAdapterProps(const QVariantMap& props);
        bool                           applyDeviceProps(const QString& devicePath, const QVariantMap& props, const QStringList& invalidated = {});
        void                           completeSubQuery(quint64 generation);
        void                           setRefreshing(bool active);
        void                           setBusyAction(const QString& devicePath, const QString& action);
        void                           clearBusyAction(const QString& devicePath);
        void                           invokeDeviceMethod(const QString& devicePath, const QString& method, const QString& actionName, bool chainConnectOnSuccess = false);

        QDBusConnection                mBus;
        QString                        mServiceName;

        QString                        mAdapterPath;
        QString                        mAdapterAddress;
        QString                        mAdapterAddressType;
        QString                        mAdapterAlias;
        QString                        mAdapterSystemName;
        QString                        mAdapterModalias;

        QHash<QString, SDeviceDetails> mDeviceDetails;
        QHash<QString, QString>        mBusyActions;

        quint64                        mRefreshGeneration{0};
        int                            mPendingQueries{0};
        int                            mDeviceDetailsRevision{0};
        bool                           mRefreshing{false};
    };

} // namespace vast

Q_DECLARE_METATYPE(vast::BluezInterfaceMap)
Q_DECLARE_METATYPE(vast::BluezManagedObjects)
