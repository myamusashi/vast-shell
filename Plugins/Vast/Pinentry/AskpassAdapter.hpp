#pragma once

#include <qbytearray.h>
#include <qstring.h>
#include <qstringlist.h>

#include "PinentryProtocol.hpp"
#include "SecureWipe.hpp"

namespace vast::pinentry {

    struct SAskpassParsed {
        SPinentryRequest request;
        bool             legacyConfirmPrompt = false;
    };

    struct SAskpassOutcome {
        int        exitCode = 1;
        QByteArray stdoutBytes;

        SAskpassOutcome() = default;
        ~SAskpassOutcome() {
            cleanseByteArray(stdoutBytes);
        }

        SAskpassOutcome(const SAskpassOutcome&)            = delete;
        SAskpassOutcome& operator=(const SAskpassOutcome&) = delete;

        SAskpassOutcome(SAskpassOutcome&& other) noexcept : exitCode(other.exitCode), stdoutBytes(std::move(other.stdoutBytes)) {
            other.exitCode = 1;
        }

        SAskpassOutcome& operator=(SAskpassOutcome&& other) noexcept {
            if (this != &other) {
                cleanseByteArray(stdoutBytes);
                exitCode       = other.exitCode;
                stdoutBytes    = std::move(other.stdoutBytes);
                other.exitCode = 1;
            }
            return *this;
        }
    };

    [[nodiscard]] bool            isLegacyYesNoPrompt(const QString& prompt);
    [[nodiscard]] SAskpassParsed  buildAskpassRequest(const QString& promptArg, const QString& sshAskpassPromptEnv, const QString& requestId);
    [[nodiscard]] SAskpassOutcome formatAskpassOutcome(const SPinentryResult& result, const SAskpassParsed& parsed);

} // namespace vast::pinentry
