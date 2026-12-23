#include "AssuanSession.hpp"

#include <qbytearray.h>

#include <unistd.h>

namespace vast::pinentry {

    namespace {

        constexpr qsizetype K_ASSUAN_MAX_DATA_CHUNK = 900;

        QByteArrayView      trimLineEnding(QByteArrayView line) noexcept {
            while (!line.isEmpty() && (line.back() == '\n' || line.back() == '\r'))
                line.chop(1);
            return line;
        }

        QByteArrayView trimLeadingSpaces(QByteArrayView view) noexcept {
            while (!view.isEmpty() && (view.front() == ' ' || view.front() == '\t'))
                view = view.sliced(1);
            return view;
        }

        std::pair<QByteArray, QByteArrayView> splitCommandAndArgs(QByteArrayView line) {
            line            = trimLeadingSpaces(line);
            qsizetype split = 0;
            while (split < line.size() && line.at(split) != ' ' && line.at(split) != '\t')
                ++split;

            QByteArray           cmd  = line.first(split).toByteArray().toUpper();
            const QByteArrayView args = trimLeadingSpaces(line.sliced(split));
            return {std::move(cmd), args};
        }

    } // namespace

    CAssuanSession::CAssuanSession(IAssuanPromptBackend& backend, WriteLineFn writeLine, ReadLineFn readLine, pid_t processId) :
        mBackend(backend), mWriteLine(std::move(writeLine)), mReadLine(std::move(readLine)), mProcessId(processId > 0 ? processId : ::getpid()) {}

    void CAssuanSession::run() {
        sendOk("Pleased to meet you");
        while (auto line = mReadLine()) {
            const bool keepRunning = processLine(*line);
            cleanseByteArray(*line);
            if (!keepRunning)
                break;
        }
    }

    bool CAssuanSession::processLine(QByteArrayView rawLine) {
        const QByteArrayView line = trimLineEnding(rawLine);
        if (line.isEmpty() || line.startsWith('#'))
            return true;

        const auto [cmd, args] = splitCommandAndArgs(line);

        if (cmd == "BYE") {
            sendOk("closing connection");
            return false;
        }
        if (cmd == "NOP") {
            sendOk();
            return true;
        }
        if (cmd == "RESET") {
            resetPromptState();
            sendOk();
            return true;
        }
        if (cmd == "OPTION") {
            handleOption(args);
            return true;
        }
        if (cmd == "GETINFO") {
            handleGetInfo(args);
            return true;
        }
        if (cmd == "SETTITLE") {
            mTitle = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETDESC") {
            mDescription = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETPROMPT") {
            mPrompt = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETERROR") {
            mError = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETOK") {
            mOkLabel = decodeLabelArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETCANCEL") {
            mCancelLabel = decodeLabelArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETNOTOK") {
            mNotOkLabel = decodeLabelArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETREPEAT") {
            mRepeatPrompt = args.isEmpty() ? QStringLiteral("Repeat:") : decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETREPEATERROR") {
            mRepeatError = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETQUALITYBAR") {
            mQualityBar = true;
            sendOk();
            return true;
        }
        if (cmd == "SETQUALITYBAR_TT") {
            mQualityTooltip = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETGENPIN") {
            mGenPinLabel = args.isEmpty() ? QStringLiteral("Generate") : decodeLabelArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETGENPIN_TT") {
            mGenPinTooltip = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "SETTIMEOUT") {
            bool      ok      = false;
            const int seconds = args.toInt(&ok);
            if (!ok || seconds < 0) {
                sendError(K_GPG_ERR_GENERAL, "Invalid timeout");
                return true;
            }
            mTimeoutSeconds = seconds;
            sendOk();
            return true;
        }
        if (cmd == "SETKEYINFO") {
            if (args == "--clear")
                mKeyInfo.clear();
            else
                mKeyInfo = decodeTextArg(args);
            sendOk();
            return true;
        }
        if (cmd == "GETPIN") {
            handleGetPin();
            return true;
        }
        if (cmd == "CONFIRM") {
            const bool oneButton = args.contains("--one-button");
            handleConfirm(oneButton);
            return true;
        }
        if (cmd == "MESSAGE") {
            handleMessage();
            return true;
        }

        sendError(K_GPG_ERR_UNKNOWN_CMD, "Unknown command");
        return true;
    }

