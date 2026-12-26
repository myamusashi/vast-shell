#include "VpnManager.hpp"

#include "VpnConfigParser.hpp"

#include <qdir.h>
#include <qfile.h>
#include <qstandardpaths.h>
#include <qtimer.h>

#include <algorithm>
#include <utility>

namespace vast {

    namespace {

        constexpr int         K_EXTERNAL_POLL_INTERVAL_MS = 10000;

        [[nodiscard]] QString defaultCertStorageDir() {
            const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
            if (!base.isEmpty())
                return QDir(base).filePath(QStringLiteral("vast-shell/vpn-certs"));
            return QDir::home().filePath(QStringLiteral(".local/share/vast-shell/vpn-certs"));
        }

    } // namespace

    CVpnManager::CVpnManager(QObject* parent) :
        CVpnManager(parent, QDBusConnection::systemBus(), QStringLiteral("org.freedesktop.NetworkManager"), QDBusConnection::systemBus(),
                    QStringLiteral("org.freedesktop.systemd1"), QStringLiteral("warp-cli"), QStringLiteral("tailscale"), defaultCertStorageDir(),
                    QStringLiteral("/var/lib/vast-vpn")) {}

    CVpnManager::CVpnManager(QObject* parent, QDBusConnection nmBus, QString nmService, QDBusConnection systemdBus, QString systemdService, QString warpBinary,
                             QString tailscaleBinary, QString certStorageDir, QString systemdToggleRoot) :
        QObject(parent), mNmBackend(new CNmVpnBackend(this, std::move(nmBus), std::move(nmService))),
        mSystemdBackend(new CSystemdVpnBackend(this, std::move(systemdBus), std::move(systemdService), std::move(systemdToggleRoot))),
        mExternalBackend(new CExternalVpnBackend(this, std::move(warpBinary), std::move(tailscaleBinary))), mProfileModel(new CVpnProfileModel(this)),
        mExternalPollTimer(new QTimer(this)), mCertStorageDir(std::move(certStorageDir)) {
        registerVpnDBusMetaTypes();
        initConnections();
        refresh();
    }

    void CVpnManager::initConnections() {
        mExternalPollTimer->setInterval(K_EXTERNAL_POLL_INTERVAL_MS);
        connect(mExternalPollTimer, &QTimer::timeout, mExternalBackend, &CExternalVpnBackend::refresh);

        connect(mNmBackend, &CNmVpnBackend::availableChanged, this, &CVpnManager::capabilitiesChanged);
        connect(mNmBackend, &CNmVpnBackend::profilesUpdated, this, &CVpnManager::rebuildMergedProfiles);
        connect(mNmBackend, &CNmVpnBackend::operationSucceeded, this, &CVpnManager::handleBackendSuccess);
        connect(mNmBackend, &CNmVpnBackend::operationFailed, this, &CVpnManager::handleBackendFailure);
        connect(mNmBackend, &CNmVpnBackend::profileLoadedForEdit, this, &CVpnManager::profileLoadedForEdit);

        connect(mSystemdBackend, &CSystemdVpnBackend::availableChanged, this, &CVpnManager::capabilitiesChanged);
        connect(mSystemdBackend, &CSystemdVpnBackend::profilesUpdated, this, &CVpnManager::rebuildMergedProfiles);
        connect(mSystemdBackend, &CSystemdVpnBackend::operationSucceeded, this, &CVpnManager::handleBackendSuccess);
        connect(mSystemdBackend, &CSystemdVpnBackend::operationFailed, this, &CVpnManager::handleBackendFailure);
        connect(mSystemdBackend, &CSystemdVpnBackend::warpServiceStateChanged, this, [this](bool present, bool active) {
            mExternalBackend->setWarpServiceState(present, active);
            if (active && mPendingWarpConnectAfterDaemon) {
                mPendingWarpConnectAfterDaemon = false;
                mExternalBackend->warpConnect();
            }
        });

        connect(mExternalBackend, &CExternalVpnBackend::availabilityChanged, this, &CVpnManager::capabilitiesChanged);
        connect(mExternalBackend, &CExternalVpnBackend::profilesUpdated, this, &CVpnManager::rebuildMergedProfiles);
        connect(mExternalBackend, &CExternalVpnBackend::warpModeChanged, this, &CVpnManager::warpModeChanged);
        connect(mExternalBackend, &CExternalVpnBackend::operationSucceeded, this, &CVpnManager::handleBackendSuccess);
        connect(mExternalBackend, &CExternalVpnBackend::operationFailed, this, &CVpnManager::handleBackendFailure);
    }

