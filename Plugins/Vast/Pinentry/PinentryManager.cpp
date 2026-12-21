#include "PinentryManager.hpp"

#include "SecureWipe.hpp"

#include <qdebug.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qlocalserver.h>
#include <qlocalsocket.h>
#include <qtimer.h>

#include <cerrno>
#include <cstring>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>
#include <vector>

namespace vast::pinentry {

    namespace {

        bool ensurePrivateDirectory(const QString& dirPath) {
            if (dirPath.isEmpty())
                return false;

            QDir dir(dirPath);
            if (!dir.exists() && !dir.mkpath(QStringLiteral(".")))
                return false;

            const QByteArray nativePath = QFile::encodeName(dirPath);
            return ::chmod(nativePath.constData(), 0700U) == 0;
        }

    } // namespace

    CPinentryManager::CPinentryManager(QObject* parent) : CPinentryManager(defaultSocketPath(), true, parent) {}

    CPinentryManager::CPinentryManager(QString socketPath, bool autoStart, QObject* parent) :
        QObject(parent), mSocketPath(std::move(socketPath)), mServer(new QLocalServer(this)), mTimeoutTimer(new QTimer(this)) {
        mTimeoutTimer->setSingleShot(true);
        connect(mTimeoutTimer, &QTimer::timeout, this, &CPinentryManager::onTimeoutExpired);
        connect(mServer, &QLocalServer::newConnection, this, &CPinentryManager::onNewConnection);

        if (autoStart)
            (void)start();
    }

    CPinentryManager::~CPinentryManager() {
        stop();
    }

    std::expected<uid_t, QString> CPinentryManager::readPeerUid(int socketDescriptor) {
        if (socketDescriptor < 0)
            return std::unexpected(QStringLiteral("Invalid peer socket descriptor"));

        ucred     cred{};
        socklen_t len = sizeof(cred);
        if (::getsockopt(socketDescriptor, SOL_SOCKET, SO_PEERCRED, &cred, &len) != 0)
            return std::unexpected(QStringLiteral("SO_PEERCRED failed: %1").arg(QString::fromLocal8Bit(std::strerror(errno))));

        return cred.uid;
    }

    bool CPinentryManager::start() {
        stop();

        if (mSocketPath.isEmpty())
            return false;

        const QString parentDir = QFileInfo(mSocketPath).absolutePath();
        if (!ensurePrivateDirectory(parentDir)) {
            qWarning() << "[Vast.PinentryManager] Failed to prepare socket directory:" << parentDir;
            return false;
        }

        (void)QLocalServer::removeServer(mSocketPath);
        mServer->setSocketOptions(QLocalServer::UserAccessOption);
        if (!mServer->listen(mSocketPath)) {
            qWarning() << "[Vast.PinentryManager] Failed to listen on socket:" << mSocketPath << mServer->errorString();
            return false;
        }

        const QByteArray nativeSocket = QFile::encodeName(mSocketPath);
        if (::chmod(nativeSocket.constData(), 0600U) != 0) {
            qWarning() << "[Vast.PinentryManager] Failed to chmod socket to 0600:" << mSocketPath;
            mServer->close();
            (void)QLocalServer::removeServer(mSocketPath);
            return false;
        }

        mActive = true;
        Q_EMIT activeChanged();
        return true;
    }

    void CPinentryManager::stop() {
        const bool hadPrompt = mActivePrompt.has_value();
        mTimeoutTimer->stop();
        mActivePrompt.reset();
        mQueue.clear();

        std::vector<QLocalSocket*> sockets;
        sockets.reserve(mConnections.size());
        for (const auto& [sock, state] : mConnections)
            sockets.push_back(sock);
        mConnections.clear();

        for (QLocalSocket* sock : sockets) {
            sock->disconnect(this);
            sock->abort();
            sock->deleteLater();
        }

        if (mServer->isListening())
            mServer->close();
        if (!mSocketPath.isEmpty())
            (void)QLocalServer::removeServer(mSocketPath);

        if (mQualityScore != 0) {
            mQualityScore = 0;
            Q_EMIT qualityScoreChanged();
        }
        if (hadPrompt) {
            Q_EMIT promptChanged();
            Q_EMIT promptClosed();
        }
        if (mActive) {
            mActive = false;
            Q_EMIT activeChanged();
        }
    }

