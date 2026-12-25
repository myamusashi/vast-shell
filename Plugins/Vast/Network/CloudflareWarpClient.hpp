#pragma once

#include "VpnTypes.hpp"

#include <qbytearray.h>
#include <qobject.h>
#include <qstring.h>

#include <optional>

namespace vast {

    class CAsyncCliRunner;

    // Async controller for Cloudflare WARP (`1.1.1.1`) via `warp-cli`.
    // QObject-derived; owned by CExternalVpnBackend via Qt parent-child hierarchy.
    class CCloudflareWarpClient final : public QObject {
        Q_OBJECT

      public:
        explicit CCloudflareWarpClient(QObject* parent = nullptr, QString binaryName = QStringLiteral("warp-cli"));
        ~CCloudflareWarpClient() override                                           = default;
        CCloudflareWarpClient(const CCloudflareWarpClient&)                         = delete;
        CCloudflareWarpClient& operator=(const CCloudflareWarpClient&)              = delete;
        CCloudflareWarpClient(CCloudflareWarpClient&&)                              = delete;
        CCloudflareWarpClient&                   operator=(CCloudflareWarpClient&&) = delete;

        [[nodiscard]] static bool                parseStatusOutput(const QByteArray& raw, EVpnState& stateOut, QString& detailOut);
        [[nodiscard]] static QString             parseModeOutput(const QByteArray& raw);
        [[nodiscard]] static QString             normalizeMode(const QString& rawMode);

        [[nodiscard]] bool                       available() const noexcept;
        [[nodiscard]] QString                    mode() const;
        [[nodiscard]] std::optional<SVpnProfile> profile() const;

        void                                     setDaemonState(bool present, bool active);
        void                                     detectBinary();
        void                                     refresh();
        void                                     connectWarp();
        void                                     disconnectWarp();
        void                                     setMode(const QString& mode);

      Q_SIGNALS:
        void availabilityChanged();
        void stateChanged();
        void modeChanged(const QString& mode);
        void operationSucceeded(const QString& action, const QString& profileId, const QString& detail);
        void operationFailed(const QString& action, const QString& profileId, const QString& errorMessage);

      private:
        void             runCommand(const QStringList& args, const QString& action);
        void             refreshStatus();
        void             refreshMode();

        QString          mBinaryName;
        QString          mExecutable;
        CAsyncCliRunner* mRunner{nullptr};
        bool             mAvailable{false};
        bool             mServicePresent{false};
        bool             mServiceActive{true};
        bool             mBusy{false};
        EVpnState        mState{EVpnState::Disconnected};
        QString          mMode{QStringLiteral("warp")};
        QString          mError;
    };

} // namespace vast