    QAbstractListModel* CVpnManager::profiles() const noexcept {
        return mProfileModel;
    }

    int CVpnManager::profileCount() const noexcept {
        return mProfileModel->rowCount();
    }

    int CVpnManager::activeCount() const noexcept {
        return mActiveCount;
    }

    bool CVpnManager::anyConnected() const noexcept {
        return mActiveCount > 0;
    }

    QString CVpnManager::primaryActiveName() const {
        return mPrimaryActiveName;
    }

    QStringList CVpnManager::activeNames() const {
        return mActiveNames;
    }

    bool CVpnManager::nmAvailable() const noexcept {
        return mNmBackend->available();
    }

    bool CVpnManager::systemdAvailable() const noexcept {
        return mSystemdBackend->available();
    }

    bool CVpnManager::warpAvailable() const noexcept {
        return mExternalBackend->warpAvailable();
    }

    bool CVpnManager::tailscaleAvailable() const noexcept {
        return mExternalBackend->tailscaleAvailable();
    }

    QString CVpnManager::warpMode() const {
        return mExternalBackend->warpMode();
    }

    QVariantList CVpnManager::availableNmPlugins() const {
        const auto&  plugins = mNmBackend->installedPlugins();
        QVariantList out;
        out.reserve(plugins.size());
        for (const SNmVpnPluginInfo& plugin : plugins) {
            out.append(QVariantMap{
                {QStringLiteral("serviceType"), plugin.serviceType},
                {QStringLiteral("displayName"), plugin.displayName},
                {QStringLiteral("protocolKey"), plugin.protocolKey},
            });
        }
        return out;
    }

    bool CVpnManager::pollingActive() const noexcept {
        return mPollingActive;
    }

    void CVpnManager::setPollingActive(bool active) {
        if (mPollingActive == active)
            return;
        mPollingActive = active;
        Q_EMIT pollingActiveChanged();
        syncExternalPollTimer();
        if (mPollingActive)
            mExternalBackend->refresh();
    }

    QString CVpnManager::lastError() const {
        return mLastError;
    }

    bool CVpnManager::hasNmPlugin(const QString& protocolKey) const {
        const QString lower = protocolKey.trimmed().toLower();
        if (lower == u"wireguard")
            return true;
        return std::ranges::any_of(mNmBackend->installedPlugins(), [&lower](const SNmVpnPluginInfo& plugin) { return plugin.protocolKey == lower; });
    }

    void CVpnManager::refresh() {
        mNmBackend->refresh();
        mSystemdBackend->refresh();
        mExternalBackend->refresh();
    }

    void CVpnManager::clearError() {
        setLastError({});
    }

    void CVpnManager::setLastError(const QString& message) {
        if (mLastError == message)
            return;
        mLastError = message;
        Q_EMIT lastErrorChanged();
    }