    QString CPinentryManager::socketPath() const {
        return mSocketPath;
    }

    bool CPinentryManager::active() const noexcept {
        return mActive;
    }

    bool CPinentryManager::screenLocked() const noexcept {
        return mScreenLocked;
    }

    bool CPinentryManager::hasPendingPrompt() const noexcept {
        return mActivePrompt.has_value();
    }

    QString CPinentryManager::requestId() const {
        return mActivePrompt ? mActivePrompt->request.requestId : QString{};
    }

    QString CPinentryManager::source() const {
        return mActivePrompt ? promptSourceToString(mActivePrompt->request.source) : QString{};
    }

    QString CPinentryManager::mode() const {
        return mActivePrompt ? promptModeToString(mActivePrompt->request.mode) : QString{};
    }

    QString CPinentryManager::title() const {
        return mActivePrompt ? mActivePrompt->request.title : QString{};
    }

    QString CPinentryManager::description() const {
        return mActivePrompt ? mActivePrompt->request.description : QString{};
    }

    QString CPinentryManager::promptLabel() const {
        return mActivePrompt ? mActivePrompt->request.prompt : QString{};
    }

    QString CPinentryManager::errorText() const {
        return mActivePrompt ? mActivePrompt->request.error : QString{};
    }

    QString CPinentryManager::okLabel() const {
        return mActivePrompt ? mActivePrompt->request.okLabel : QString{};
    }

    QString CPinentryManager::cancelLabel() const {
        return mActivePrompt ? mActivePrompt->request.cancelLabel : QString{};
    }

    QString CPinentryManager::notOkLabel() const {
        return mActivePrompt ? mActivePrompt->request.notOkLabel : QString{};
    }

    bool CPinentryManager::oneButton() const noexcept {
        return mActivePrompt ? mActivePrompt->request.oneButton : false;
    }

    QString CPinentryManager::repeatPrompt() const {
        return mActivePrompt ? mActivePrompt->request.repeatPrompt : QString{};
    }

    QString CPinentryManager::repeatError() const {
        return mActivePrompt ? mActivePrompt->request.repeatError : QString{};
    }

    bool CPinentryManager::qualityBarEnabled() const noexcept {
        return mActivePrompt ? mActivePrompt->request.qualityBar : false;
    }

    QString CPinentryManager::qualityTooltip() const {
        return mActivePrompt ? mActivePrompt->request.qualityTooltip : QString{};
    }

    int CPinentryManager::qualityScore() const noexcept {
        return mQualityScore;
    }

    QString CPinentryManager::genpinLabel() const {
        return mActivePrompt ? mActivePrompt->request.genpinLabel : QString{};
    }

    QString CPinentryManager::genpinTooltip() const {
        return mActivePrompt ? mActivePrompt->request.genpinTooltip : QString{};
    }

    int CPinentryManager::timeoutMs() const noexcept {
        if (!mActivePrompt || mActivePrompt->request.timeoutSeconds <= 0)
            return 0;
        return mActivePrompt->request.timeoutSeconds * 1000;
    }

    void CPinentryManager::submitPin(const QString& pin, bool repeated) {
        if (!mActivePrompt || mActivePrompt->request.mode != EPromptMode::Pin)
            return;

        SPinentryResult result;
        result.requestId = mActivePrompt->request.requestId;
        result.status    = EPromptStatus::Ok;
        result.pinUtf8   = pin.toUtf8();
        result.repeated  = repeated;
        completeActivePrompt(std::move(result));
    }

    void CPinentryManager::confirmOk() {
        if (!mActivePrompt)
            return;

        SPinentryResult result;
        result.requestId = mActivePrompt->request.requestId;
        result.status    = EPromptStatus::Ok;
        completeActivePrompt(std::move(result));
    }

    void CPinentryManager::confirmNotOk() {
        if (!mActivePrompt)
            return;

        SPinentryResult result;
        result.requestId = mActivePrompt->request.requestId;
        result.status    = EPromptStatus::NotConfirmed;
        completeActivePrompt(std::move(result));
    }

    void CPinentryManager::cancel() {
        if (!mActivePrompt)
            return;

        SPinentryResult result;
        result.requestId = mActivePrompt->request.requestId;
        result.status    = EPromptStatus::Canceled;
        completeActivePrompt(std::move(result));
    }

