#include "PinentryProtocol.hpp"

#include <qdir.h>
#include <qjsondocument.h>
#include <qjsonparseerror.h>
#include <qstringview.h>

#include <cstddef>
#include <span>
#include <string_view>
#include <unistd.h>
#include <utility>

namespace vast::pinentry {

    namespace {

        int hexDigitValue(char ch) noexcept {
            if (ch >= '0' && ch <= '9')
                return ch - '0';
            if (ch >= 'a' && ch <= 'f')
                return 10 + (ch - 'a');
            if (ch >= 'A' && ch <= 'F')
                return 10 + (ch - 'A');
            return -1;
        }

        char upperHexDigit(unsigned int nibble) noexcept {
            static constexpr std::string_view kHex = "0123456789ABCDEF";
            return kHex[nibble & 0x0FU];
        }

    } // namespace

    CFrameDecoder::~CFrameDecoder() {
        clear();
    }

    void CFrameDecoder::append(QByteArrayView chunk) {
        if (!chunk.isEmpty())
            mBuffer.append(chunk.data(), chunk.size());
    }

    std::expected<std::optional<QJsonObject>, QString> CFrameDecoder::takeNextMessage() {
        if (mBuffer.size() < 4)
            return std::optional<QJsonObject>{std::nullopt};

        const auto    bytes       = std::as_bytes(std::span<const char>(mBuffer.constData(), 4));
        const quint32 frameLength = (std::to_integer<quint32>(bytes[0]) << 24U) | (std::to_integer<quint32>(bytes[1]) << 16U) | (std::to_integer<quint32>(bytes[2]) << 8U) |
            std::to_integer<quint32>(bytes[3]);

        if (frameLength == 0 || frameLength > K_PINENTRY_MAX_FRAME_BYTES) {
            clear();
            return std::unexpected(QStringLiteral("Invalid pinentry IPC frame length: %1").arg(frameLength));
        }

        const qsizetype totalSize = 4 + static_cast<qsizetype>(frameLength);
        if (mBuffer.size() < totalSize)
            return std::optional<QJsonObject>{std::nullopt};

        QByteArray                 payload = mBuffer.mid(4, static_cast<qsizetype>(frameLength));
        const CScopedByteArrayWipe payloadWipe(payload);

        // Wipe consumed prefix in-place before shifting/removing so secrets do not linger in capacity.
        cleanseMemory(mBuffer.data(), static_cast<std::size_t>(totalSize));
        mBuffer.remove(0, totalSize);

        QJsonParseError     parseError{};
        const QJsonDocument doc = QJsonDocument::fromJson(payload, &parseError);
        if (parseError.error != QJsonParseError::NoError || !doc.isObject())
            return std::unexpected(QStringLiteral("Invalid pinentry IPC JSON payload: %1").arg(parseError.errorString()));

        return std::optional<QJsonObject>{doc.object()};
    }

    void CFrameDecoder::clear() noexcept {
        cleanseByteArray(mBuffer);
    }

    QString defaultSocketPath() {
        const QString runtimeDir = qEnvironmentVariable("XDG_RUNTIME_DIR");
        if (!runtimeDir.isEmpty())
            return QDir(runtimeDir).filePath(QStringLiteral("vast-shell/pinentry.sock"));
        return QStringLiteral("/tmp/vast-shell-%1/pinentry.sock").arg(static_cast<qulonglong>(::geteuid()));
    }

    QString promptModeToString(EPromptMode mode) {
        switch (mode) {
            case EPromptMode::Pin: return QStringLiteral("pin");
            case EPromptMode::Confirm: return QStringLiteral("confirm");
            case EPromptMode::Message: return QStringLiteral("message");
            case EPromptMode::Notice: return QStringLiteral("notice");
        }
        return QStringLiteral("pin");
    }

    std::optional<EPromptMode> promptModeFromString(QStringView value) {
        if (value == u"pin")
            return EPromptMode::Pin;
        if (value == u"confirm")
            return EPromptMode::Confirm;
        if (value == u"message")
            return EPromptMode::Message;
        if (value == u"notice")
            return EPromptMode::Notice;
        return std::nullopt;
    }

