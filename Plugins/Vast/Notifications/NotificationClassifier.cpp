#include "NotificationClassifier.hpp"

#include <qchar.h>
#include <qregularexpression.h>
#include <qstringlist.h>
#include <qstringview.h>
#include <qurl.h>

#include <algorithm>
#include <array>

namespace vast {

    namespace {

        constexpr int                               K_MAX_SENDER_PREFIX_LEN = 48;

        constexpr std::array<QLatin1StringView, 14> K_BROWSER_TOKENS = {
            QLatin1StringView("firefox"),  QLatin1StringView("librewolf"), QLatin1StringView("zen"),         QLatin1StringView("waterfox"), QLatin1StringView("floorp"),
            QLatin1StringView("chromium"), QLatin1StringView("chrome"),    QLatin1StringView("brave"),       QLatin1StringView("vivaldi"),  QLatin1StringView("opera"),
            QLatin1StringView("edge"),     QLatin1StringView("epiphany"),  QLatin1StringView("qutebrowser"), QLatin1StringView("helium"),
        };

        constexpr std::array<QLatin1StringView, 35> K_MESSENGER_TOKENS = {
            QLatin1StringView("telegram"),  QLatin1StringView("kotatogram"), QLatin1StringView("ayugram"), QLatin1StringView("64gram"),      QLatin1StringView("discord"),
            QLatin1StringView("vesktop"),   QLatin1StringView("legcord"),    QLatin1StringView("armcord"), QLatin1StringView("webcord"),     QLatin1StringView("serein"),
            QLatin1StringView("signal"),    QLatin1StringView("whatsapp"),   QLatin1StringView("zapfast"), QLatin1StringView("zapzap"),      QLatin1StringView("whatsie"),
            QLatin1StringView("wasistlos"), QLatin1StringView("karere"),     QLatin1StringView("slack"),   QLatin1StringView("element"),     QLatin1StringView("cinny"),
            QLatin1StringView("fractal"),   QLatin1StringView("mattermost"), QLatin1StringView("zulip"),   QLatin1StringView("thunderbird"), QLatin1StringView("betterbird"),
            QLatin1StringView("geary"),     QLatin1StringView("beeper"),     QLatin1StringView("dino"),    QLatin1StringView("gajim"),       QLatin1StringView("pidgin"),
            QLatin1StringView("hexchat"),   QLatin1StringView("halloy"),     QLatin1StringView("teams"),   QLatin1StringView("ferdium"),     QLatin1StringView("messenger"),
        };

        struct SWebOriginMapping {
            QLatin1StringView hostSuffix;
            QLatin1StringView displayName;
            bool              isMessenger = false;
        };

