#pragma once

#include "VpnTypes.hpp"

#include <qbytearray.h>
#include <qobject.h>
#include <qstring.h>

#include <optional>

namespace vast {

    class CAsyncCliRunner;

    // Async controller for Tailscale VPN node status and up/down toggling.
    // QObject-derived; owned by CExternalVpnBackend via Qt parent-child hierarchy.
    class CTailscaleVpnClient final : public QObject {
        Q_OBJECT

      public:
        explicit CTailscaleVpnClient(QObject* parent = nullptr, QString binaryName = QStringLiteral("tailscale"));
        ~CTailscaleVpnClient() override                            = default;
        CTailscaleVpnClient(const CTailscaleVpnClient&)            = delete;
        CTailscaleVpnClient& operator=(const CTailscaleVpnClient&) = delete;
        CTailscaleVpnClient(CTailscaleVpnClient&&)                 = delete;
        CTailscaleVpnClient&      operator=(CTailscaleVpnClient&&) = delete;

        [[nodiscard]] static bool parseStatusJson(const QByteArray& raw, EVpnState& stateOut, QString& ipv4Out, QString& ipv6Out, QString& selfNameOut, QString& errorOut);
        [[nodiscard]] static bool isPermissionDeniedError(const QString& message);

        [[nodiscard]] bool        available() const noexcept;
        [[nodiscard]] std::optional<SVpnProfile> profile() const;

        void                                     detectBinary();
        void                                     refresh();
        void                                     connectTailscale();
        void                                     disconnectTailscale();

      Q_SIGNALS:
        void availabilityChanged();
        void stateChanged();
        void operationSucceeded(const QString& action, const QString& profileId, const QString& detail);
        void operationFailed(const QString& action, const QString& profileId, const QString& errorMessage);

      private:
        void                         runCommand(const QStringList& args, const QString& action, bool allowElevation);
        void                         runElevatedCommand(const QStringList& args, const QString& action);
        [[nodiscard]] static QString resolvePkexecExecutable();

        QString                      mBinaryName;
        QString                      mExecutable;
        CAsyncCliRunner*             mRunner{nullptr};
        bool                         mAvailable{false};
        bool                         mBusy{false};
        EVpnState                    mState{EVpnState::Disconnected};
        QString                      mIpv4;
        QString                      mIpv6;
        QString                      mSelfName;
        QString                      mError;
    };

} // namespace vast