    QString promptSourceToString(EPromptSource source) {
        switch (source) {
            case EPromptSource::Gpg: return QStringLiteral("gpg");
            case EPromptSource::Ssh: return QStringLiteral("ssh");
        }
        return QStringLiteral("gpg");
    }

    std::optional<EPromptSource> promptSourceFromString(QStringView value) {
        if (value == u"gpg")
            return EPromptSource::Gpg;
        if (value == u"ssh")
            return EPromptSource::Ssh;
        return std::nullopt;
    }

    QString promptStatusToString(EPromptStatus status) {
        switch (status) {
            case EPromptStatus::Ok: return QStringLiteral("ok");
            case EPromptStatus::Canceled: return QStringLiteral("canceled");
            case EPromptStatus::NotConfirmed: return QStringLiteral("not_confirmed");
            case EPromptStatus::Timeout: return QStringLiteral("timeout");
            case EPromptStatus::Locked: return QStringLiteral("locked");
            case EPromptStatus::Error: return QStringLiteral("error");
        }
        return QStringLiteral("error");
    }

    std::optional<EPromptStatus> promptStatusFromString(QStringView value) {
        if (value == u"ok")
            return EPromptStatus::Ok;
        if (value == u"canceled")
            return EPromptStatus::Canceled;
        if (value == u"not_confirmed")
            return EPromptStatus::NotConfirmed;
        if (value == u"timeout")
            return EPromptStatus::Timeout;
        if (value == u"locked")
            return EPromptStatus::Locked;
        if (value == u"error")
            return EPromptStatus::Error;
        return std::nullopt;
    }

    QString sanitizeDisplayText(const QString& input) {
        QString out;
        out.reserve(input.size());
        for (const QChar ch : input) {
            const ushort code = ch.unicode();
            if (code == 0x0AU || code == 0x09U) {
                out.append(ch);
                continue;
            }
            if (code == 0x0DU)
                continue;
            if (code < 0x20U || code == 0x7FU || (code >= 0x80U && code <= 0x9FU))
                continue;
            out.append(ch);
        }
        return out;
    }

    QString stripAcceleratorMnemonic(const QString& input) {
        QString out;
        out.reserve(input.size());
        for (qsizetype i = 0; i < input.size(); ++i) {
            if (input.at(i) == u'_') {
                if (i + 1 < input.size() && input.at(i + 1) == u'_') {
                    out.append(u'_');
                    ++i;
                }
                continue;
            }
            out.append(input.at(i));
        }
        return sanitizeDisplayText(out);
    }

    QByteArray percentDecodeAssuan(QByteArrayView input) {
        QByteArray out;
        out.reserve(input.size());
        for (qsizetype i = 0; i < input.size(); ++i) {
            if (input.at(i) == '%' && i + 2 < input.size()) {
                const int hi = hexDigitValue(input.at(i + 1));
                const int lo = hexDigitValue(input.at(i + 2));
                if (hi >= 0 && lo >= 0) {
                    out.append(static_cast<char>((hi << 4) | lo));
                    i += 2;
                    continue;
                }
            }
            out.append(input.at(i));
        }
        return out;
    }

    QByteArray percentEncodeAssuanData(QByteArrayView input) {
        QByteArray out;
        out.reserve(input.size() + 8);
        for (qsizetype i = 0; i < input.size(); ++i) {
            const auto byte      = static_cast<unsigned char>(input.at(i));
            const bool leadingSp = (i == 0 && byte == static_cast<unsigned char>(' '));
            const bool mustEscape =
                leadingSp || byte == static_cast<unsigned char>('%') || byte == static_cast<unsigned char>('\r') || byte == static_cast<unsigned char>('\n') || byte == 0U;
            if (mustEscape) {
                out.append('%');
                out.append(upperHexDigit(static_cast<unsigned int>(byte) >> 4U));
                out.append(upperHexDigit(static_cast<unsigned int>(byte)));
            } else {
                out.append(static_cast<char>(byte));
            }
        }
        return out;
    }