        constexpr std::array<SWebOriginMapping, 9> K_WEB_ORIGINS = {{
            {.hostSuffix = QLatin1StringView("web.whatsapp.com"), .displayName = QLatin1StringView("WhatsApp"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("whatsapp.com"), .displayName = QLatin1StringView("WhatsApp"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("discord.com"), .displayName = QLatin1StringView("Discord"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("web.telegram.org"), .displayName = QLatin1StringView("Telegram"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("app.slack.com"), .displayName = QLatin1StringView("Slack"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("app.element.io"), .displayName = QLatin1StringView("Element"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("messenger.com"), .displayName = QLatin1StringView("Messenger"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("mail.google.com"), .displayName = QLatin1StringView("Gmail"), .isMessenger = true},
            {.hostSuffix = QLatin1StringView("outlook.live.com"), .displayName = QLatin1StringView("Outlook"), .isMessenger = true},
        }};

        constexpr std::array<QLatin1StringView, 7> K_EXPLICIT_GROUP_HINTS = {
            QLatin1StringView("x-kde-thread-id"), QLatin1StringView("thread-id"),   QLatin1StringView("conversation-id"),
            QLatin1StringView("group-key"),       QLatin1StringView("x-group-key"), QLatin1StringView("x-canonical-private-synchronous"),
            QLatin1StringView("synchronous"),
        };

        [[nodiscard]] QString normalizeToken(const QString& value) {
            return value.simplified().toLower();
        }

        [[nodiscard]] QString normalizeDesktopEntry(const QString& desktopEntry) {
            QString normalized = normalizeToken(desktopEntry);
            if (normalized.endsWith(QLatin1StringView(".desktop.desktop")) ||
                (normalized.endsWith(QLatin1StringView(".desktop")) && normalized != QLatin1StringView("org.telegram.desktop")))
                normalized.chop(8);
            return normalized;
        }

        template <std::size_t N>
        [[nodiscard]] bool matchesAnyToken(const QString& haystack, const std::array<QLatin1StringView, N>& tokens) {
            if (haystack.isEmpty())
                return false;
            return std::ranges::any_of(tokens, [&haystack](const auto& token) { return haystack.contains(token); });
        }

        [[nodiscard]] QString normalizeOriginHost(const QString& raw) {
            if (raw.isEmpty())
                return {};

            QString host = raw.trimmed();
            if (host.contains(QLatin1StringView("://"))) {
                const QUrl url(host);
                if (!url.host().isEmpty())
                    host = url.host();
            } else {
                const qsizetype slashIdx = host.indexOf(QLatin1Char('/'));
                if (slashIdx > 0)
                    host = host.left(slashIdx);
            }

            host = normalizeToken(host);
            if (host.startsWith(QLatin1StringView("www.")))
                host.remove(0, 4);
            return host;
        }

        [[nodiscard]] QString extractOriginHost(const QVariantMap& hints) {
            static constexpr std::array<QLatin1StringView, 3> originHints = {
                QLatin1StringView("x-kde-origin-name"),
                QLatin1StringView("origin"),
                QLatin1StringView("x-origin"),
            };

            for (const auto& key : originHints) {
                const QString value = hints.value(QString(key)).toString().trimmed();
                if (!value.isEmpty())
                    return normalizeOriginHost(value);
            }
            return {};
        }

        // Chromium-based browsers often omit x-kde-origin-name and prepend the
        // origin domain (plain text or <a> link) as the first line of the body.
        [[nodiscard]] QString extractOriginFromBody(const QString& body, QString& strippedBody) {
            const qsizetype newlineIdx = body.indexOf(QLatin1Char('\n'));
            if (newlineIdx <= 0)
                return {};

            const QString firstLine = body.left(newlineIdx).trimmed();
            const QString rest      = body.mid(newlineIdx + 1).trimmed();
            if (firstLine.isEmpty() || rest.isEmpty())
                return {};

            QString                         candidate = firstLine;
            static const QRegularExpression anchorRe(QStringLiteral(R"(^<a\b[^>]*>([^<>]+)</a>$)"), QRegularExpression::CaseInsensitiveOption);
            if (const auto match = anchorRe.match(candidate); match.hasMatch())
                candidate = match.captured(1).trimmed();

            static const QRegularExpression hostLineRe(
                QStringLiteral(R"(^(?:https?://)?([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+)(?:/[^\s<]*)?$)"),
                QRegularExpression::CaseInsensitiveOption);
            const auto hostMatch = hostLineRe.match(candidate);
            if (!hostMatch.hasMatch())
                return {};

            strippedBody = rest;
            return normalizeOriginHost(hostMatch.captured(1));
        }

        [[nodiscard]] QString extractExplicitGroupHint(const QVariantMap& hints) {
            for (const auto& key : K_EXPLICIT_GROUP_HINTS) {
                const QString value = hints.value(QString(key)).toString().trimmed();
                if (!value.isEmpty())
                    return value;
            }
            return {};
        }

        [[nodiscard]] bool isLikelyNoiseParenthetical(QStringView inside) {
            const QString trimmed = inside.toString().simplified();
            if (trimmed.isEmpty())
                return true;

            const QString lower = trimmed.toLower();
            if (lower == QLatin1StringView("muted") || lower == QLatin1StringView("offline") || lower == QLatin1StringView("typing") || lower == QLatin1StringView("edited") ||
                lower == QLatin1StringView("forwarded") || lower == QLatin1StringView("new") || lower == QLatin1StringView("error") || lower == QLatin1StringView("warning"))
                return true;

            // Pure numbers, timestamps (12:30), or ISO dates (2026-12-24).
            static const QRegularExpression numericOrTimeRe(QStringLiteral(R"(^[\d:\-\/\.\s]+$)"));
            if (numericOrTimeRe.match(trimmed).hasMatch())
                return true;

            // Count phrases like "3 messages", "2 unread".
            static const QRegularExpression countPhraseRe(QStringLiteral(R"(^\d+\s+(new\s+)?(message|messages|unread|notification|notifications|item|items)$)"),
                                                          QRegularExpression::CaseInsensitiveOption);
            return countPhraseRe.match(trimmed).hasMatch();
        }

        struct SSenderBodySplit {
            QString sender;
            QString body;
            bool    matched = false;
        };

        [[nodiscard]] SSenderBodySplit splitBodySenderPrefix(const QString& body) {
            SSenderBodySplit result;
            if (body.isEmpty())
                return result;

            const QString trimmed = body.trimmed();
            // Match either "<b>Sender</b>: message" or "Sender: message" on the first line.
            static const QRegularExpression boldSenderRe(QStringLiteral(R"(^<b>([^<>\n:]{1,48})</b>\s*:\s+(.+)$)"), QRegularExpression::DotMatchesEverythingOption);
            if (const auto match = boldSenderRe.match(trimmed); match.hasMatch()) {
                const QString sender = match.captured(1).trimmed();
                const QString rest   = match.captured(2).trimmed();
                if (!sender.isEmpty() && !rest.isEmpty()) {
                    result.sender  = sender;
                    result.body    = rest;
                    result.matched = true;
                    return result;
                }
            }

            const qsizetype newlineIdx = trimmed.indexOf(QLatin1Char('\n'));
            const QString   firstLine  = newlineIdx >= 0 ? trimmed.left(newlineIdx) : trimmed;
            const qsizetype colonIdx   = firstLine.indexOf(QLatin1StringView(": "));
            if (colonIdx <= 0 || colonIdx > K_MAX_SENDER_PREFIX_LEN)
                return result;

            const QString candidate = firstLine.left(colonIdx).trimmed();
            if (candidate.isEmpty() || candidate.contains(QLatin1Char('<')) || candidate.contains(QLatin1Char('>')) || candidate.contains(QLatin1StringView("://")))
                return result;

            // Guard against URL schemes ("http: //...") or timestamps ("12:30: ...").
            const QString lowerCandidate = candidate.toLower();
            if (lowerCandidate == QLatin1StringView("http") || lowerCandidate == QLatin1StringView("https") || lowerCandidate == QLatin1StringView("file") ||
                lowerCandidate == QLatin1StringView("mailto") || lowerCandidate == QLatin1StringView("ftp"))
                return result;

            static const QRegularExpression numericOnlyRe(QStringLiteral(R"(^[\d:\-\/\.\s]+$)"));
            if (numericOnlyRe.match(candidate).hasMatch())
                return result;

            const QString rest = trimmed.mid(colonIdx + 2).trimmed();
            if (rest.isEmpty())
                return result;

            result.sender  = candidate;
            result.body    = rest;
            result.matched = true;
            return result;
        }

        [[nodiscard]] QString stripDuplicateSenderPrefix(const QString& body, const QString& senderName) {
            if (body.isEmpty() || senderName.isEmpty())
                return body;

            const SSenderBodySplit split = splitBodySenderPrefix(body);
            if (split.matched && normalizeToken(split.sender) == normalizeToken(senderName))
                return split.body;
            return body;
        }

        [[nodiscard]] bool parseParentheticalSummary(const QString& summary, QString& groupTitle, QString& groupNorm, QString& senderName) {
            if (!summary.endsWith(QLatin1Char(')')))
                return false;

            const qsizetype openIdx = summary.lastIndexOf(QLatin1Char('('));
            if (openIdx <= 0)
                return false;

            const QString outer = summary.left(openIdx).trimmed();
            const QString inner = summary.mid(openIdx + 1, summary.size() - openIdx - 2).trimmed();
            if (outer.isEmpty() || inner.isEmpty() || isLikelyNoiseParenthetical(inner))
                return false;

            if (outer.startsWith(QLatin1Char('#'))) {
                // Format: "#channel (Server Name)"
                groupTitle = outer + QStringLiteral(" · ") + inner;
                groupNorm  = normalizeToken(outer + QStringLiteral(", ") + inner);
                senderName.clear();
                return true;
            }

            if (inner.contains(QLatin1Char(','))) {
                // Format: "Sender (#channel, Server Name)"
                const QStringList rawParts = inner.split(QLatin1Char(','));
                QStringList       parts;
                parts.reserve(rawParts.size());
                for (const QString& rawPart : rawParts) {
                    const QString cleaned = rawPart.trimmed();
                    if (!cleaned.isEmpty())
                        parts.append(cleaned);
                }
                if (parts.isEmpty())
                    return false;
                groupTitle = parts.join(QStringLiteral(" · "));
                groupNorm  = normalizeToken(parts.join(QStringLiteral(", ")));
                senderName = outer;
                return true;
            }

            // Format: "Sender (Group Name)"
            groupTitle = inner;
            groupNorm  = normalizeToken(inner);
            senderName = outer;
            return true;
        }

        [[nodiscard]] bool parsePrepositionSummary(const QString& summary, QString& groupTitle, QString& groupNorm, QString& senderName) {
            // Format: "Sender @ Group Name"
            const qsizetype atIdx = summary.indexOf(QLatin1StringView(" @ "));
            if (atIdx > 0) {
                const QString left  = summary.left(atIdx).trimmed();
                const QString right = summary.mid(atIdx + 3).trimmed();
                if (!left.isEmpty() && !right.isEmpty()) {
                    senderName = left;
                    groupTitle = right;
                    groupNorm  = normalizeToken(right);
                    return true;
                }
            }

            // Format: "Sender in #room"
            const qsizetype inIdx = summary.indexOf(QLatin1StringView(" in #"));
            if (inIdx > 0) {
                const QString left  = summary.left(inIdx).trimmed();
                const QString right = summary.mid(inIdx + 4).trimmed();
                if (!left.isEmpty() && !right.isEmpty()) {
                    senderName = left;
                    groupTitle = right;
                    groupNorm  = normalizeToken(right);
                    return true;
                }
            }

            return false;
        }

        [[nodiscard]] bool parseColonSummary(const QString& summary, QString& groupTitle, QString& groupNorm, QString& senderName) {
            const qsizetype colonIdx = summary.indexOf(QLatin1StringView(": "));
            if (colonIdx <= 0)
                return false;

            const QString left  = summary.left(colonIdx).trimmed();
            const QString right = summary.mid(colonIdx + 2).trimmed();
            if (left.isEmpty() || right.isEmpty() || left.contains(QLatin1StringView("://")))
                return false;

            const QString lowerLeft = left.toLower();
            if (lowerLeft == QLatin1StringView("http") || lowerLeft == QLatin1StringView("https") || lowerLeft == QLatin1StringView("re") || lowerLeft == QLatin1StringView("fwd"))
                return false;

            groupTitle = left;
            groupNorm  = normalizeToken(left);
            senderName = right;
            return true;
        }

    } // namespace

    NotificationClassifier::NotificationClassifier(QObject* parent) : QObject(parent) {}

    SNotificationGroupInfo NotificationClassifier::classifyNotification(const QString& appName, const QString& desktopEntry, const QString& summary, const QString& body,
                                                                        const QVariantMap& hints, bool hasInlineReply) {
        SNotificationGroupInfo info;

        const QString          cleanAppName      = appName.trimmed();
        const QString          cleanDesktopEntry = normalizeDesktopEntry(desktopEntry);
        const QString          cleanSummary      = summary.trimmed();
        QString                cleanBody         = body.trimmed();
        const QString          category          = normalizeToken(hints.value(QStringLiteral("category")).toString());

        info.category    = category;
        info.displayBody = cleanBody;

        QString baseAppKey = !cleanDesktopEntry.isEmpty() ? cleanDesktopEntry : normalizeToken(cleanAppName);
        if (baseAppKey.isEmpty())
            baseAppKey = QStringLiteral("unknown");

        QString    displayAppName = !cleanAppName.isEmpty() ? cleanAppName : cleanDesktopEntry;

        const bool isBrowser         = matchesAnyToken(baseAppKey, K_BROWSER_TOKENS) || matchesAnyToken(normalizeToken(cleanAppName), K_BROWSER_TOKENS);
        bool       originIsMessenger = false;

        if (isBrowser) {
            QString originHost = extractOriginHost(hints);
            if (originHost.isEmpty()) {
                QString stripped;
                originHost = extractOriginFromBody(cleanBody, stripped);
                if (!originHost.isEmpty()) {
                    cleanBody        = stripped;
                    info.displayBody = cleanBody;
                }
            }
            if (!originHost.isEmpty()) {
                baseAppKey     = baseAppKey + QStringLiteral("::") + originHost;
                displayAppName = originHost;
                for (const auto& mapping : K_WEB_ORIGINS) {
                    if (originHost == mapping.hostSuffix || originHost.endsWith(QStringLiteral(".") + mapping.hostSuffix)) {
                        displayAppName    = QString(mapping.displayName);
                        originIsMessenger = mapping.isMessenger;
                        break;
                    }
                }
            }
        }

        info.appKey         = baseAppKey;
        info.appDisplayName = displayAppName;

        const bool categoryIsConversation = category.startsWith(QLatin1StringView("im")) || category.startsWith(QLatin1StringView("email"));
        const bool appIsMessenger   = originIsMessenger || matchesAnyToken(baseAppKey, K_MESSENGER_TOKENS) || matchesAnyToken(normalizeToken(cleanAppName), K_MESSENGER_TOKENS);
        const bool treatAsMessenger = appIsMessenger || categoryIsConversation || hasInlineReply;

        // Priority 1: Explicit grouping/thread hints from the application.
        const QString explicitHint = extractExplicitGroupHint(hints);
        if (!explicitHint.isEmpty()) {
            info.groupKey       = baseAppKey + QStringLiteral("::hint::") + normalizeToken(explicitHint);
            info.isConversation = treatAsMessenger;
            info.groupTitle     = cleanSummary;
            if (treatAsMessenger) {
                QString parsedGroup;
                QString parsedNorm;
                QString parsedSender;
                if (parseParentheticalSummary(cleanSummary, parsedGroup, parsedNorm, parsedSender) ||
                    parsePrepositionSummary(cleanSummary, parsedGroup, parsedNorm, parsedSender)) {
                    info.groupTitle  = parsedGroup;
                    info.senderName  = parsedSender;
                    info.displayBody = stripDuplicateSenderPrefix(cleanBody, parsedSender);
                } else if (const SSenderBodySplit bodySplit = splitBodySenderPrefix(cleanBody); bodySplit.matched) {
                    info.senderName  = bodySplit.sender;
                    info.displayBody = bodySplit.body;
                }
            }
            return info;
        }

        // Priority 2: Conversation / group / DM stacking for messengers.
        if (treatAsMessenger) {
            QString parsedGroup;
            QString parsedNorm;
            QString parsedSender;

            if (parseParentheticalSummary(cleanSummary, parsedGroup, parsedNorm, parsedSender) || parsePrepositionSummary(cleanSummary, parsedGroup, parsedNorm, parsedSender) ||
                parseColonSummary(cleanSummary, parsedGroup, parsedNorm, parsedSender)) {
                info.groupKey       = baseAppKey + QStringLiteral("::group::") + parsedNorm;
                info.groupTitle     = parsedGroup;
                info.isConversation = true;

                if (parsedSender.isEmpty()) {
                    if (const SSenderBodySplit bodySplit = splitBodySenderPrefix(cleanBody); bodySplit.matched) {
                        info.senderName  = bodySplit.sender;
                        info.displayBody = bodySplit.body;
                    }
                } else {
                    info.senderName  = parsedSender;
                    info.displayBody = stripDuplicateSenderPrefix(cleanBody, parsedSender);
                }
                return info;
            }

            // Telegram / WhatsApp group format: summary is the Group Name, body is "Sender: message".
            if (!cleanSummary.isEmpty()) {
                if (const SSenderBodySplit bodySplit = splitBodySenderPrefix(cleanBody); bodySplit.matched) {
                    info.groupKey       = baseAppKey + QStringLiteral("::group::") + normalizeToken(cleanSummary);
                    info.groupTitle     = cleanSummary;
                    info.senderName     = bodySplit.sender;
                    info.displayBody    = bodySplit.body;
                    info.isConversation = true;
                    return info;
                }

                // Direct message (1-on-1 chat) within a messenger app.
                info.groupKey       = baseAppKey + QStringLiteral("::dm::") + normalizeToken(cleanSummary);
                info.groupTitle     = cleanSummary;
                info.senderName     = cleanSummary;
                info.displayBody    = cleanBody;
                info.isConversation = true;
                return info;
            }
        }

        // Priority 3: Generic app bundle stack.
        info.groupKey       = baseAppKey;
        info.isConversation = false;
        return info;
    }

    SNotificationGroupInfo NotificationClassifier::classify(const QString& appName, const QString& desktopEntry, const QString& summary, const QString& body,
                                                            const QVariantMap& hints, bool hasInlineReply) {
        return classifyNotification(appName, desktopEntry, summary, body, hints, hasInlineReply);
    }

} // namespace vast