    void CPinentryManager::requestQuality(const QString& pin) {
        if (!mActivePrompt || !mActivePrompt->request.qualityBar || mActivePrompt->socket == nullptr)
            return;
        sendFrameToClient(mActivePrompt->socket, serializeQualityQuery(mActivePrompt->request.requestId, pin));
    }

    void CPinentryManager::requestGeneratePin() {
        if (!mActivePrompt || mActivePrompt->request.genpinLabel.isEmpty() || mActivePrompt->socket == nullptr)
            return;
        sendFrameToClient(mActivePrompt->socket, serializeGenPinQuery(mActivePrompt->request.requestId));
    }

    void CPinentryManager::touchActivity() {
        if (!mActivePrompt)
            return;
        if (mActivePrompt->request.timeoutSeconds > 0)
            mTimeoutTimer->start(mActivePrompt->request.timeoutSeconds * 1000);
        Q_EMIT activityTouched();
    }

    void CPinentryManager::setScreenLocked(bool locked) {
        if (mScreenLocked == locked)
            return;
        mScreenLocked = locked;
        Q_EMIT screenLockedChanged();

        if (mScreenLocked)
            abortAllPromptsLocked();
    }

    void CPinentryManager::onNewConnection() {
        while (QLocalSocket* client = mServer->nextPendingConnection()) {
            const int  fd      = static_cast<int>(client->socketDescriptor());
            const auto peerUid = readPeerUid(fd);
            if (!peerUid || *peerUid != ::geteuid()) {
                qWarning() << "[Vast.PinentryManager] Rejecting unauthorized pinentry socket peer";
                client->abort();
                client->deleteLater();
                continue;
            }

            mConnections.emplace(client, std::make_unique<SClientState>());
            connect(client, &QLocalSocket::readyRead, this, [this, client]() { onClientReadyRead(client); });
            connect(client, &QLocalSocket::disconnected, this, [this, client]() { onClientDisconnected(client); });
        }
    }

    void CPinentryManager::onClientReadyRead(QLocalSocket* client) {
        auto iter = mConnections.find(client);
        if (iter == mConnections.end())
            return;

        QByteArray incoming = client->readAll();
        iter->second->decoder.append(incoming);
        cleanseByteArray(incoming);

        while (true) {
            auto current = mConnections.find(client);
            if (current == mConnections.end())
                return;

            auto next = current->second->decoder.takeNextMessage();
            if (!next) {
                qWarning() << "[Vast.PinentryManager] Framing error from client:" << next.error();
                client->abort();
                return;
            }
            if (!next->has_value())
                return;

            handleClientMessage(client, **next);
        }
    }

    void CPinentryManager::onClientDisconnected(QLocalSocket* client) {
        mConnections.erase(client);

        // Remove any queued prompt belonging to this client.
        std::erase_if(mQueue, [client](const SPendingPrompt& item) { return item.socket == client; });

        const bool wasActive = mActivePrompt.has_value() && mActivePrompt->socket == client;
        if (wasActive) {
            mTimeoutTimer->stop();
            mActivePrompt.reset();
            if (mQualityScore != 0) {
                mQualityScore = 0;
                Q_EMIT qualityScoreChanged();
            }
            Q_EMIT promptChanged();
            Q_EMIT promptClosed();
            activateNextPrompt();
        }

        client->deleteLater();
    }

