#pragma once

#include <deque>
#include <map>
#include <memory>
#include <optional>
#include <sys/types.h>

#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>

#include "PinentryProtocol.hpp"

class QLocalServer;
class QLocalSocket;
class QTimer;

namespace vast::pinentry {

    /// QML singleton (`Vast.Pinentry.PinentryManager`) serving GPG Pinentry and
    /// OpenSSH askpass prompts over a private `0600` Unix domain socket.
    ///
    /// Ownership: instantiated and owned by the QML engine (or caller-supplied parent
    /// in tests). Child `QLocalServer`, `QTimer`, and accepted `QLocalSocket` objects
    /// are Qt-parented to `this` / `mServer` and never wrapped in smart pointers.
    class CPinentryManager : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(PinentryManager)
        QML_SINGLETON

        Q_PROPERTY(bool active READ active NOTIFY activeChanged)
        Q_PROPERTY(bool screenLocked READ screenLocked NOTIFY screenLockedChanged)
        Q_PROPERTY(bool hasPendingPrompt READ hasPendingPrompt NOTIFY promptChanged)
        Q_PROPERTY(QString requestId READ requestId NOTIFY promptChanged)
        Q_PROPERTY(QString source READ source NOTIFY promptChanged)
        Q_PROPERTY(QString mode READ mode NOTIFY promptChanged)
        Q_PROPERTY(QString title READ title NOTIFY promptChanged)
        Q_PROPERTY(QString description READ description NOTIFY promptChanged)
        Q_PROPERTY(QString promptLabel READ promptLabel NOTIFY promptChanged)
        Q_PROPERTY(QString errorText READ errorText NOTIFY promptChanged)
        Q_PROPERTY(QString okLabel READ okLabel NOTIFY promptChanged)
        Q_PROPERTY(QString cancelLabel READ cancelLabel NOTIFY promptChanged)
        Q_PROPERTY(QString notOkLabel READ notOkLabel NOTIFY promptChanged)
        Q_PROPERTY(bool oneButton READ oneButton NOTIFY promptChanged)
        Q_PROPERTY(QString repeatPrompt READ repeatPrompt NOTIFY promptChanged)
        Q_PROPERTY(QString repeatError READ repeatError NOTIFY promptChanged)
        Q_PROPERTY(bool qualityBarEnabled READ qualityBarEnabled NOTIFY promptChanged)
        Q_PROPERTY(QString qualityTooltip READ qualityTooltip NOTIFY promptChanged)
        Q_PROPERTY(int qualityScore READ qualityScore NOTIFY qualityScoreChanged)
        Q_PROPERTY(QString genpinLabel READ genpinLabel NOTIFY promptChanged)
        Q_PROPERTY(QString genpinTooltip READ genpinTooltip NOTIFY promptChanged)
        Q_PROPERTY(int timeoutMs READ timeoutMs NOTIFY promptChanged)

      public:
        explicit CPinentryManager(QObject* parent = nullptr);
        /// Injectable socket path constructor for unit tests.
        CPinentryManager(QString socketPath, bool autoStart, QObject* parent = nullptr);
        ~CPinentryManager() override;

        CPinentryManager(const CPinentryManager&)                                        = delete;
        CPinentryManager& operator=(const CPinentryManager&)                             = delete;
        CPinentryManager(CPinentryManager&&)                                             = delete;
        CPinentryManager&                                  operator=(CPinentryManager&&) = delete;

        [[nodiscard]] bool                                 start();
        void                                               stop();
        [[nodiscard]] QString                              socketPath() const;

        [[nodiscard]] bool                                 active() const noexcept;
        [[nodiscard]] bool                                 screenLocked() const noexcept;
        [[nodiscard]] bool                                 hasPendingPrompt() const noexcept;
        [[nodiscard]] QString                              requestId() const;
        [[nodiscard]] QString                              source() const;
        [[nodiscard]] QString                              mode() const;
        [[nodiscard]] QString                              title() const;
        [[nodiscard]] QString                              description() const;
        [[nodiscard]] QString                              promptLabel() const;
        [[nodiscard]] QString                              errorText() const;
        [[nodiscard]] QString                              okLabel() const;
        [[nodiscard]] QString                              cancelLabel() const;
        [[nodiscard]] QString                              notOkLabel() const;
        [[nodiscard]] bool                                 oneButton() const noexcept;
        [[nodiscard]] QString                              repeatPrompt() const;
        [[nodiscard]] QString                              repeatError() const;
        [[nodiscard]] bool                                 qualityBarEnabled() const noexcept;
        [[nodiscard]] QString                              qualityTooltip() const;
        [[nodiscard]] int                                  qualityScore() const noexcept;
        [[nodiscard]] QString                              genpinLabel() const;
        [[nodiscard]] QString                              genpinTooltip() const;
        [[nodiscard]] int                                  timeoutMs() const noexcept;

        Q_INVOKABLE void                                   submitPin(const QString& pin, bool repeated = false);
        Q_INVOKABLE void                                   confirmOk();
        Q_INVOKABLE void                                   confirmNotOk();
        Q_INVOKABLE void                                   cancel();
        Q_INVOKABLE void                                   requestQuality(const QString& pin);
        Q_INVOKABLE void                                   requestGeneratePin();
        Q_INVOKABLE void                                   touchActivity();
        Q_INVOKABLE void                                   setScreenLocked(bool locked);

        [[nodiscard]] static std::expected<uid_t, QString> readPeerUid(int socketDescriptor);

      Q_SIGNALS:
        void activeChanged();
        void screenLockedChanged();
        void promptChanged();
        void promptOpened();
        void promptClosed();
        void qualityScoreChanged();
        void generatedPinReceived(const QString& pin);
        void activityTouched();

      private:
        struct SClientState {
            CFrameDecoder decoder;
        };

        struct SPendingPrompt {
            QLocalSocket*    socket = nullptr;
            SPinentryRequest request;
        };

        void                                                   onNewConnection();
        void                                                   onClientReadyRead(QLocalSocket* client);
        void                                                   onClientDisconnected(QLocalSocket* client);
        void                                                   handleClientMessage(QLocalSocket* client, const QJsonObject& message);

        void                                                   activateNextPrompt();
        void                                                   completeActivePrompt(const SPinentryResult& result);
        static void                                            sendResultAndClose(QLocalSocket* client, const SPinentryResult& result);
        static void                                            sendFrameToClient(QLocalSocket* client, const QJsonObject& object);
        void                                                   abortAllPromptsLocked();
        void                                                   onTimeoutExpired();

        QString                                                mSocketPath;
        QLocalServer*                                          mServer       = nullptr;
        QTimer*                                                mTimeoutTimer = nullptr;
        bool                                                   mActive       = false;
        bool                                                   mScreenLocked = false;
        int                                                    mQualityScore = 0;

        std::map<QLocalSocket*, std::unique_ptr<SClientState>> mConnections;
        std::deque<SPendingPrompt>                             mQueue;
        std::optional<SPendingPrompt>                          mActivePrompt;
    };

} // namespace vast::pinentry
