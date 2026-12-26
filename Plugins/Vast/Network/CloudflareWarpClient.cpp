#include "CloudflareWarpClient.hpp"

#include "AsyncCliRunner.hpp"

#include <qjsondocument.h>
#include <qjsonobject.h>
#include <qregularexpression.h>
#include <qstandardpaths.h>

#include <utility>

namespace vast {

    namespace {

        constexpr int               K_WARP_CLI_TIMEOUT_MS = 10000;
        constexpr QLatin1StringView K_WARP_PROFILE_ID("warp:cloudflare");

    } // namespace

    CCloudflareWarpClient::CCloudflareWarpClient(QObject* parent, QString binaryName) : QObject(parent), mBinaryName(std::move(binaryName)), mRunner(new CAsyncCliRunner(this)) {
        detectBinary();
    }

    QString CCloudflareWarpClient::normalizeMode(const QString& rawMode) {
        const QString lower = rawMode.trimmed().toLower();
        if (lower == u"warp+doh" || lower == u"warp_doh" || lower == u"warpwithdoh")
            return QStringLiteral("warp+doh");
        if (lower == u"doh" || lower == u"dns" || lower == u"dohonly")
            return QStringLiteral("doh");
        if (lower == u"proxy" || lower == u"warpproxy")
            return QStringLiteral("proxy");
        if (lower == u"warp")
            return QStringLiteral("warp");
        return {};
    }

    bool CCloudflareWarpClient::parseStatusOutput(const QByteArray& raw, EVpnState& stateOut, QString& detailOut) {
        stateOut = EVpnState::Disconnected;
        detailOut.clear();

        const QByteArray trimmed = raw.trimmed();
        if (trimmed.isEmpty())
            return false;

        QJsonParseError     parseErr{};
        const QJsonDocument doc = QJsonDocument::fromJson(trimmed, &parseErr);
        if (parseErr.error == QJsonParseError::NoError && doc.isObject()) {
            const QJsonObject obj    = doc.object();
            const QString     status = obj.value(QStringLiteral("status")).toString().trimmed().toLower();
            if (status == u"connected") {
                stateOut = EVpnState::Connected;
                return true;
            }
            if (status == u"connecting") {
                stateOut = EVpnState::Connecting;
                return true;
            }
            if (status == u"disconnected") {
                stateOut  = EVpnState::Disconnected;
                detailOut = obj.value(QStringLiteral("reason")).toString().trimmed();
                return true;
            }
            if (status.contains(u"unable") || status.contains(u"error") || status.contains(u"registration")) {
                stateOut  = EVpnState::Failed;
                detailOut = obj.value(QStringLiteral("reason")).toString().trimmed();
                if (detailOut.isEmpty())
                    detailOut = obj.value(QStringLiteral("message")).toString().trimmed();
                return true;
            }
        }

        const QString text  = QString::fromUtf8(trimmed);
        const QString lower = text.toLower();
        if (lower.contains(QStringLiteral("status update: connected")) || lower.contains(QStringLiteral("\nconnected")) || lower == u"connected") {
            stateOut = EVpnState::Connected;
            return true;
        }
        if (lower.contains(QStringLiteral("status update: connecting")) || lower.contains(QStringLiteral("handshaking"))) {
            stateOut = EVpnState::Connecting;
            return true;
        }
        if (lower.contains(QStringLiteral("status update: disconnected")) || lower.contains(QStringLiteral("disconnected"))) {
            stateOut = EVpnState::Disconnected;
            return true;
        }
        if (lower.contains(QStringLiteral("registration missing"))) {
            stateOut  = EVpnState::Failed;
            detailOut = QStringLiteral("WARP not registered. Run: warp-cli registration new");
            return true;
        }
        if (lower.contains(QStringLiteral("unable to connect")) || lower.contains(QStringLiteral("daemon"))) {
            stateOut  = EVpnState::Failed;
            detailOut = text.section(u'\n', 0, 0).trimmed();
            return true;
        }
        return false;
    }

    QString CCloudflareWarpClient::parseModeOutput(const QByteArray& raw) {
        const QByteArray trimmed = raw.trimmed();
        if (trimmed.isEmpty())
            return {};

        QJsonParseError     parseErr{};
        const QJsonDocument doc = QJsonDocument::fromJson(trimmed, &parseErr);
        if (parseErr.error == QJsonParseError::NoError && doc.isObject()) {
            const QJsonObject obj  = doc.object();
            QString           mode = normalizeMode(obj.value(QStringLiteral("mode")).toString());
            if (!mode.isEmpty())
                return mode;
            const QJsonObject settings = obj.value(QStringLiteral("settings")).toObject();
            QString           nested   = normalizeMode(settings.value(QStringLiteral("mode")).toString());
            if (!nested.isEmpty())
                return nested;
        }

        static const QRegularExpression modeRe(QStringLiteral(R"((?:^|\n)\s*Mode\s*:\s*([A-Za-z0-9_+]+))"), QRegularExpression::CaseInsensitiveOption);
        const QRegularExpressionMatch   match = modeRe.match(QString::fromUtf8(trimmed));
        if (match.hasMatch())
            return normalizeMode(match.captured(1));
        return {};
    }

    bool CCloudflareWarpClient::available() const noexcept {
        return mAvailable;
    }

    QString CCloudflareWarpClient::mode() const {
        return mMode;
    }

