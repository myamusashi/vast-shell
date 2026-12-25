#pragma once

#include "VpnTypes.hpp"

#include <qdbusconnection.h>
#include <qhash.h>
#include <qlist.h>
#include <qobject.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtypes.h>
#include <qvariant.h>

class QTimer;

namespace vast {

    // Async NetworkManager D-Bus backend for native WireGuard and plugin VPN profiles
    // (OpenVPN, OpenConnect, strongSwan, L2TP, VPNC, etc.).
    // QObject-derived; owned by CVpnManager via Qt parent-child hierarchy.
    class CNmVpnBackend final : public QObject {
        Q_OBJECT

      public:
        explicit CNmVpnBackend(QObject* parent = nullptr, QDBusConnection bus = QDBusConnection::systemBus(),
                               QString serviceName = QStringLiteral("org.freedesktop.NetworkManager"));
        ~CNmVpnBackend() override                                               = default;
        CNmVpnBackend(const CNmVpnBackend&)                                     = delete;
        CNmVpnBackend& operator=(const CNmVpnBackend&)                          = delete;
        CNmVpnBackend(CNmVpnBackend&&)                                          = delete;
        CNmVpnBackend&                               operator=(CNmVpnBackend&&) = delete;

        [[nodiscard]] bool                           available() const noexcept;
        [[nodiscard]] bool                           refreshing() const noexcept;
        [[nodiscard]] const QList<SVpnProfile>&      profiles() const noexcept;
        [[nodiscard]] const QList<SNmVpnPluginInfo>& installedPlugins() const noexcept;

        [[nodiscard]] static bool                    isEphemeralConnectionFlags(quint32 flags) noexcept;
        [[nodiscard]] static QList<SNmVpnPluginInfo> scanInstalledPlugins(const QStringList& searchDirs = {});

        void                                         refresh();
        void                                         activate(const QString& profileId, const QString& settingsPath);
        void                                         deactivate(const QString& profileId, const QString& activePath);
        void                                         setAutoconnect(const QString& profileId, const QString& settingsPath, bool enabled);
        void                                         addConnection(const NmConnectionSettings& settings, const QString& displayName);
        void                                         updateConnection(const QString& profileId, const QString& settingsPath, const NmConnectionSettings& settings);
        void                                         deleteConnection(const QString& profileId, const QString& settingsPath);
        void                                         fetchForEdit(const QString& profileId, const QString& settingsPath, EVpnProtocol protocol);

      Q_SIGNALS:
        void availableChanged(bool available);
        void profilesUpdated();
        void operationSucceeded(const QString& action, const QString& profileId, const QString& detail);
        void operationFailed(const QString& action, const QString& profileId, const QString& errorMessage);
        void profileLoadedForEdit(const QString& profileId, const QString& protocolKey, const QVariantMap& formData);

      private Q_SLOTS:
        void onNmPropertiesChanged(const QString& interfaceName, const QVariantMap& changedProperties, const QStringList& invalidatedProperties);
        void onSettingsTopologyChanged();

      private:
        struct SActiveInfo {
            QString     activePath;
            QString     connectionPath;
            QString     uuid;
            QString     type;
            QString     ip4ConfigPath;
            QString     ip6ConfigPath;
            QString     ipv4Address;
            QString     ipv6Address;
            QStringList dnsServers;
            EVpnState   state{EVpnState::Disconnected};
            bool        isVpn{false};
        };

        void                        scheduleRefresh();
        void                        queryConnections(quint64 generation);
        void                        queryConnectionSettings(const QString& connPath, quint64 generation);
        void                        queryConnectionFlagsAndStore(const QString& connPath, SVpnProfile profile, quint64 generation);
        void                        queryActiveConnections(quint64 generation);
        void                        queryActiveConnectionProps(const QString& activePath, quint64 generation);
        void                        queryVpnState(const QString& activePath, quint64 generation);
        void                        queryIpConfig(const QString& activePath, const QString& configPath, bool ipv6, quint64 generation);
        void                        completePending(quint64 generation);
        void                        finalizeRefresh();
        void                        setAvailable(bool available);
        void                        connectSignals();

        QDBusConnection             mBus;
        QString                     mServiceName;
        QTimer*                     mDebounceTimer{nullptr};
        bool                        mAvailable{false};
        bool                        mRefreshing{false};
        bool                        mSignalsConnected{false};
        quint64                     mGeneration{0};
        int                         mPendingCalls{0};

        QList<SVpnProfile>          mProfiles;
        QList<SNmVpnPluginInfo>     mInstalledPlugins;
        QHash<QString, SVpnProfile> mPendingProfiles;
        QHash<QString, SActiveInfo> mPendingActive;
    };

} // namespace vast
