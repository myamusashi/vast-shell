#include "AskpassAdapter.hpp"

namespace vast::pinentry {

    bool isLegacyYesNoPrompt(const QString& prompt) {
        const QString lower = prompt.toLower();
        return lower.contains(QLatin1StringView("(yes/no")) || lower.contains(QLatin1StringView("continue connecting"));
    }

    SAskpassParsed buildAskpassRequest(const QString& promptArg, const QString& sshAskpassPromptEnv, const QString& requestId) {
        const QString  cleanPrompt = sanitizeDisplayText(promptArg.trimmed());
        const QString  modeEnv     = sshAskpassPromptEnv.trimmed().toLower();

        SAskpassParsed parsed;
        parsed.request.requestId   = requestId;
        parsed.request.source      = EPromptSource::Ssh;
        parsed.request.description = cleanPrompt;

        if (modeEnv == QLatin1StringView("confirm")) {
            parsed.request.mode        = EPromptMode::Confirm;
            parsed.request.title       = QStringLiteral("SSH Confirmation");
            parsed.request.okLabel     = QStringLiteral("Yes");
            parsed.request.cancelLabel = QStringLiteral("No");
            return parsed;
        }

        if (modeEnv == QLatin1StringView("none")) {
            parsed.request.mode  = EPromptMode::Notice;
            parsed.request.title = QStringLiteral("SSH Security Key");
            return parsed;
        }

        if (isLegacyYesNoPrompt(cleanPrompt)) {
            parsed.legacyConfirmPrompt = true;
            parsed.request.mode        = EPromptMode::Confirm;
            parsed.request.title       = QStringLiteral("SSH Host Verification");
            parsed.request.okLabel     = QStringLiteral("Yes");
            parsed.request.cancelLabel = QStringLiteral("No");
            return parsed;
        }

        parsed.request.mode  = EPromptMode::Pin;
        parsed.request.title = QStringLiteral("SSH Authentication");
        if (cleanPrompt.contains(QLatin1StringView("passphrase"), Qt::CaseInsensitive))
            parsed.request.prompt = QStringLiteral("Passphrase:");
        else
            parsed.request.prompt = QStringLiteral("Password:");
        return parsed;
    }

    SAskpassOutcome formatAskpassOutcome(const SPinentryResult& result, const SAskpassParsed& parsed) {
        SAskpassOutcome outcome;
        if (result.status != EPromptStatus::Ok) {
            outcome.exitCode = 1;
            return outcome;
        }

        outcome.exitCode = 0;
        if (parsed.request.mode == EPromptMode::Pin) {
            outcome.stdoutBytes.reserve(result.pinUtf8.size() + 1);
            outcome.stdoutBytes.append(result.pinUtf8);
            outcome.stdoutBytes.append('\n');
        } else if (parsed.request.mode == EPromptMode::Confirm && parsed.legacyConfirmPrompt) {
            outcome.stdoutBytes = QByteArrayLiteral("yes\n");
        }
        return outcome;
    }

} // namespace vast::pinentry