    void CAssuanSession::resetPromptState() {
        mTitle.clear();
        mDescription.clear();
        mPrompt.clear();
        mError.clear();
        mOkLabel.clear();
        mCancelLabel.clear();
        mNotOkLabel.clear();
        mRepeatPrompt.clear();
        mRepeatError.clear();
        mQualityBar = false;
        mQualityTooltip.clear();
        mGenPinLabel.clear();
        mGenPinTooltip.clear();
        mTimeoutSeconds = mDefaultTimeoutSeconds;
        mKeyInfo.clear();
    }

    void CAssuanSession::sendOk(QByteArrayView message) {
        if (message.isEmpty()) {
            mWriteLine("OK");
            return;
        }
        QByteArray line;
        line.reserve(3 + message.size());
        line.append("OK ");
        line.append(message.data(), message.size());
        mWriteLine(line);
    }

    void CAssuanSession::sendError(int code, QByteArrayView message) {
        QByteArray line = "ERR " + QByteArray::number(code);
        if (!message.isEmpty()) {
            line.append(' ');
            line.append(message.data(), message.size());
        }
        mWriteLine(line);
    }

    void CAssuanSession::sendData(QByteArrayView data) {
        if (data.isEmpty())
            return;

        QByteArray                 encoded = percentEncodeAssuanData(data);
        const CScopedByteArrayWipe encodedWipe(encoded);

        qsizetype                  offset = 0;
        while (offset < encoded.size()) {
            const qsizetype chunkLen = qMin(K_ASSUAN_MAX_DATA_CHUNK, encoded.size() - offset);
            QByteArray      line;
            line.reserve(2 + chunkLen);
            line.append("D ");
            line.append(QByteArrayView(encoded).sliced(offset, chunkLen));
            mWriteLine(line);
            cleanseByteArray(line);
            offset += chunkLen;
        }
    }

    void CAssuanSession::sendStatus(QByteArrayView keyword, QByteArrayView rest) {
        QByteArray line;
        line.reserve(2 + keyword.size() + (rest.isEmpty() ? 0 : 1 + rest.size()));
        line.append("S ");
        line.append(keyword.data(), keyword.size());
        if (!rest.isEmpty()) {
            line.append(' ');
            line.append(rest.data(), rest.size());
        }
        mWriteLine(line);
    }

    void CAssuanSession::handleOption(QByteArrayView args) {
        const qsizetype eqPos = args.indexOf('=');
        QByteArrayView  key;
        QByteArrayView  value;
        if (eqPos >= 0) {
            key   = args.first(eqPos).trimmed();
            value = args.sliced(eqPos + 1).trimmed();
        } else {
            key = args.trimmed();
        }

        if (key == "ttyname")
            mTtyName = decodeTextArg(value);
        else if (key == "ttytype")
            mTtyType = decodeTextArg(value);
        else if (key == "lc-ctype")
            mLcCtype = decodeTextArg(value);
        else if (key == "lc-messages")
            mLcMessages = decodeTextArg(value);
        else if (key == "default-ok")
            mDefaultOk = decodeLabelArg(value);
        else if (key == "default-cancel")
            mDefaultCancel = decodeLabelArg(value);
        else if (key == "default-other" || key == "default-notok")
            mDefaultNotOk = decodeLabelArg(value);
        else if (key == "default-prompt")
            mDefaultPrompt = decodeTextArg(value);
        else if (key == "default-error")
            mDefaultError = decodeTextArg(value);
        else if (key == "allow-external-password-cache")
            mAllowExternalPasswordCache = true;
        else if (key == "default-timeout") {
            bool      ok  = false;
            const int sec = value.toInt(&ok);
            if (ok && sec >= 0)
                mDefaultTimeoutSeconds = sec;
        }
        // Options like grab, no-grab, touch-file, allow-emacs-prompt, owner,
        // default-pwmngr, etc. are accepted with OK per Assuan pinentry conventions.
        sendOk();
    }

