#include "TailscaleVpnClient.hpp"

#include "AsyncCliRunner.hpp"

#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qjsonobject.h>
#include <qstandardpaths.h>

#include <utility>

namespace vast {

    namespace {

        constexpr int               K_TAILSCALE_CLI_TIMEOUT_MS    = 10000;
        constexpr int               K_TAILSCALE_PKEXEC_TIMEOUT_MS = 60000;
        constexpr QLatin1StringView K_TAILSCALE_PROFILE_ID("tailscale:node");

    } // namespace

    CTailscaleVpnClient::CTailscaleVpnClient(QObject* parent, QString binaryName) : QObject(parent), mBinaryName(std::move(binaryName)), mRunner(new CAsyncCliRunner(this)) {
        detectBinary();
    }

    bool CTailscaleVpnClient::parseStatusJson(const QByteArray& raw, EVpnState& stateOut, QString& ipv4Out, QString& ipv6Out, QString& selfNameOut, QString& errorOut) {
        stateOut = EVpnState::Disconnected;
        ipv4Out.clear();
        ipv6Out.clear();
        selfNameOut.clear();
        errorOut.clear();

        QJsonParseError     parseErr{};
        const QJsonDocument doc = QJsonDocument::fromJson(raw, &parseErr);
        if (parseErr.error != QJsonParseError::NoError || !doc.isObject()) {
            errorOut = parseErr.errorString();
            return false;
        }

        const QJsonObject root         = doc.object();
        const QString     backendState = root.value(QStringLiteral("BackendState")).toString();
        if (backendState == u"Running")
            stateOut = EVpnState::Connected;
        else if (backendState == u"Starting")
            stateOut = EVpnState::Connecting;
        else if (backendState == u"NeedsLogin") {
            stateOut = EVpnState::NeedAuth;
            errorOut = QStringLiteral("Tailscale requires login.");
        } else {
            stateOut = EVpnState::Disconnected;
        }

        const QJsonObject selfObj = root.value(QStringLiteral("Self")).toObject();
        selfNameOut               = selfObj.value(QStringLiteral("HostName")).toString().trimmed();
        const QJsonArray ips      = selfObj.value(QStringLiteral("TailscaleIPs")).toArray();
        for (const auto& val : ips) {
            const QString ip = val.toString().trimmed();
            if (ip.contains(u':')) {
                if (ipv6Out.isEmpty())
                    ipv6Out = ip;
            } else if (!ip.isEmpty()) {
                if (ipv4Out.isEmpty())
                    ipv4Out = ip;
            }
        }
        return true;
    }

    bool CTailscaleVpnClient::isPermissionDeniedError(const QString& message) {
        return message.contains(QStringLiteral("Access denied"), Qt::CaseInsensitive) || message.contains(QStringLiteral("permission denied"), Qt::CaseInsensitive) ||
            message.contains(QStringLiteral("must be run as root"), Qt::CaseInsensitive) || message.contains(QStringLiteral("--operator"), Qt::CaseInsensitive);
    }

    QString CTailscaleVpnClient::resolvePkexecExecutable() {
        QString nixWrapper = QStringLiteral("/run/wrappers/bin/pkexec");
        if (QFileInfo(nixWrapper).isExecutable())
            return nixWrapper;
        return QStandardPaths::findExecutable(QStringLiteral("pkexec"));
    }

    bool CTailscaleVpnClient::available() const noexcept {
        return mAvailable;
    }

    std::optional<SVpnProfile> CTailscaleVpnClient::profile() const {
        if (!mAvailable)
            return std::nullopt;

        SVpnProfile ts;
        ts.id                 = QString(K_TAILSCALE_PROFILE_ID);
        ts.name               = mSelfName.isEmpty() ? QStringLiteral("Tailscale") : QStringLiteral("Tailscale (%1)").arg(mSelfName);
        ts.backend            = EVpnBackend::Tailscale;
        ts.protocol           = EVpnProtocol::Tailscale;
        ts.protocolLabel      = QStringLiteral("Tailscale");
        ts.interfaceName      = QStringLiteral("tailscale0");
        ts.state              = mState;
        ts.ipv4Address        = mIpv4;
        ts.ipv6Address        = mIpv6;
        ts.busy               = mBusy;
        ts.autostartMode      = EVpnAutostartMode::Unsupported;
        ts.canToggleAutostart = false;
        ts.canMaskRuntime     = false;
        ts.canEdit            = false;
        ts.canDelete          = false;
        ts.lastError          = mError;
        ts.readOnlyReason     = QStringLiteral("Managed by Tailscale daemon (tailscaled).");
        return ts;
    }

    void CTailscaleVpnClient::detectBinary() {
        mExecutable      = QStandardPaths::findExecutable(mBinaryName);
        const bool found = !mExecutable.isEmpty();
        if (found != mAvailable) {
            mAvailable = found;
            Q_EMIT availabilityChanged();
            Q_EMIT stateChanged();
        }
    }

