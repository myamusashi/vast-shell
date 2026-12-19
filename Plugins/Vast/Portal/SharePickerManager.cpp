#include "SharePickerManager.hpp"
#include "SharePickerAdaptor.hpp"
#include "SharePickerProtocol.hpp"

#include <qdbuserror.h>
#include <qdbusservicewatcher.h>
#include <qdebug.h>

#include <utility>

namespace vast {

    CSharePickerManager::CSharePickerManager(QObject* parent, QDBusConnection bus) :
        QObject(parent), mBus(std::move(bus)), mAdaptor(new CSharePickerAdaptor(this)), mSenderWatcher(new QDBusServiceWatcher(this)) {
        mSenderWatcher->setConnection(mBus);
        mSenderWatcher->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
        connect(mSenderWatcher, &QDBusServiceWatcher::serviceUnregistered, this, &CSharePickerManager::onSenderUnregistered);

        registerService();
    }

    CSharePickerManager::~CSharePickerManager() {
        if (mPendingMessage.has_value() && mBus.isConnected()) {
            mBus.send(mPendingMessage->createErrorReply(QLatin1String(K_SHARE_PICKER_CANCELLED), QStringLiteral("Share picker shut down")));
            mPendingMessage.reset();
        }
        unwatchPendingSender();
        if (mActive && mBus.isConnected()) {
            mBus.unregisterService(QLatin1String(K_SHARE_PICKER_SERVICE));
            mBus.unregisterObject(QLatin1String(K_SHARE_PICKER_PATH));
        }
    }

    bool CSharePickerManager::active() const noexcept {
        return mActive;
    }

    bool CSharePickerManager::hasPendingRequest() const noexcept {
        return mPendingMessage.has_value();
    }

    bool CSharePickerManager::allowTokenByDefault() const noexcept {
        return mAllowTokenByDefault;
    }

    bool CSharePickerManager::workspacesSupported() const noexcept {
        return !mWorkspaces.isEmpty();
    }

    QVariantList CSharePickerManager::windows() const {
        return mWindows;
    }

    QVariantList CSharePickerManager::outputs() const {
        return mOutputs;
    }

    QVariantList CSharePickerManager::workspaces() const {
        return mWorkspaces;
    }

    void CSharePickerManager::registerService() {
        if (!mBus.isConnected()) {
            qWarning() << "[Vast.Portal] SharePickerManager: session bus not connected";
            return;
        }

        const QString objectPath = QString::fromLatin1(K_SHARE_PICKER_PATH);
        if (!mBus.registerObject(objectPath, this)) {
            mBus.unregisterObject(objectPath);
            if (!mBus.registerObject(objectPath, this)) {
                qWarning() << "[Vast.Portal] SharePickerManager: registerObject failed:" << mBus.lastError().message();
                return;
            }
        }

        const QString serviceName = QString::fromLatin1(K_SHARE_PICKER_SERVICE);
        if (!mBus.registerService(serviceName)) {
            qWarning() << "[Vast.Portal] SharePickerManager: registerService failed:" << mBus.lastError().message();
            mBus.unregisterObject(objectPath);
            return;
        }

        mActive = true;
        Q_EMIT activeChanged();
    }

    void CSharePickerManager::watchPendingSender(const QString& sender) {
        unwatchPendingSender();
        mPendingSender = sender;
        if (!mPendingSender.isEmpty())
            mSenderWatcher->addWatchedService(mPendingSender);
    }

    void CSharePickerManager::unwatchPendingSender() {
        if (!mPendingSender.isEmpty()) {
            mSenderWatcher->removeWatchedService(mPendingSender);
            mPendingSender.clear();
        }
    }

    void CSharePickerManager::clearPendingState() {
        unwatchPendingSender();
        mPendingMessage.reset();
        mAllowTokenByDefault = false;
        mWindows.clear();
        mOutputs.clear();
        mWorkspaces.clear();
    }

    void CSharePickerManager::handlePick(const QVariantMap& request, const QDBusMessage& message) {
        if (mPendingMessage.has_value()) {
            const QDBusMessage superseded = std::move(*mPendingMessage);
            clearPendingState();
            if (mBus.isConnected())
                mBus.send(superseded.createErrorReply(QLatin1String(K_SHARE_PICKER_CANCELLED), QStringLiteral("Superseded by a newer share picker request")));
            Q_EMIT requestClosed();
        }

        const SSharePickerPayload payload = parseSharePickerRequest(request);
        mPendingMessage                   = message;
        mAllowTokenByDefault              = payload.allowTokenByDefault;
        mWindows                          = windowsToVariantList(payload.windows);
        mOutputs                          = outputsToVariantList(payload.outputs);
        mWorkspaces                       = workspacesToVariantList(payload.workspaces);

        watchPendingSender(message.service());
        Q_EMIT requestChanged();
        Q_EMIT requestOpened();
    }

    void CSharePickerManager::handleRemoteCancel(const QString& sender) {
        if (!mPendingMessage.has_value())
            return;
        if (!mPendingSender.isEmpty() && !sender.isEmpty() && sender != mPendingSender)
            return;
        completeWithError(QStringLiteral("Cancelled by caller"));
    }

    void CSharePickerManager::onSenderUnregistered(const QString& serviceName) {
        if (!mPendingMessage.has_value() || serviceName != mPendingSender)
            return;

        qInfo() << "[Vast.Portal] SharePicker caller disconnected:" << serviceName;
        clearPendingState();
        Q_EMIT requestChanged();
        Q_EMIT requestClosed();
    }

    void CSharePickerManager::completeWithSelection(const QString& selection) {
        if (!mPendingMessage.has_value())
            return;

        if (selection.isEmpty()) {
            qWarning() << "[Vast.Portal] SharePicker ignored empty or invalid selection";
            return;
        }

        const QDBusMessage pending = std::move(*mPendingMessage);
        clearPendingState();
        if (mBus.isConnected())
            mBus.send(pending.createReply(QVariant::fromValue(selection)));

        Q_EMIT requestChanged();
        Q_EMIT requestClosed();
    }

    void CSharePickerManager::completeWithError(const QString& errorMessage) {
        if (!mPendingMessage.has_value())
            return;

        const QDBusMessage pending = std::move(*mPendingMessage);
        clearPendingState();
        if (mBus.isConnected())
            mBus.send(pending.createErrorReply(QLatin1String(K_SHARE_PICKER_CANCELLED), errorMessage));

        Q_EMIT requestChanged();
        Q_EMIT requestClosed();
    }

    void CSharePickerManager::selectScreen(const QString& outputName, bool allowToken) {
        completeWithSelection(formatScreenSelection(outputName, allowToken));
    }

    void CSharePickerManager::selectWindow(quint32 handleLo, bool allowToken) {
        completeWithSelection(formatWindowSelection(handleLo, allowToken));
    }

    void CSharePickerManager::selectWorkspace(const QString& trackerId, const QString& name, bool allowToken) {
        bool          ok     = false;
        const quint64 parsed = trackerId.trimmed().toULongLong(&ok, 10);
        completeWithSelection(formatWorkspaceSelection(ok ? parsed : 0ULL, name, allowToken));
    }

    void CSharePickerManager::selectRegion(const QString& outputName, int x, int y, int width, int height, bool allowToken) {
        completeWithSelection(formatRegionSelection(outputName, x, y, width, height, allowToken));
    }

    void CSharePickerManager::cancel() {
        completeWithError(QStringLiteral("Cancelled by user"));
    }

} // namespace vast