    void CPinentryManager::handleClientMessage(QLocalSocket* client, const QJsonObject& message) {
        const QString type = message.value(QStringLiteral("type")).toString();

        if (type == QLatin1StringView("open")) {
            auto parsed = deserializeOpenMessage(message);
            if (!parsed) {
                SPinentryResult err;
                err.status       = EPromptStatus::Error;
                err.errorMessage = parsed.error();
                sendResultAndClose(client, err);
                return;
            }

            if (mScreenLocked) {
                SPinentryResult lockedResult;
                lockedResult.requestId = parsed->requestId;
                lockedResult.status    = EPromptStatus::Locked;
                sendResultAndClose(client, lockedResult);
                return;
            }

            mQueue.push_back(SPendingPrompt{.socket = client, .request = std::move(*parsed)});
            if (!mActivePrompt.has_value())
                activateNextPrompt();
            return;
        }

        if (type == QLatin1StringView("quality_result")) {
            if (!mActivePrompt || mActivePrompt->socket != client)
                return;
            if (message.value(QStringLiteral("requestId")).toString() != mActivePrompt->request.requestId)
                return;

            const int score = qBound(-100, message.value(QStringLiteral("score")).toInt(0), 100);
            if (mQualityScore != score) {
                mQualityScore = score;
                Q_EMIT qualityScoreChanged();
            }
            return;
        }

        if (type == QLatin1StringView("genpin_result")) {
            if (!mActivePrompt || mActivePrompt->socket != client)
                return;
            if (message.value(QStringLiteral("requestId")).toString() != mActivePrompt->request.requestId)
                return;

            QString pin = message.value(QStringLiteral("pin")).toString();
            Q_EMIT generatedPinReceived(pin);
            cleanseQString(pin);
            return;
        }

        if (type == QLatin1StringView("cancel")) {
            client->disconnectFromServer();
            return;
        }
    }

    void CPinentryManager::activateNextPrompt() {
        while (!mQueue.empty()) {
            SPendingPrompt next = std::move(mQueue.front());
            mQueue.pop_front();

            if (next.socket == nullptr || next.socket->state() != QLocalSocket::ConnectedState)
                continue;

            if (mScreenLocked) {
                SPinentryResult lockedResult;
                lockedResult.requestId = next.request.requestId;
                lockedResult.status    = EPromptStatus::Locked;
                sendResultAndClose(next.socket, lockedResult);
                continue;
            }

            mActivePrompt = std::move(next);
            if (mQualityScore != 0) {
                mQualityScore = 0;
                Q_EMIT qualityScoreChanged();
            }

            if (mActivePrompt->request.timeoutSeconds > 0)
                mTimeoutTimer->start(mActivePrompt->request.timeoutSeconds * 1000);
            else
                mTimeoutTimer->stop();

            Q_EMIT promptChanged();
            Q_EMIT promptOpened();
            return;
        }
    }

    void CPinentryManager::completeActivePrompt(SPinentryResult&& result) {
        if (!mActivePrompt)
            return;

        mTimeoutTimer->stop();
        QLocalSocket* client = mActivePrompt->socket;
        mActivePrompt.reset();

        if (mQualityScore != 0) {
            mQualityScore = 0;
            Q_EMIT qualityScoreChanged();
        }

        if (client != nullptr)
            sendResultAndClose(client, result);

        Q_EMIT promptChanged();
        Q_EMIT promptClosed();
        activateNextPrompt();
    }

    void CPinentryManager::sendResultAndClose(QLocalSocket* client, const SPinentryResult& result) {
        if (client == nullptr)
            return;

        sendFrameToClient(client, serializeResultMessage(result));
        client->disconnectFromServer();
    }

    void CPinentryManager::sendFrameToClient(QLocalSocket* client, const QJsonObject& object) {
        if (client == nullptr || client->state() != QLocalSocket::ConnectedState)
            return;

        auto frame = encodeFrame(object);
        if (!frame)
            return;
        CScopedByteArrayWipe frameWipe(*frame);
        client->write(*frame);
        client->flush();
    }

    void CPinentryManager::abortAllPromptsLocked() {
        while (!mQueue.empty()) {
            SPendingPrompt queued = std::move(mQueue.front());
            mQueue.pop_front();
            if (queued.socket == nullptr)
                continue;
            SPinentryResult lockedResult;
            lockedResult.requestId = queued.request.requestId;
            lockedResult.status    = EPromptStatus::Locked;
            sendResultAndClose(queued.socket, lockedResult);
        }

        if (mActivePrompt) {
            SPinentryResult lockedResult;
            lockedResult.requestId = mActivePrompt->request.requestId;
            lockedResult.status    = EPromptStatus::Locked;
            completeActivePrompt(std::move(lockedResult));
        }
    }

    void CPinentryManager::onTimeoutExpired() {
        if (!mActivePrompt)
            return;

        SPinentryResult timeoutResult;
        timeoutResult.requestId = mActivePrompt->request.requestId;
        timeoutResult.status    = EPromptStatus::Timeout;
        completeActivePrompt(std::move(timeoutResult));
    }

} // namespace vast::pinentry
