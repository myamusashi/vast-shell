#include "SharePickerAdaptor.hpp"
#include "SharePickerManager.hpp"

#include <qdbusmessage.h>
#include <qdebug.h>

namespace vast {

    CSharePickerAdaptor::CSharePickerAdaptor(CSharePickerManager* manager) : QDBusAbstractAdaptor(manager), mManager(manager) {
        setAutoRelaySignals(false);
    }

    QString CSharePickerAdaptor::Pick(const QVariantMap& request) {
        if (mManager == nullptr || !mManager->calledFromDBus()) {
            qWarning() << "[Vast.Portal] SharePicker.Pick ignored: not called from D-Bus";
            return {};
        }

        mManager->setDelayedReply(true);
        const QDBusMessage msg = mManager->message();
        if (msg.type() == QDBusMessage::InvalidMessage) {
            qWarning() << "[Vast.Portal] SharePicker.Pick received invalid D-Bus message";
            return {};
        }

        mManager->handlePick(request, msg);
        return {};
    }

    void CSharePickerAdaptor::Cancel() {
        if (mManager == nullptr || !mManager->calledFromDBus())
            return;

        mManager->handleRemoteCancel(mManager->message().service());
    }

} // namespace vast