    void CAssuanSession::handleGetInfo(QByteArrayView args) {
        const QByteArray key = args.trimmed().toByteArray().toLower();
        if (key == "flavor") {
            sendData("vast");
            sendOk();
            return;
        }
        if (key == "version") {
            sendData("0.1.0");
            sendOk();
            return;
        }
        if (key == "pid") {
            sendData(QByteArray::number(static_cast<qint64>(mProcessId)));
            sendOk();
            return;
        }
        if (key == "ttyinfo") {
            const QByteArray ttyInfo = (mTtyName.isEmpty() ? QByteArray("-") : mTtyName.toUtf8()) + " " + (mTtyType.isEmpty() ? QByteArray("-") : mTtyType.toUtf8()) + " - " +
                (mLcCtype.isEmpty() ? QByteArray("-") : mLcCtype.toUtf8()) + " " + (mLcMessages.isEmpty() ? QByteArray("-") : mLcMessages.toUtf8()) + " -";
            sendData(ttyInfo);
            sendOk();
            return;
        }
        sendError(K_GPG_ERR_GENERAL, "Unknown GETINFO subcommand");
    }

    void CAssuanSession::handleGetPin() {
        SPinentryRequest req;
        req.requestId      = nextRequestId();
        req.source         = EPromptSource::Gpg;
        req.mode           = EPromptMode::Pin;
        req.title          = mTitle;
        req.description    = mDescription;
        req.prompt         = !mPrompt.isEmpty() ? mPrompt : mDefaultPrompt;
        req.error          = !mError.isEmpty() ? mError : mDefaultError;
        req.okLabel        = !mOkLabel.isEmpty() ? mOkLabel : mDefaultOk;
        req.cancelLabel    = !mCancelLabel.isEmpty() ? mCancelLabel : mDefaultCancel;
        req.repeatPrompt   = mRepeatPrompt;
        req.repeatError    = mRepeatError;
        req.qualityBar     = mQualityBar;
        req.qualityTooltip = mQualityTooltip;
        req.genpinLabel    = mGenPinLabel;
        req.genpinTooltip  = mGenPinTooltip;
        req.timeoutSeconds = mTimeoutSeconds > 0 ? mTimeoutSeconds : mDefaultTimeoutSeconds;
        req.keyInfo        = mKeyInfo;

        const auto            qualityFn = [this](QByteArrayView pinUtf8) -> std::optional<int> { return inquireQuality(pinUtf8); };
        const auto            genPinFn  = [this]() -> std::optional<QByteArray> { return inquireGenPin(); };

        const SPinentryResult result = mBackend.runPrompt(req, qualityFn, genPinFn);

        // One-shot prompt fields cleared after GETPIN completes (per official pinentry).
        mError.clear();
        mRepeatPrompt.clear();
        mRepeatError.clear();
        mQualityBar = false;
        mQualityTooltip.clear();
        mGenPinLabel.clear();
        mGenPinTooltip.clear();

        switch (result.status) {
            case EPromptStatus::Ok:
                if (result.repeated)
                    sendStatus("PIN_REPEATED");
                if (!result.pinUtf8.isEmpty())
                    sendData(result.pinUtf8);
                sendOk();
                return;
            case EPromptStatus::Timeout: sendError(K_GPG_ERR_TIMEOUT, "Timeout"); return;
            case EPromptStatus::NotConfirmed: sendError(K_GPG_ERR_NOT_CONFIRMED, "Not confirmed"); return;
            case EPromptStatus::Canceled:
            case EPromptStatus::Locked: sendError(K_GPG_ERR_CANCELED, "Operation cancelled"); return;
            case EPromptStatus::Error: sendError(K_GPG_ERR_GENERAL, "General error"); return;
        }
    }

    void CAssuanSession::handleConfirm(bool oneButton) {
        SPinentryRequest req;
        req.requestId      = nextRequestId();
        req.source         = EPromptSource::Gpg;
        req.mode           = EPromptMode::Confirm;
        req.title          = mTitle;
        req.description    = mDescription;
        req.error          = mError;
        req.okLabel        = !mOkLabel.isEmpty() ? mOkLabel : mDefaultOk;
        req.cancelLabel    = !mCancelLabel.isEmpty() ? mCancelLabel : mDefaultCancel;
        req.notOkLabel     = !mNotOkLabel.isEmpty() ? mNotOkLabel : mDefaultNotOk;
        req.oneButton      = oneButton;
        req.timeoutSeconds = mTimeoutSeconds > 0 ? mTimeoutSeconds : mDefaultTimeoutSeconds;
        req.keyInfo        = mKeyInfo;

        const SPinentryResult result = mBackend.runPrompt(req, {}, {});
        mError.clear();
        mNotOkLabel.clear();

        switch (result.status) {
            case EPromptStatus::Ok: sendOk(); return;
            case EPromptStatus::NotConfirmed: sendError(K_GPG_ERR_NOT_CONFIRMED, "Not confirmed"); return;
            case EPromptStatus::Timeout: sendError(K_GPG_ERR_TIMEOUT, "Timeout"); return;
            case EPromptStatus::Canceled:
            case EPromptStatus::Locked: sendError(K_GPG_ERR_CANCELED, "Operation cancelled"); return;
            case EPromptStatus::Error: sendError(K_GPG_ERR_GENERAL, "General error"); return;
        }
    }

