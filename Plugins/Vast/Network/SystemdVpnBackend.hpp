#pragma once

#include "VpnTypes.hpp"

#include <qdbusconnection.h>
#include <qhash.h>
#include <qlist.h>
#include <qobject.h>
#include <qset.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtypes.h>

class QTimer;

namespace vast {

    // Async systemd D-Bus backend (org.freedesktop.systemd1) for NixOS declarative
    // WireGuard (networking.wg-quick.interfaces / networking.wireguard.interfaces),
    // native systemd OpenVPN units, and warp-svc.service status tracking.
    // QObject-derived; owned by CVpnManager via Qt parent-child hierarchy.
    class CSystemdVpnBackend final : public QObject {
        Q_OBJECT

      public:
        explicit CSystemdVpnBackend(QObject* parent = nullptr, QDBusConnection bus = QDBusConnection::systemBus(), QString serviceName = QStringLiteral("org.freedesktop.systemd1"),
                                    QString persistentToggleRoot = QStringLiteral("/var/lib/vast-vpn"));
        ~CSystemdVpnBackend() override                                          = default;
        CSystemdVpnBackend(const CSystemdVpnBackend&)                           = delete;
        CSystemdVpnBackend& operator=(const CSystemdVpnBackend&)                = delete;
        CSystemdVpnBackend(CSystemdVpnBackend&&)                                = delete;
        CSystemdVpnBackend&                     operator=(CSystemdVpnBackend&&) = delete;

        [[nodiscard]] static bool               isManagedVpnUnitName(const QString& unitName);
        [[nodiscard]] static bool               parseVpnUnitMeta(const QString& unitName, EVpnProtocol& protocolOut, QString& interfaceOut, QString& displayNameOut);
        [[nodiscard]] static bool               isUnitPathImmutableNix(const QString& unitFilePath, bool isNixOs);

        [[nodiscard]] bool                      available() const noexcept;
        [[nodiscard]] bool                      warpServiceActive() const noexcept;
        [[nodiscard]] bool                      warpServicePresent() const noexcept;
        [[nodiscard]] const QList<SVpnProfile>& profiles() const noexcept;

        void                                    setIsNixOsOverride(bool isNixOs);
        void                                    refresh();
        void                                    startUnit(const QString& profileId, const QString& unitName);
        void                                    stopUnit(const QString& profileId, const QString& unitName);
        void                                    setAutostart(const QString& profileId, const QString& unitName, bool enabled);
        void                                    setRuntimeMasked(const QString& profileId, const QString& unitName, bool masked);

      Q_SIGNALS:
        void availableChanged(bool available);
        void profilesUpdated();
        void warpServiceStateChanged(bool present, bool active);
        void operationSucceeded(const QString& action, const QString& profileId, const QString& detail);
        void operationFailed(const QString& action, const QString& profileId, const QString& errorMessage);

      private Q_SLOTS:
        void onJobRemoved(quint32 id, const QDBusObjectPath& job, const QString& unit, const QString& result);
        void onUnitTopologyChanged(const QString& unit, const QDBusObjectPath& path);

      private:
        void                                 scheduleRefresh();
        void                                 connectSignals();
        void                                 queryUnits(quint64 generation);
        void                                 queryUnitFiles(quint64 generation);
        void                                 completePending(quint64 generation);
        void                                 finalizeRefresh();
        void                                 reloadDaemon();
        void                                 setAvailable(bool available);
        [[nodiscard]] QSet<QString>          loadManagedToggleUnits() const;
        [[nodiscard]] bool                   hasPersistentToggleForUnit(const QString& unitName, const QSet<QString>& managedUnits) const;
        [[nodiscard]] QString                disabledMarkerPath(const QString& unitName) const;

        QDBusConnection                      mBus;
        QString                              mServiceName;
        QString                              mPersistentToggleRoot;
        QTimer*                              mDebounceTimer{nullptr};
        bool                                 mIsNixOs{false};
        bool                                 mAvailable{false};
        bool                                 mSignalsConnected{false};
        bool                                 mWarpServicePresent{false};
        bool                                 mWarpServiceActive{false};
        quint64                              mGeneration{0};
        int                                  mPendingCalls{0};

        QList<SVpnProfile>                   mProfiles;
        QHash<QString, SSystemdUnitInfo>     mPendingUnits;
        QHash<QString, SSystemdUnitFileInfo> mPendingUnitFiles;
    };

} // namespace vast
