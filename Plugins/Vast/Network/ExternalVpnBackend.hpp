#pragma once

#include "VpnTypes.hpp"

#include <qbytearray.h>
#include <qlist.h>
#include <qobject.h>
#include <qstring.h>

namespace vast {

    class CCloudflareWarpClient;
    class CTailscaleVpnClient;

    // Coordinator aggregating non-NetworkManager CLI VPN clients (Cloudflare WARP
    // and Tailscale). QObject-derived; owned by CVpnManager via Qt parent-child hierarchy.
    class CExternalVpnBackend final : public QObject {
        Q_OBJECT

      public:
        explicit CExternalVpnBackend(QObject* parent = nullptr, QString warpBinary = QStringLiteral("warp-cli"), QString tailscaleBinary = QStringLiteral("tailscale"));
        ~CExternalVpnBackend() override                               = default;
        CExternalVpnBackend(const CExternalVpnBackend&)               = delete;
        CExternalVpnBackend& operator=(const CExternalVpnBackend&)    = delete;
        CExternalVpnBackend(CExternalVpnBackend&&)                    = delete;
        CExternalVpnBackend&         operator=(CExternalVpnBackend&&) = delete;

        [[nodiscard]] static bool    parseWarpStatusOutput(const QByteArray& raw, EVpnState& stateOut, QString& detailOut);
        [[nodiscard]] static QString parseWarpModeOutput(const QByteArray& raw);
        [[nodiscard]] static bool parseTailscaleStatusJson(const QByteArray& raw, EVpnState& stateOut, QString& ipv4Out, QString& ipv6Out, QString& selfNameOut, QString& errorOut);

        [[nodiscard]] bool        warpAvailable() const noexcept;
        [[nodiscard]] bool        tailscaleAvailable() const noexcept;
        [[nodiscard]] QString     warpMode() const;
        [[nodiscard]] const QList<SVpnProfile>& profiles() const noexcept;

        void                                    setWarpServiceState(bool present, bool active);
        void                                    detectBinaries();
        void                                    refresh();
        void                                    warpConnect();
        void                                    warpDisconnect();
        void                                    warpSetMode(const QString& mode);
        void                                    tailscaleConnect();
        void                                    tailscaleDisconnect();

      Q_SIGNALS:
        void profilesUpdated();
        void availabilityChanged();
        void warpModeChanged(const QString& mode);
        void operationSucceeded(const QString& action, const QString& profileId, const QString& detail);
        void operationFailed(const QString& action, const QString& profileId, const QString& errorMessage);

      private:
        void                   rebuildProfiles();

        CCloudflareWarpClient* mWarpClient{nullptr};
        CTailscaleVpnClient*   mTailscaleClient{nullptr};
        QList<SVpnProfile>     mProfiles;
    };

} // namespace vast