    void CAssuanSession::handleMessage() {
        SPinentryRequest req;
        req.requestId      = nextRequestId();
        req.source         = EPromptSource::Gpg;
        req.mode           = EPromptMode::Message;
        req.title          = mTitle;
        req.description    = mDescription;
        req.error          = mError;
        req.okLabel        = !mOkLabel.isEmpty() ? mOkLabel : mDefaultOk;
        req.oneButton      = true;
        req.timeoutSeconds = mTimeoutSeconds > 0 ? mTimeoutSeconds : mDefaultTimeoutSeconds;

        const SPinentryResult result = mBackend.runPrompt(req, {}, {});
        mError.clear();

        switch (result.status) {
            case EPromptStatus::Ok: sendOk(); return;
            case EPromptStatus::Timeout: sendError(K_GPG_ERR_TIMEOUT, "Timeout"); return;
            case EPromptStatus::Canceled:
            case EPromptStatus::NotConfirmed:
            case EPromptStatus::Locked: sendError(K_GPG_ERR_CANCELED, "Operation cancelled"); return;
            case EPromptStatus::Error: sendError(K_GPG_ERR_GENERAL, "General error"); return;
        }
    }

    std::optional<int> CAssuanSession::inquireQuality(QByteArrayView pinUtf8) {
        QByteArray                 encoded = percentEncodeAssuanData(pinUtf8);
        const CScopedByteArrayWipe encodedWipe(encoded);

        QByteArray                 inquireLine = "INQUIRE QUALITY";
        if (!encoded.isEmpty()) {
            inquireLine.append(' ');
            inquireLine.append(encoded);
        }
        mWriteLine(inquireLine);
        cleanseByteArray(inquireLine);

        auto data = readInquireData();
        if (!data)
            return std::nullopt;

        bool      ok    = false;
        const int score = data->trimmed().toInt(&ok);
        cleanseByteArray(*data);
        if (!ok)
            return std::nullopt;
        return qBound(-100, score, 100);
    }

    std::optional<QByteArray> CAssuanSession::inquireGenPin() {
        mWriteLine("INQUIRE GENPIN");
        return readInquireData();
    }

    std::optional<QByteArray> CAssuanSession::readInquireData() {
        QByteArray collected;
        while (auto rawLine = mReadLine()) {
            const QByteArrayView line = trimLineEnding(*rawLine);
            if (line == "END") {
                cleanseByteArray(*rawLine);
                return collected;
            }
            if (line == "CAN") {
                cleanseByteArray(*rawLine);
                cleanseByteArray(collected);
                return std::nullopt;
            }
            if (line.startsWith("D ")) {
                QByteArray decoded = percentDecodeAssuan(line.sliced(2));
                collected.append(decoded);
                cleanseByteArray(decoded);
            }
            cleanseByteArray(*rawLine);
        }
        cleanseByteArray(collected);
        return std::nullopt;
    }

    QString CAssuanSession::decodeTextArg(QByteArrayView arg) {
        const QByteArray decoded = percentDecodeAssuan(arg);
        return sanitizeDisplayText(QString::fromUtf8(decoded));
    }

    QString CAssuanSession::decodeLabelArg(QByteArrayView arg) {
        const QByteArray decoded = percentDecodeAssuan(arg);
        return stripAcceleratorMnemonic(QString::fromUtf8(decoded));
    }

    QString CAssuanSession::nextRequestId() {
        ++mRequestCounter;
        return QStringLiteral("gpg-%1-%2").arg(static_cast<qint64>(mProcessId)).arg(mRequestCounter);
    }

} // namespace vast::pinentry