    std::expected<QByteArray, QString> encodeFrame(const QJsonObject& object) {
        QByteArray                 payload = QJsonDocument(object).toJson(QJsonDocument::Compact);
        const CScopedByteArrayWipe payloadWipe(payload);

        if (payload.isEmpty() || std::cmp_greater(payload.size(), K_PINENTRY_MAX_FRAME_BYTES))
            return std::unexpected(QStringLiteral("Pinentry IPC frame exceeds maximum size"));

        const auto frameLength = static_cast<quint32>(payload.size());
        QByteArray frame;
        frame.reserve(4 + payload.size());
        frame.append(static_cast<char>((frameLength >> 24U) & 0xFFU));
        frame.append(static_cast<char>((frameLength >> 16U) & 0xFFU));
        frame.append(static_cast<char>((frameLength >> 8U) & 0xFFU));
        frame.append(static_cast<char>(frameLength & 0xFFU));
        frame.append(payload);
        return frame;
    }

    QJsonObject serializeOpenMessage(const SPinentryRequest& request) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("open"));
        obj.insert(QStringLiteral("requestId"), request.requestId);
        obj.insert(QStringLiteral("source"), promptSourceToString(request.source));
        obj.insert(QStringLiteral("mode"), promptModeToString(request.mode));
        obj.insert(QStringLiteral("title"), request.title);
        obj.insert(QStringLiteral("description"), request.description);
        obj.insert(QStringLiteral("prompt"), request.prompt);
        obj.insert(QStringLiteral("error"), request.error);
        obj.insert(QStringLiteral("okLabel"), request.okLabel);
        obj.insert(QStringLiteral("cancelLabel"), request.cancelLabel);
        obj.insert(QStringLiteral("notOkLabel"), request.notOkLabel);
        obj.insert(QStringLiteral("oneButton"), request.oneButton);
        obj.insert(QStringLiteral("repeatPrompt"), request.repeatPrompt);
        obj.insert(QStringLiteral("repeatError"), request.repeatError);
        obj.insert(QStringLiteral("qualityBar"), request.qualityBar);
        obj.insert(QStringLiteral("qualityTooltip"), request.qualityTooltip);
        obj.insert(QStringLiteral("genpinLabel"), request.genpinLabel);
        obj.insert(QStringLiteral("genpinTooltip"), request.genpinTooltip);
        obj.insert(QStringLiteral("timeoutSeconds"), request.timeoutSeconds);
        obj.insert(QStringLiteral("keyInfo"), request.keyInfo);
        return obj;
    }

    std::expected<SPinentryRequest, QString> deserializeOpenMessage(const QJsonObject& object) {
        if (object.value(QStringLiteral("type")).toString() != QStringLiteral("open"))
            return std::unexpected(QStringLiteral("Unexpected pinentry message type"));

        const int version = object.value(QStringLiteral("version")).toInt(0);
        if (std::cmp_not_equal(version, K_PINENTRY_PROTOCOL_VERSION))
            return std::unexpected(QStringLiteral("Unsupported pinentry protocol version: %1").arg(version));

        const auto source = promptSourceFromString(object.value(QStringLiteral("source")).toString());
        if (!source)
            return std::unexpected(QStringLiteral("Invalid pinentry source"));

        const auto mode = promptModeFromString(object.value(QStringLiteral("mode")).toString());
        if (!mode)
            return std::unexpected(QStringLiteral("Invalid pinentry mode"));

        SPinentryRequest request;
        request.requestId      = sanitizeDisplayText(object.value(QStringLiteral("requestId")).toString());
        request.source         = *source;
        request.mode           = *mode;
        request.title          = sanitizeDisplayText(object.value(QStringLiteral("title")).toString());
        request.description    = sanitizeDisplayText(object.value(QStringLiteral("description")).toString());
        request.prompt         = sanitizeDisplayText(object.value(QStringLiteral("prompt")).toString());
        request.error          = sanitizeDisplayText(object.value(QStringLiteral("error")).toString());
        request.okLabel        = stripAcceleratorMnemonic(object.value(QStringLiteral("okLabel")).toString());
        request.cancelLabel    = stripAcceleratorMnemonic(object.value(QStringLiteral("cancelLabel")).toString());
        request.notOkLabel     = stripAcceleratorMnemonic(object.value(QStringLiteral("notOkLabel")).toString());
        request.oneButton      = object.value(QStringLiteral("oneButton")).toBool(false);
        request.repeatPrompt   = sanitizeDisplayText(object.value(QStringLiteral("repeatPrompt")).toString());
        request.repeatError    = sanitizeDisplayText(object.value(QStringLiteral("repeatError")).toString());
        request.qualityBar     = object.value(QStringLiteral("qualityBar")).toBool(false);
        request.qualityTooltip = sanitizeDisplayText(object.value(QStringLiteral("qualityTooltip")).toString());
        request.genpinLabel    = stripAcceleratorMnemonic(object.value(QStringLiteral("genpinLabel")).toString());
        request.genpinTooltip  = sanitizeDisplayText(object.value(QStringLiteral("genpinTooltip")).toString());
        request.timeoutSeconds = qMax(0, object.value(QStringLiteral("timeoutSeconds")).toInt(0));
        request.keyInfo        = sanitizeDisplayText(object.value(QStringLiteral("keyInfo")).toString());
        return request;
    }

    QJsonObject serializeResultMessage(const SPinentryResult& result) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("result"));
        obj.insert(QStringLiteral("requestId"), result.requestId);
        obj.insert(QStringLiteral("status"), promptStatusToString(result.status));
        if (result.status == EPromptStatus::Ok && !result.pinUtf8.isEmpty())
            obj.insert(QStringLiteral("pin"), QString::fromUtf8(result.pinUtf8));
        if (result.repeated)
            obj.insert(QStringLiteral("repeated"), true);
        if (!result.errorMessage.isEmpty())
            obj.insert(QStringLiteral("errorMessage"), result.errorMessage);
        return obj;
    }

    std::expected<SPinentryResult, QString> deserializeResultMessage(const QJsonObject& object) {
        if (object.value(QStringLiteral("type")).toString() != QStringLiteral("result"))
            return std::unexpected(QStringLiteral("Unexpected pinentry result message type"));

        const auto status = promptStatusFromString(object.value(QStringLiteral("status")).toString());
        if (!status)
            return std::unexpected(QStringLiteral("Invalid pinentry result status"));

        SPinentryResult result;
        result.requestId    = object.value(QStringLiteral("requestId")).toString();
        result.status       = *status;
        result.repeated     = object.value(QStringLiteral("repeated")).toBool(false);
        result.errorMessage = object.value(QStringLiteral("errorMessage")).toString();
        if (object.contains(QStringLiteral("pin"))) {
            QString pinText = object.value(QStringLiteral("pin")).toString();
            result.pinUtf8  = pinText.toUtf8();
            cleanseQString(pinText);
        }
        return result;
    }

    QJsonObject serializeQualityQuery(const QString& requestId, const QString& pin) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("quality_query"));
        obj.insert(QStringLiteral("requestId"), requestId);
        obj.insert(QStringLiteral("pin"), pin);
        return obj;
    }

    QJsonObject serializeQualityResult(const QString& requestId, int score) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("quality_result"));
        obj.insert(QStringLiteral("requestId"), requestId);
        obj.insert(QStringLiteral("score"), score);
        return obj;
    }

    QJsonObject serializeGenPinQuery(const QString& requestId) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("genpin_query"));
        obj.insert(QStringLiteral("requestId"), requestId);
        return obj;
    }

    QJsonObject serializeGenPinResult(const QString& requestId, const QString& pin) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("genpin_result"));
        obj.insert(QStringLiteral("requestId"), requestId);
        obj.insert(QStringLiteral("pin"), pin);
        return obj;
    }

    QJsonObject serializeCancelMessage(const QString& requestId) {
        QJsonObject obj;
        obj.insert(QStringLiteral("version"), static_cast<int>(K_PINENTRY_PROTOCOL_VERSION));
        obj.insert(QStringLiteral("type"), QStringLiteral("cancel"));
        obj.insert(QStringLiteral("requestId"), requestId);
        return obj;
    }

} // namespace vast::pinentry
