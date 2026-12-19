#pragma once

#include <qdbusconnection.h>
#include <qdbuscontext.h>
#include <qdbusmessage.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qvariant.h>

#include <optional>

class QDBusServiceWatcher;

namespace vast {

    class CSharePickerAdaptor;

    /// QML singleton (`Vast.Portal.SharePickerManager`) serving XDPH custom share picker
    /// requests over session D-Bus (`org.vast.Shell.SharePicker`).
    /// Ownership: instantiated and owned by the QML engine (or caller-supplied parent `QObject*`);
    /// child `CSharePickerAdaptor` and `QDBusServiceWatcher` are Qt-parented to `this`.
    class CSharePickerManager : public QObject, public QDBusContext {
        Q_OBJECT
        QML_NAMED_ELEMENT(SharePickerManager)
        QML_SINGLETON

        Q_PROPERTY(bool active READ active NOTIFY activeChanged)
        Q_PROPERTY(bool hasPendingRequest READ hasPendingRequest NOTIFY requestChanged)
        Q_PROPERTY(bool allowTokenByDefault READ allowTokenByDefault NOTIFY requestChanged)
        Q_PROPERTY(bool workspacesSupported READ workspacesSupported NOTIFY requestChanged)
        Q_PROPERTY(QVariantList windows READ windows NOTIFY requestChanged)
        Q_PROPERTY(QVariantList outputs READ outputs NOTIFY requestChanged)
        Q_PROPERTY(QVariantList workspaces READ workspaces NOTIFY requestChanged)

      public:
        /// \p bus is injectable so tests can supply a private D-Bus daemon.
        explicit CSharePickerManager(QObject* parent = nullptr, QDBusConnection bus = QDBusConnection::sessionBus());
        ~CSharePickerManager() override;

        CSharePickerManager(const CSharePickerManager&)             = delete;
        CSharePickerManager& operator=(const CSharePickerManager&)  = delete;
        CSharePickerManager(CSharePickerManager&&)                  = delete;
        CSharePickerManager&       operator=(CSharePickerManager&&) = delete;

        [[nodiscard]] bool         active() const noexcept;
        [[nodiscard]] bool         hasPendingRequest() const noexcept;
        [[nodiscard]] bool         allowTokenByDefault() const noexcept;
        [[nodiscard]] bool         workspacesSupported() const noexcept;
        [[nodiscard]] QVariantList windows() const;
        [[nodiscard]] QVariantList outputs() const;
        [[nodiscard]] QVariantList workspaces() const;

        Q_INVOKABLE void           selectScreen(const QString& outputName, bool allowToken);
        Q_INVOKABLE void           selectWindow(quint32 handleLo, bool allowToken);
        Q_INVOKABLE void           selectWorkspace(const QString& trackerId, const QString& name, bool allowToken);
        Q_INVOKABLE void           selectRegion(const QString& outputName, int x, int y, int width, int height, bool allowToken);
        Q_INVOKABLE void           cancel();

        // Invoked by CSharePickerAdaptor
        void handlePick(const QVariantMap& request, const QDBusMessage& message);
        void handleRemoteCancel(const QString& sender);

      Q_SIGNALS:
        void activeChanged();
        void requestChanged();
        void requestOpened();
        void requestClosed();

      private:
        void                        registerService();
        void                        completeWithSelection(const QString& selection);
        void                        completeWithError(const QString& errorMessage);
        void                        clearPendingState();
        void                        watchPendingSender(const QString& sender);
        void                        unwatchPendingSender();
        void                        onSenderUnregistered(const QString& serviceName);

        QDBusConnection             mBus;
        CSharePickerAdaptor*        mAdaptor{nullptr};
        QDBusServiceWatcher*        mSenderWatcher{nullptr};
        bool                        mActive{false};

        std::optional<QDBusMessage> mPendingMessage;
        QString                     mPendingSender;
        bool                        mAllowTokenByDefault{false};
        QVariantList                mWindows;
        QVariantList                mOutputs;
        QVariantList                mWorkspaces;
    };

} // namespace vast
