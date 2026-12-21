#pragma once

#include <cstdint>
#include <expected>
#include <optional>

#include <qbytearray.h>
#include <qbytearrayview.h>
#include <qjsonobject.h>
#include <qstring.h>

#include "SecureWipe.hpp"

namespace vast::pinentry {

    inline constexpr quint32 K_PINENTRY_PROTOCOL_VERSION = 1U;
    inline constexpr quint32 K_PINENTRY_MAX_FRAME_BYTES  = 64U * 1024U;

    // libgpg-error codes with source = GPG_ERR_SOURCE_PINENTRY (5 << 24)
    // and GPG_ERR_SOURCE_ASSUAN (32 << 24).
    inline constexpr int K_GPG_ERR_GENERAL       = 83886081;
    inline constexpr int K_GPG_ERR_TIMEOUT       = 83886142;
    inline constexpr int K_GPG_ERR_CANCELED      = 83886179;
    inline constexpr int K_GPG_ERR_NOT_CONFIRMED = 83886194;
    inline constexpr int K_GPG_ERR_UNKNOWN_CMD   = 536871187;

    enum class EPromptMode : std::uint8_t {
        Pin,
        Confirm,
        Message,
        Notice,
    };

    enum class EPromptSource : std::uint8_t {
        Gpg,
        Ssh,
    };

    enum class EPromptStatus : std::uint8_t {
        Ok,
        Canceled,
        NotConfirmed,
        Timeout,
        Locked,
        Error,
    };

    struct SPinentryRequest {
        QString       requestId;
        EPromptSource source = EPromptSource::Gpg;
        EPromptMode   mode   = EPromptMode::Pin;
        QString       title;
        QString       description;
        QString       prompt;
        QString       error;
        QString       okLabel;
        QString       cancelLabel;
        QString       notOkLabel;
        bool          oneButton = false;
        QString       repeatPrompt;
        QString       repeatError;
        bool          qualityBar = false;
        QString       qualityTooltip;
        QString       genpinLabel;
        QString       genpinTooltip;
        int           timeoutSeconds = 0;
        QString       keyInfo;

        bool          operator==(const SPinentryRequest& other) const = default;
    };

    struct SPinentryResult {
        QString       requestId;
        EPromptStatus status = EPromptStatus::Canceled;
        QByteArray    pinUtf8;
        bool          repeated = false;
        QString       errorMessage;

        SPinentryResult() = default;
        ~SPinentryResult() {
            cleanseByteArray(pinUtf8);
        }

        SPinentryResult(const SPinentryResult&)            = delete;
        SPinentryResult& operator=(const SPinentryResult&) = delete;

        SPinentryResult(SPinentryResult&& other) noexcept :
            requestId(std::move(other.requestId)), status(other.status), pinUtf8(std::move(other.pinUtf8)), repeated(other.repeated), errorMessage(std::move(other.errorMessage)) {
            other.status   = EPromptStatus::Canceled;
            other.repeated = false;
        }

        SPinentryResult& operator=(SPinentryResult&& other) noexcept {
            if (this != &other) {
                cleanseByteArray(pinUtf8);
                requestId      = std::move(other.requestId);
                status         = other.status;
                pinUtf8        = std::move(other.pinUtf8);
                repeated       = other.repeated;
                errorMessage   = std::move(other.errorMessage);
                other.status   = EPromptStatus::Canceled;
                other.repeated = false;
            }
            return *this;
        }
    };

    class CFrameDecoder {
      public:
        CFrameDecoder() = default;
        ~CFrameDecoder();

        CFrameDecoder(const CFrameDecoder&)                                                         = delete;
        CFrameDecoder& operator=(const CFrameDecoder&)                                              = delete;
        CFrameDecoder(CFrameDecoder&&)                                                              = delete;
        CFrameDecoder&                                                   operator=(CFrameDecoder&&) = delete;

        void                                                             append(QByteArrayView chunk);
        [[nodiscard]] std::expected<std::optional<QJsonObject>, QString> takeNextMessage();
        void                                                             clear() noexcept;

      private:
        QByteArray mBuffer;
    };

    [[nodiscard]] QString                                  defaultSocketPath();

    [[nodiscard]] QString                                  promptModeToString(EPromptMode mode);
    [[nodiscard]] std::optional<EPromptMode>               promptModeFromString(QStringView value);
    [[nodiscard]] QString                                  promptSourceToString(EPromptSource source);
    [[nodiscard]] std::optional<EPromptSource>             promptSourceFromString(QStringView value);
    [[nodiscard]] QString                                  promptStatusToString(EPromptStatus status);
    [[nodiscard]] std::optional<EPromptStatus>             promptStatusFromString(QStringView value);

    [[nodiscard]] QString                                  sanitizeDisplayText(const QString& input);
    [[nodiscard]] QString                                  stripAcceleratorMnemonic(const QString& input);

    [[nodiscard]] QByteArray                               percentDecodeAssuan(QByteArrayView input);
    [[nodiscard]] QByteArray                               percentEncodeAssuanData(QByteArrayView input);

    [[nodiscard]] std::expected<QByteArray, QString>       encodeFrame(const QJsonObject& object);

    [[nodiscard]] QJsonObject                              serializeOpenMessage(const SPinentryRequest& request);
    [[nodiscard]] std::expected<SPinentryRequest, QString> deserializeOpenMessage(const QJsonObject& object);

    [[nodiscard]] QJsonObject                              serializeResultMessage(const SPinentryResult& result);
    [[nodiscard]] std::expected<SPinentryResult, QString>  deserializeResultMessage(const QJsonObject& object);

    [[nodiscard]] QJsonObject                              serializeQualityQuery(const QString& requestId, const QString& pin);
    [[nodiscard]] QJsonObject                              serializeQualityResult(const QString& requestId, int score);
    [[nodiscard]] QJsonObject                              serializeGenPinQuery(const QString& requestId);
    [[nodiscard]] QJsonObject                              serializeGenPinResult(const QString& requestId, const QString& pin);
    [[nodiscard]] QJsonObject                              serializeCancelMessage(const QString& requestId);

} // namespace vast::pinentry
