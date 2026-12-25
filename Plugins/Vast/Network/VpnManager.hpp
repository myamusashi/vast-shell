#pragma once

#include "ExternalVpnBackend.hpp"
#include "NmVpnBackend.hpp"
#include "SystemdVpnBackend.hpp"
#include "VpnProfileModel.hpp"
#include "VpnTypes.hpp"

#include <qabstractitemmodel.h>
#include <qdbusconnection.h>
#include <qhash.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qvariant.h>

class QTimer;

namespace vast {

    // Unified VPN manager singleton exposed to QML as `Vast.Network.VpnManager`.
    // Coordinates NetworkManager D-Bus VPNs (WireGuard, OpenVPN, OpenConnect, strongSwan,
    // L2TP, VPNC, etc.), systemd declarative VPN units (NixOS wg-quick/wireguard/openvpn),
    // Cloudflare WARP (1.1.1.1), and Tailscale.
    //
    // Ownership: Owned by the QML engine as a QML_SINGLETON. All internal backends,
    // timers, and the CVpnProfileModel instance are parented to `this` via Qt parent-child
    // ownership and are never deleted by QML.
    class CVpnManager final : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(VpnManager)
        QML_SINGLETON

        Q_PROPERTY(QAbstractListModel* profiles READ profiles CONSTANT)
        Q_PROPERTY(int profileCount READ profileCount NOTIFY summaryChanged)
        Q_PROPERTY(int activeCount READ activeCount NOTIFY summaryChanged)
        Q_PROPERTY(bool anyConnected READ anyConnected NOTIFY summaryChanged)
        Q_PROPERTY(QString primaryActiveName READ primaryActiveName NOTIFY summaryChanged)
        Q_PROPERTY(QStringList activeNames READ activeNames NOTIFY summaryChanged)
        Q_PROPERTY(bool nmAvailable READ nmAvailable NOTIFY capabilitiesChanged)
        Q_PROPERTY(bool systemdAvailable READ systemdAvailable NOTIFY capabilitiesChanged)
        Q_PROPERTY(bool warpAvailable READ warpAvailable NOTIFY capabilitiesChanged)
        Q_PROPERTY(bool tailscaleAvailable READ tailscaleAvailable NOTIFY capabilitiesChanged)
        Q_PROPERTY(QString warpMode READ warpMode NOTIFY warpModeChanged)
        Q_PROPERTY(QVariantList availableNmPlugins READ availableNmPlugins NOTIFY capabilitiesChanged)
        Q_PROPERTY(bool pollingActive READ pollingActive WRITE setPollingActive NOTIFY pollingActiveChanged)
        Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

      public:
        explicit CVpnManager(QObject* parent = nullptr);
        explicit CVpnManager(QObject* parent, QDBusConnection nmBus, QString nmService, QDBusConnection systemdBus, QString systemdService, QString warpBinary,
                             QString tailscaleBinary, QString certStorageDir, QString systemdToggleRoot);
        ~CVpnManager() override                                    = default;
        CVpnManager(const CVpnManager&)                            = delete;
        CVpnManager& operator=(const CVpnManager&)                 = delete;
        CVpnManager(CVpnManager&&)                                 = delete;
        CVpnManager&                      operator=(CVpnManager&&) = delete;

        [[nodiscard]] QAbstractListModel* profiles() const noexcept;
        [[nodiscard]] int                 profileCount() const noexcept;
        [[nodiscard]] int                 activeCount() const noexcept;
        [[nodiscard]] bool                anyConnected() const noexcept;
        [[nodiscard]] QString             primaryActiveName() const;
        [[nodiscard]] QStringList         activeNames() const;
        [[nodiscard]] bool                nmAvailable() const noexcept;
        [[nodiscard]] bool                systemdAvailable() const noexcept;
        [[nodiscard]] bool                warpAvailable() const noexcept;
        [[nodiscard]] bool                tailscaleAvailable() const noexcept;
        [[nodiscard]] QString             warpMode() const;
        [[nodiscard]] QVariantList        availableNmPlugins() const;
        [[nodiscard]] bool                pollingActive() const noexcept;
        void                              setPollingActive(bool active);
        [[nodiscard]] QString             lastError() const;

        Q_INVOKABLE void                  refresh();
        Q_INVOKABLE void                  connectProfile(const QString& profileId);
        Q_INVOKABLE void                  disconnectProfile(const QString& profileId);
        Q_INVOKABLE void                  toggleProfile(const QString& profileId);
        Q_INVOKABLE void                  setAutostart(const QString& profileId, bool enabled);
        Q_INVOKABLE void                  setRuntimeMasked(const QString& profileId, bool masked);
        Q_INVOKABLE void                  createWireGuardProfile(const QVariantMap& form);
        Q_INVOKABLE void                  createOpenVpnProfile(const QVariantMap& form);
        Q_INVOKABLE void                  createGenericVpnProfile(const QVariantMap& form);
        Q_INVOKABLE void                  importProfileFile(const QString& filePath, const QString& preferredType = {});
        Q_INVOKABLE void                  loadProfileForEdit(const QString& profileId);
        Q_INVOKABLE void                  updateProfile(const QString& profileId, const QString& protocolKey, const QVariantMap& form);
        Q_INVOKABLE void                  deleteProfile(const QString& profileId);
        Q_INVOKABLE void                  setWarpMode(const QString& mode);
        Q_INVOKABLE void                  clearError();
        [[nodiscard]] Q_INVOKABLE bool    hasNmPlugin(const QString& protocolKey) const;

      Q_SIGNALS:
        void summaryChanged();
        void capabilitiesChanged();
        void warpModeChanged();
        void pollingActiveChanged();
        void lastErrorChanged();
        void profileStateChanged(const QString& profileId, const QString& profileName, bool connected);
        void profileCreated(const QString& name);
        void profileUpdated(const QString& profileId);
        void profileDeleted(const QString& profileId);
        void operationFailed(const QString& action, const QString& profileId, const QString& errorMessage);
        void profileLoadedForEdit(const QString& profileId, const QString& protocolKey, const QVariantMap& formData);

      private:
        void                        rebuildMergedProfiles();
        void                        syncExternalPollTimer();
        void                        setLastError(const QString& message);
        void                        handleBackendSuccess(const QString& action, const QString& target, const QString& detail);
        void                        handleBackendFailure(const QString& action, const QString& target, const QString& errorMessage);
        void                        initConnections();

        CNmVpnBackend*              mNmBackend{nullptr};
        CSystemdVpnBackend*         mSystemdBackend{nullptr};
        CExternalVpnBackend*        mExternalBackend{nullptr};
        CVpnProfileModel*           mProfileModel{nullptr};
        QTimer*                     mExternalPollTimer{nullptr};

        QString                     mCertStorageDir;
        QString                     mLastError;
        bool                        mPollingActive{false};
        bool                        mPendingWarpConnectAfterDaemon{false};
        bool                        mInitialSnapshotDone{false};

        int                         mActiveCount{0};
        QString                     mPrimaryActiveName;
        QStringList                 mActiveNames;
        QHash<QString, bool>        mLastConnectedById;
        QHash<QString, QStringList> mPendingImportCertFiles;
    };

} // namespace vast