    std::optional<SVpnProfile> CCloudflareWarpClient::profile() const {
        if (!mAvailable)
            return std::nullopt;

        SVpnProfile warp;
        warp.id                 = QString(K_WARP_PROFILE_ID);
        warp.name               = QStringLiteral("Cloudflare 1.1.1.1");
        warp.backend            = EVpnBackend::CloudflareWarp;
        warp.protocol           = EVpnProtocol::CloudflareWarp;
        warp.protocolLabel      = QStringLiteral("WARP");
        warp.interfaceName      = QStringLiteral("CloudflareWARP");
        warp.unitName           = QStringLiteral("warp-svc.service");
        warp.state              = (mServicePresent && !mServiceActive) ? EVpnState::Disconnected : mState;
        warp.warpMode           = mMode;
        warp.busy               = mBusy;
        warp.autostartMode      = EVpnAutostartMode::Unsupported;
        warp.canToggleAutostart = false;
        warp.canMaskRuntime     = false;
        warp.canEdit            = false;
        warp.canDelete          = false;
        warp.lastError          = (mServicePresent && !mServiceActive) ? QStringLiteral("warp-svc.service is stopped.") : mError;
        warp.readOnlyReason     = QStringLiteral("Managed by Cloudflare WARP (warp-cli).");
        return warp;
    }

    void CCloudflareWarpClient::setDaemonState(bool present, bool active) {
        if (mServicePresent == present && mServiceActive == active)
            return;
        mServicePresent = present;
        mServiceActive  = active;
        Q_EMIT stateChanged();
    }

    void CCloudflareWarpClient::detectBinary() {
        mExecutable      = QStandardPaths::findExecutable(mBinaryName);
        const bool found = !mExecutable.isEmpty();
        if (found != mAvailable) {
            mAvailable = found;
            Q_EMIT availabilityChanged();
            Q_EMIT stateChanged();
        }
    }

    void CCloudflareWarpClient::refresh() {
        detectBinary();
        if (!mAvailable)
            return;
        refreshStatus();
        refreshMode();
    }

    void CCloudflareWarpClient::refreshStatus() {
        mRunner->runSingle(QStringLiteral("warp-status"), mExecutable, {QStringLiteral("--json"), QStringLiteral("status")}, K_WARP_CLI_TIMEOUT_MS, [this](const SCliResult& res) {
            if (res.timedOut || res.failedToStart)
                return;
            EVpnState        parsedState = EVpnState::Disconnected;
            QString          detail;
            const QByteArray payload = res.stdoutData.isEmpty() ? res.stderrData : res.stdoutData;
            if (parseStatusOutput(payload, parsedState, detail)) {
                mState = parsedState;
                mError = detail;
            } else if (!res.stderrData.trimmed().isEmpty()) {
                mState = EVpnState::Failed;
                mError = QString::fromUtf8(res.stderrData).trimmed().section(u'\n', 0, 0);
            }
            Q_EMIT stateChanged();
        });
    }

    void CCloudflareWarpClient::refreshMode() {
        mRunner->runSingle(QStringLiteral("warp-mode"), mExecutable, {QStringLiteral("--json"), QStringLiteral("settings")}, K_WARP_CLI_TIMEOUT_MS, [this](const SCliResult& res) {
            if (res.timedOut || res.failedToStart)
                return;
            const QString parsedMode = parseModeOutput(res.stdoutData);
            if (!parsedMode.isEmpty() && parsedMode != mMode) {
                mMode = parsedMode;
                Q_EMIT modeChanged(mMode);
                Q_EMIT stateChanged();
            }
        });
    }

    void CCloudflareWarpClient::runCommand(const QStringList& args, const QString& action) {
        if (mExecutable.isEmpty()) {
            Q_EMIT operationFailed(action, K_WARP_PROFILE_ID, QStringLiteral("warp-cli executable not found."));
            return;
        }

        mBusy = true;
        Q_EMIT stateChanged();

        mRunner->runOneShot(mExecutable, args, K_WARP_CLI_TIMEOUT_MS, [this, action](const SCliResult& res) {
            mBusy = false;
            if (!res.succeeded()) {
                const QString out = QString::fromUtf8(res.stdoutData).trimmed();
                const QString err = QString::fromUtf8(res.stderrData).trimmed();
                QString       msg = !res.processError.isEmpty() ? res.processError : (err.isEmpty() ? out : err);
                if (msg.isEmpty())
                    msg = QStringLiteral("warp-cli exited with code %1.").arg(res.exitCode);
                mError = msg;
                Q_EMIT stateChanged();
                Q_EMIT operationFailed(action, K_WARP_PROFILE_ID, msg);
                return;
            }

            mError.clear();
            Q_EMIT operationSucceeded(action, K_WARP_PROFILE_ID, QString::fromUtf8(res.stdoutData).trimmed());
            refreshStatus();
            refreshMode();
            Q_EMIT stateChanged();
        });
    }

    void CCloudflareWarpClient::connectWarp() {
        runCommand({QStringLiteral("connect")}, QStringLiteral("connect"));
    }

    void CCloudflareWarpClient::disconnectWarp() {
        runCommand({QStringLiteral("disconnect")}, QStringLiteral("disconnect"));
    }

    void CCloudflareWarpClient::setMode(const QString& mode) {
        const QString normalized = normalizeMode(mode);
        if (normalized.isEmpty()) {
            Q_EMIT operationFailed(QStringLiteral("mode"), K_WARP_PROFILE_ID, QStringLiteral("Unsupported WARP mode: %1").arg(mode));
            return;
        }
        mMode = normalized;
        Q_EMIT modeChanged(mMode);
        runCommand({QStringLiteral("mode"), normalized}, QStringLiteral("mode"));
    }

} // namespace vast
