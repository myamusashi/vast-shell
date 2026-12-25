#include "ExternalVpnBackend.hpp"

#include "CloudflareWarpClient.hpp"
#include "TailscaleVpnClient.hpp"

#include <utility>

namespace vast {

    CExternalVpnBackend::CExternalVpnBackend(QObject* parent, QString warpBinary, QString tailscaleBinary) :
        QObject(parent), mWarpClient(new CCloudflareWarpClient(this, std::move(warpBinary))), mTailscaleClient(new CTailscaleVpnClient(this, std::move(tailscaleBinary))) {
        connect(mWarpClient, &CCloudflareWarpClient::availabilityChanged, this, &CExternalVpnBackend::availabilityChanged);
        connect(mWarpClient, &CCloudflareWarpClient::stateChanged, this, &CExternalVpnBackend::rebuildProfiles);
        connect(mWarpClient, &CCloudflareWarpClient::modeChanged, this, &CExternalVpnBackend::warpModeChanged);
        connect(mWarpClient, &CCloudflareWarpClient::operationSucceeded, this, &CExternalVpnBackend::operationSucceeded);
        connect(mWarpClient, &CCloudflareWarpClient::operationFailed, this, &CExternalVpnBackend::operationFailed);

        connect(mTailscaleClient, &CTailscaleVpnClient::availabilityChanged, this, &CExternalVpnBackend::availabilityChanged);
        connect(mTailscaleClient, &CTailscaleVpnClient::stateChanged, this, &CExternalVpnBackend::rebuildProfiles);
        connect(mTailscaleClient, &CTailscaleVpnClient::operationSucceeded, this, &CExternalVpnBackend::operationSucceeded);
        connect(mTailscaleClient, &CTailscaleVpnClient::operationFailed, this, &CExternalVpnBackend::operationFailed);

        rebuildProfiles();
    }

    bool CExternalVpnBackend::parseWarpStatusOutput(const QByteArray& raw, EVpnState& stateOut, QString& detailOut) {
        return CCloudflareWarpClient::parseStatusOutput(raw, stateOut, detailOut);
    }

    QString CExternalVpnBackend::parseWarpModeOutput(const QByteArray& raw) {
        return CCloudflareWarpClient::parseModeOutput(raw);
    }

    bool CExternalVpnBackend::parseTailscaleStatusJson(const QByteArray& raw, EVpnState& stateOut, QString& ipv4Out, QString& ipv6Out, QString& selfNameOut, QString& errorOut) {
        return CTailscaleVpnClient::parseStatusJson(raw, stateOut, ipv4Out, ipv6Out, selfNameOut, errorOut);
    }

    bool CExternalVpnBackend::warpAvailable() const noexcept {
        return mWarpClient->available();
    }

    bool CExternalVpnBackend::tailscaleAvailable() const noexcept {
        return mTailscaleClient->available();
    }

    QString CExternalVpnBackend::warpMode() const {
        return mWarpClient->mode();
    }

    const QList<SVpnProfile>& CExternalVpnBackend::profiles() const noexcept {
        return mProfiles;
    }

    void CExternalVpnBackend::setWarpServiceState(bool present, bool active) {
        mWarpClient->setDaemonState(present, active);
    }

    void CExternalVpnBackend::detectBinaries() {
        mWarpClient->detectBinary();
        mTailscaleClient->detectBinary();
    }

    void CExternalVpnBackend::refresh() {
        mWarpClient->refresh();
        mTailscaleClient->refresh();
        rebuildProfiles();
    }

    void CExternalVpnBackend::warpConnect() {
        mWarpClient->connectWarp();
    }

    void CExternalVpnBackend::warpDisconnect() {
        mWarpClient->disconnectWarp();
    }

    void CExternalVpnBackend::warpSetMode(const QString& mode) {
        mWarpClient->setMode(mode);
    }

    void CExternalVpnBackend::tailscaleConnect() {
        mTailscaleClient->connectTailscale();
    }

    void CExternalVpnBackend::tailscaleDisconnect() {
        mTailscaleClient->disconnectTailscale();
    }

    void CExternalVpnBackend::rebuildProfiles() {
        QList<SVpnProfile> list;
        if (auto warp = mWarpClient->profile())
            list.append(std::move(*warp));
        if (auto ts = mTailscaleClient->profile())
            list.append(std::move(*ts));

        if (list != mProfiles) {
            mProfiles = std::move(list);
            Q_EMIT profilesUpdated();
        }
    }

} // namespace vast