    void CTailscaleVpnClient::refresh() {
        detectBinary();
        if (!mAvailable)
            return;

        mRunner->runSingle(QStringLiteral("tailscale-status"), mExecutable, {QStringLiteral("status"), QStringLiteral("--json")}, K_TAILSCALE_CLI_TIMEOUT_MS,
                           [this](const SCliResult& res) {
                               if (res.timedOut || res.failedToStart)
                                   return;
                               if (res.succeeded()) {
                                   EVpnState state = EVpnState::Disconnected;
                                   QString   v4;
                                   QString   v6;
                                   QString   selfName;
                                   QString   parseErr;
                                   if (parseStatusJson(res.stdoutData, state, v4, v6, selfName, parseErr)) {
                                       mState    = state;
                                       mIpv4     = v4;
                                       mIpv6     = v6;
                                       mSelfName = selfName;
                                       mError    = parseErr;
                                   }
                               } else {
                                   mState = EVpnState::Disconnected;
                                   mError = QString::fromUtf8(res.stderrData).trimmed().section(u'\n', 0, 0);
                               }
                               Q_EMIT stateChanged();
                           });
    }

    void CTailscaleVpnClient::runCommand(const QStringList& args, const QString& action, bool allowElevation) {
        if (mExecutable.isEmpty()) {
            Q_EMIT operationFailed(action, K_TAILSCALE_PROFILE_ID, QStringLiteral("tailscale executable not found."));
            return;
        }

        mBusy = true;
        Q_EMIT stateChanged();

        mRunner->runOneShot(mExecutable, args, K_TAILSCALE_CLI_TIMEOUT_MS, [this, args, action, allowElevation](const SCliResult& res) {
            if (!res.succeeded()) {
                const QString out = QString::fromUtf8(res.stdoutData).trimmed();
                const QString err = QString::fromUtf8(res.stderrData).trimmed();
                QString       msg = !res.processError.isEmpty() ? res.processError : (err.isEmpty() ? out : err);

                if (allowElevation && isPermissionDeniedError(msg) && !resolvePkexecExecutable().isEmpty()) {
                    runElevatedCommand(args, action);
                    return;
                }

                mBusy = false;
                if (isPermissionDeniedError(msg))
                    msg = QStringLiteral("Permission denied. Run once: sudo tailscale set --operator=$USER");
                if (msg.isEmpty())
                    msg = QStringLiteral("tailscale exited with code %1.").arg(res.exitCode);
                mError = msg;
                Q_EMIT stateChanged();
                Q_EMIT operationFailed(action, K_TAILSCALE_PROFILE_ID, msg);
                return;
            }

            mBusy = false;
            mError.clear();
            Q_EMIT operationSucceeded(action, K_TAILSCALE_PROFILE_ID, QString::fromUtf8(res.stdoutData).trimmed());
            refresh();
            Q_EMIT stateChanged();
        });
    }

    void CTailscaleVpnClient::runElevatedCommand(const QStringList& args, const QString& action) {
        const QString pkexec = resolvePkexecExecutable();
        if (pkexec.isEmpty()) {
            mBusy  = false;
            mError = QStringLiteral("Permission denied. Run once: sudo tailscale set --operator=$USER");
            Q_EMIT stateChanged();
            Q_EMIT operationFailed(action, K_TAILSCALE_PROFILE_ID, mError);
            return;
        }

        QStringList elevatedArgs;
        elevatedArgs.reserve(args.size() + 1);
        elevatedArgs.append(mExecutable);
        elevatedArgs.append(args);

        mRunner->runOneShot(pkexec, elevatedArgs, K_TAILSCALE_PKEXEC_TIMEOUT_MS, [this, action](const SCliResult& res) {
            mBusy = false;
            if (!res.succeeded()) {
                const QString out = QString::fromUtf8(res.stdoutData).trimmed();
                const QString err = QString::fromUtf8(res.stderrData).trimmed();
                QString       msg = !res.processError.isEmpty() ? res.processError : (err.isEmpty() ? out : err);
                if (res.exitCode == 126 || res.exitCode == 127)
                    msg = QStringLiteral("Authentication cancelled. Tip: run `sudo tailscale set --operator=$USER` for passwordless control.");
                else if (msg.isEmpty())
                    msg = QStringLiteral("tailscale exited with code %1.").arg(res.exitCode);
                mError = msg;
                Q_EMIT stateChanged();
                Q_EMIT operationFailed(action, K_TAILSCALE_PROFILE_ID, msg);
                return;
            }

            mError.clear();
            Q_EMIT operationSucceeded(action, K_TAILSCALE_PROFILE_ID, QString::fromUtf8(res.stdoutData).trimmed());
            refresh();
            Q_EMIT stateChanged();
        });
    }

    void CTailscaleVpnClient::connectTailscale() {
        runCommand({QStringLiteral("up")}, QStringLiteral("connect"), true);
    }

    void CTailscaleVpnClient::disconnectTailscale() {
        runCommand({QStringLiteral("down")}, QStringLiteral("disconnect"), true);
    }

} // namespace vast