    void CVpnManager::connectProfile(const QString& profileId) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr) {
            handleBackendFailure(QStringLiteral("connect"), profileId, QStringLiteral("VPN profile not found."));
            return;
        }

        clearError();
        switch (profile->backend) {
            case EVpnBackend::NetworkManager: mNmBackend->activate(profile->id, profile->settingsPath); break;
            case EVpnBackend::SystemdUnit: mSystemdBackend->startUnit(profile->id, profile->unitName); break;
            case EVpnBackend::CloudflareWarp:
                if (mSystemdBackend->warpServicePresent() && !mSystemdBackend->warpServiceActive()) {
                    mPendingWarpConnectAfterDaemon = true;
                    mSystemdBackend->startUnit(profile->id, QStringLiteral("warp-svc.service"));
                } else {
                    mExternalBackend->warpConnect();
                }
                break;
            case EVpnBackend::Tailscale: mExternalBackend->tailscaleConnect(); break;
        }
    }

    void CVpnManager::disconnectProfile(const QString& profileId) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr) {
            handleBackendFailure(QStringLiteral("disconnect"), profileId, QStringLiteral("VPN profile not found."));
            return;
        }

        clearError();
        switch (profile->backend) {
            case EVpnBackend::NetworkManager: mNmBackend->deactivate(profile->id, profile->activePath); break;
            case EVpnBackend::SystemdUnit: mSystemdBackend->stopUnit(profile->id, profile->unitName); break;
            case EVpnBackend::CloudflareWarp: mExternalBackend->warpDisconnect(); break;
            case EVpnBackend::Tailscale: mExternalBackend->tailscaleDisconnect(); break;
        }
    }

    void CVpnManager::toggleProfile(const QString& profileId) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr)
            return;
        if (profile->state == EVpnState::Connected || profile->state == EVpnState::Connecting)
            disconnectProfile(profileId);
        else
            connectProfile(profileId);
    }

    void CVpnManager::setAutostart(const QString& profileId, bool enabled) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr) {
            handleBackendFailure(QStringLiteral("autostart"), profileId, QStringLiteral("VPN profile not found."));
            return;
        }

        clearError();
        if (profile->backend == EVpnBackend::NetworkManager)
            mNmBackend->setAutoconnect(profile->id, profile->settingsPath, enabled);
        else if (profile->backend == EVpnBackend::SystemdUnit)
            mSystemdBackend->setAutostart(profile->id, profile->unitName, enabled);
        else
            handleBackendFailure(QStringLiteral("autostart"), profileId, QStringLiteral("Autostart toggle is not supported for this VPN backend."));
    }

    void CVpnManager::setRuntimeMasked(const QString& profileId, bool masked) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr || profile->backend != EVpnBackend::SystemdUnit) {
            handleBackendFailure(QStringLiteral("mask"), profileId, QStringLiteral("Runtime mask is only supported for systemd VPN units."));
            return;
        }
        clearError();
        mSystemdBackend->setRuntimeMasked(profile->id, profile->unitName, masked);
    }

    void CVpnManager::createWireGuardProfile(const QVariantMap& form) {
        clearError();
        const SVpnParseResult parsed = CVpnConfigParser::buildWireGuardSettings(form);
        if (!parsed.ok) {
            handleBackendFailure(QStringLiteral("create"), form.value(QStringLiteral("name")).toString(), parsed.errorDetail.isEmpty() ? parsed.errorCode : parsed.errorDetail);
            return;
        }
        mNmBackend->addConnection(parsed.settings, parsed.name);
    }

    void CVpnManager::createOpenVpnProfile(const QVariantMap& form) {
        clearError();
        const SVpnParseResult parsed = CVpnConfigParser::buildOpenVpnSettings(form);
        if (!parsed.ok) {
            handleBackendFailure(QStringLiteral("create"), form.value(QStringLiteral("name")).toString(), parsed.errorDetail.isEmpty() ? parsed.errorCode : parsed.errorDetail);
            return;
        }
        mNmBackend->addConnection(parsed.settings, parsed.name);
    }

    void CVpnManager::createGenericVpnProfile(const QVariantMap& form) {
        clearError();
        const SVpnParseResult parsed = CVpnConfigParser::buildGenericNmVpnSettings(form);
        if (!parsed.ok) {
            handleBackendFailure(QStringLiteral("create"), form.value(QStringLiteral("name")).toString(), parsed.errorDetail.isEmpty() ? parsed.errorCode : parsed.errorDetail);
            return;
        }
        mNmBackend->addConnection(parsed.settings, parsed.name);
    }

    void CVpnManager::importProfileFile(const QString& filePath, const QString& preferredType) {
        clearError();
        const SVpnParseResult parsed = CVpnConfigParser::parseConfigFile(filePath, preferredType, mCertStorageDir);
        if (!parsed.ok) {
            handleBackendFailure(QStringLiteral("import"), filePath, parsed.errorDetail.isEmpty() ? parsed.errorCode : parsed.errorDetail);
            return;
        }

        if (!parsed.createdFiles.isEmpty())
            mPendingImportCertFiles.insert(parsed.name, parsed.createdFiles);
        mNmBackend->addConnection(parsed.settings, parsed.name);
    }

    void CVpnManager::loadProfileForEdit(const QString& profileId) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr || profile->backend != EVpnBackend::NetworkManager || !profile->canEdit) {
            handleBackendFailure(QStringLiteral("edit"), profileId, QStringLiteral("This VPN profile cannot be edited."));
            return;
        }
        clearError();
        mNmBackend->fetchForEdit(profile->id, profile->settingsPath, profile->protocol);
    }

    void CVpnManager::updateProfile(const QString& profileId, const QString& protocolKey, const QVariantMap& form) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr || profile->backend != EVpnBackend::NetworkManager) {
            handleBackendFailure(QStringLiteral("update"), profileId, QStringLiteral("VPN profile not found."));
            return;
        }

        clearError();
        QVariantMap formWithUuid = form;
        if (!profile->uuid.isEmpty() && formWithUuid.value(QStringLiteral("uuid")).toString().trimmed().isEmpty())
            formWithUuid.insert(QStringLiteral("uuid"), profile->uuid);

        SVpnParseResult parsed;
        const QString   lower = protocolKey.trimmed().toLower();
        if (lower == u"wireguard")
            parsed = CVpnConfigParser::buildWireGuardSettings(formWithUuid);
        else if (lower == u"openvpn")
            parsed = CVpnConfigParser::buildOpenVpnSettings(formWithUuid);
        else
            parsed = CVpnConfigParser::buildGenericNmVpnSettings(formWithUuid);

        if (!parsed.ok) {
            handleBackendFailure(QStringLiteral("update"), profileId, parsed.errorDetail.isEmpty() ? parsed.errorCode : parsed.errorDetail);
            return;
        }

        mNmBackend->updateConnection(profile->id, profile->settingsPath, parsed.settings);
    }

    void CVpnManager::deleteProfile(const QString& profileId) {
        const SVpnProfile* profile = mProfileModel->findById(profileId);
        if (profile == nullptr || profile->backend != EVpnBackend::NetworkManager || !profile->canDelete) {
            handleBackendFailure(QStringLiteral("delete"), profileId, QStringLiteral("This VPN profile cannot be deleted."));
            return;
        }
        clearError();
        mNmBackend->deleteConnection(profile->id, profile->settingsPath);
    }

    void CVpnManager::setWarpMode(const QString& mode) {
        clearError();
        mExternalBackend->warpSetMode(mode);
    }

    void CVpnManager::handleBackendSuccess(const QString& action, const QString& target, const QString& /*detail*/) {
        clearError();
        if (action == u"create") {
            mPendingImportCertFiles.remove(target);
            Q_EMIT profileCreated(target);
        } else if (action == u"update") {
            Q_EMIT profileUpdated(target);
        } else if (action == u"delete") {
            Q_EMIT profileDeleted(target);
        }
    }

    void CVpnManager::handleBackendFailure(const QString& action, const QString& target, const QString& errorMessage) {
        if (action == u"create") {
            const QStringList leftoverFiles = mPendingImportCertFiles.take(target);
            for (const QString& filePath : leftoverFiles)
                QFile::remove(filePath);
        }
        if (target == u"warp:cloudflare")
            mPendingWarpConnectAfterDaemon = false;

        setLastError(errorMessage);
        Q_EMIT operationFailed(action, target, errorMessage);
    }

    void CVpnManager::rebuildMergedProfiles() {
        QList<SVpnProfile> merged;
        merged.reserve(mNmBackend->profiles().size() + mSystemdBackend->profiles().size() + mExternalBackend->profiles().size());
        merged.append(mNmBackend->profiles());
        merged.append(mSystemdBackend->profiles());
        merged.append(mExternalBackend->profiles());

        mProfileModel->setProfiles(std::move(merged));

        const auto& profiles = mProfileModel->profiles();
        QStringList activeNames;
        activeNames.reserve(profiles.size());
        QHash<QString, bool> currentConnected;
        for (const SVpnProfile& p : profiles) {
            const bool isConnected = (p.state == EVpnState::Connected);
            currentConnected.insert(p.id, isConnected);
            if (isConnected)
                activeNames.append(p.name);

            if (mInitialSnapshotDone && mLastConnectedById.contains(p.id) && mLastConnectedById.value(p.id) != isConnected)
                Q_EMIT profileStateChanged(p.id, p.name, isConnected);
        }

        mLastConnectedById   = std::move(currentConnected);
        mInitialSnapshotDone = true;

        const int     newActiveCount = static_cast<int>(activeNames.size());
        const QString newPrimary     = activeNames.isEmpty() ? QString() : activeNames.first();
        if (newActiveCount != mActiveCount || newPrimary != mPrimaryActiveName || activeNames != mActiveNames) {
            mActiveCount       = newActiveCount;
            mPrimaryActiveName = newPrimary;
            mActiveNames       = activeNames;
        }
        Q_EMIT summaryChanged();
        syncExternalPollTimer();
    }

    void CVpnManager::syncExternalPollTimer() {
        const bool hasExternal = mExternalBackend->warpAvailable() || mExternalBackend->tailscaleAvailable();
        const bool shouldPoll  = hasExternal && (mPollingActive || mActiveCount > 0);
        if (shouldPoll && !mExternalPollTimer->isActive())
            mExternalPollTimer->start();
        else if (!shouldPoll && mExternalPollTimer->isActive())
            mExternalPollTimer->stop();
    }

} // namespace vast
