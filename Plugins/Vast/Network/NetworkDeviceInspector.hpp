#pragma once

#include "VpnTypes.hpp"

#include <qdbusconnection.h>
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

    // Async NetworkManager D-Bus inspector for live wireless/IP details and
    // hidden Wi-Fi network onboarding. Exposed as a QML singleton owned by the
    // QML engine; all QDBusPendingCallWatchers are parented to this object and
    // released via deleteLater().
    class CNetworkDeviceInspector final : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(NetworkDeviceInspector)
        QML_SINGLETON

        Q_PROPERTY(QString interfaceName READ interfaceName NOTIFY detailsChanged)
        Q_PROPERTY(QString ipv4Address READ ipv4Address NOTIFY detailsChanged)
        Q_PROPERTY(QString ipv4Gateway READ ipv4Gateway NOTIFY detailsChanged)
        Q_PROPERTY(QStringList ipv4Dns READ ipv4Dns NOTIFY detailsChanged)
        Q_PROPERTY(QString ipv6Address READ ipv6Address NOTIFY detailsChanged)
        Q_PROPERTY(QString ipv6Gateway READ ipv6Gateway NOTIFY detailsChanged)
        Q_PROPERTY(QStringList ipv6Dns READ ipv6Dns NOTIFY detailsChanged)
        Q_PROPERTY(int frequencyMhz READ frequencyMhz NOTIFY detailsChanged)
        Q_PROPERTY(int channel READ channel NOTIFY detailsChanged)
        Q_PROPERTY(QString band READ band NOTIFY detailsChanged)
        Q_PROPERTY(QString bssid READ bssid NOTIFY detailsChanged)
        Q_PROPERTY(int bitrateMbps READ bitrateMbps NOTIFY detailsChanged)
        Q_PROPERTY(bool refreshing READ refreshing NOTIFY refreshingChanged)
        Q_PROPERTY(bool connectingHidden READ connectingHidden NOTIFY hiddenConnectStateChanged)
        Q_PROPERTY(QString hiddenConnectError READ hiddenConnectError NOTIFY hiddenConnectStateChanged)

      public:
        explicit CNetworkDeviceInspector(QObject* parent = nullptr, QDBusConnection bus = QDBusConnection::systemBus(),
                                         QString serviceName = QStringLiteral("org.freedesktop.NetworkManager"));
        ~CNetworkDeviceInspector() override                                            = default;
        CNetworkDeviceInspector(const CNetworkDeviceInspector&)                        = delete;
        CNetworkDeviceInspector& operator=(const CNetworkDeviceInspector&)             = delete;
        CNetworkDeviceInspector(CNetworkDeviceInspector&&)                             = delete;
        CNetworkDeviceInspector&                  operator=(CNetworkDeviceInspector&&) = delete;

        [[nodiscard]] QString                     interfaceName() const;
        [[nodiscard]] QString                     ipv4Address() const;
        [[nodiscard]] QString                     ipv4Gateway() const;
        [[nodiscard]] QStringList                 ipv4Dns() const;
        [[nodiscard]] QString                     ipv6Address() const;
        [[nodiscard]] QString                     ipv6Gateway() const;
        [[nodiscard]] QStringList                 ipv6Dns() const;
        [[nodiscard]] int                         frequencyMhz() const;
        [[nodiscard]] int                         channel() const;
        [[nodiscard]] QString                     band() const;
        [[nodiscard]] QString                     bssid() const;
        [[nodiscard]] int                         bitrateMbps() const;
        [[nodiscard]] bool                        refreshing() const;
        [[nodiscard]] bool                        connectingHidden() const;
        [[nodiscard]] QString                     hiddenConnectError() const;

        Q_INVOKABLE void                          refresh(const QString& interfaceName);
        Q_INVOKABLE void                          clear();
        Q_INVOKABLE void                          connectHiddenNetwork(const QString& interfaceName, const QString& ssid, const QString& securityMode, const QString& password);
        Q_INVOKABLE void                          clearHiddenConnectError();

        [[nodiscard]] Q_INVOKABLE static QString  frequencyToBand(int frequencyMhz);
        [[nodiscard]] Q_INVOKABLE static int      frequencyToChannel(int frequencyMhz);
        [[nodiscard]] Q_INVOKABLE static QString  validateHiddenNetworkRequest(const QString& interfaceName, const QString& ssid, const QString& securityMode,
                                                                               const QString& password);
        [[nodiscard]] static NmConnectionSettings buildHiddenConnectionSettings(const QString& interfaceName, const QString& ssid, const QString& securityMode,
                                                                                const QString& password);

      Q_SIGNALS:
        void detailsChanged();
        void refreshingChanged();
        void hiddenConnectStateChanged();
        void hiddenNetworkConnected(const QString& ssid);
        void hiddenNetworkFailed(const QString& ssid, const QString& errorMessage);

      private:
        void            resolveDeviceForRefresh(const QString& interfaceName, quint64 generation);
        void            queryDeviceProperties(const QString& interfaceName, const QString& devicePath, quint64 generation);
        void            queryWirelessProperties(const QString& devicePath, quint64 generation);
        void            queryAccessPoint(const QString& apPath, quint64 generation);
        void            queryIpConfig(const QString& configPath, bool ipv6, quint64 generation);
        void            completeSubQuery(quint64 generation);
        void            setRefreshing(bool active);
        void            activateHiddenOnDevice(const QString& interfaceName, const QString& devicePath, const QString& ssid, const QString& securityMode, const QString& password);
        void            finishHiddenConnect(const QString& ssid, const QString& errorMessage);

        QDBusConnection mBus;
        QString         mServiceName;
        QHash<QString, QString> mDevicePaths;

        QString                 mInterfaceName;
        QString                 mIpv4Address;
        QString                 mIpv4Gateway;
        QStringList             mIpv4Dns;
        QString                 mIpv6Address;
        QString                 mIpv6Gateway;
        QStringList             mIpv6Dns;
        int                     mFrequencyMhz{0};
        int                     mChannel{0};
        QString                 mBand;
        QString                 mBssid;
        int                     mBitrateMbps{0};

        quint64                 mRefreshGeneration{0};
        int                     mPendingQueries{0};
        bool                    mRefreshing{false};
        bool                    mConnectingHidden{false};
        QString                 mHiddenConnectError;
    };

} // namespace vast
