#include "SettingsQmlScanner.hpp"
#include "QmlTokenizer.hpp"

#include <qchar.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qiodevice.h>
#include <qregularexpression.h>
#include <qset.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtypes.h>

#include <cstddef>
#include <utility>
#include <vector>

namespace vast {

    namespace {

        constexpr int K_MAX_SUBCOMPONENT_DEPTH = 4;
        constexpr int K_MAX_LABEL_TEXT_LEN     = 48;

        using qml_scan::ExtractedStrings;
        using qml_scan::extractStringLiterals;
        using qml_scan::findMatchingBrace;
        using qml_scan::findMatchingBracket;
        using qml_scan::findMatchingParen;
        using qml_scan::findPropertyExprEnd;
        using qml_scan::Token;
        using qml_scan::tokenize;
        using qml_scan::TokenKind;

        void appendUnique(QStringList& target, const QString& value) {
            const QString trimmed = value.trimmed();
            if (trimmed.isEmpty())
                return;
            if (!target.contains(trimmed, Qt::CaseInsensitive))
                target.append(trimmed);
        }

        struct ActiveCard {
            QString     cardKey;
            QString     cardTitle;
            QString     context;
            QStringList extraTerms;
            bool        hasCard = false;
        };

        struct FileScanState {
            QString                        filePath;
            QString                        fileDir;
            QString                        context;
            QStringList                    localImportDirs;
            QSet<QString>                  cardTypes;
            QSet<QString>                  rowTypes;
            QSet<QString>                  tabLoaderTypes;
            const SettingsPageDescriptor*  page         = nullptr;
            QSet<QString>*                 visitedFiles = nullptr;
            std::vector<SettingsRawEntry>* results      = nullptr;
            int                            depth        = 0;
        };

        QString resolveLocalComponent(const FileScanState& state, const QString& typeName) {
            if (typeName.isEmpty() || !typeName.at(0).isUpper())
                return {};
            for (const QString& dirPath : state.localImportDirs) {
                const QString candidate = QDir(dirPath).filePath(typeName + QStringLiteral(".qml"));
                if (QFileInfo::exists(candidate))
                    return QFileInfo(candidate).canonicalFilePath();
            }
            return {};
        }

        void scanFileInternal(const QString& filePath, const SettingsPageDescriptor& page, const ActiveCard& inheritedCard, QSet<QString>& visitedFiles,
                              std::vector<SettingsRawEntry>& results, int depth);

        // Scans the body of a SettingRow (or subtype) for Configs.<section>.<prop>
        // bindings and SplitButton `display:` choice labels.
        void collectRowHints(const std::vector<Token>& tokens, size_t bodyStart, size_t bodyEnd, QString& technicalKey, QStringList& extraTerms) {
            for (size_t i = bodyStart; i < bodyEnd; ++i) {
                const Token& tok = tokens.at(i);

                // Configs.section.prop(.subprop)*
                if (tok.kind == TokenKind::Identifier && tok.text == QLatin1String("Configs") && i + 2 < bodyEnd && tokens.at(i + 1).kind == TokenKind::Dot) {
                    QStringList parts;
                    size_t      j = i + 1;
                    while (j + 1 < bodyEnd && tokens.at(j).kind == TokenKind::Dot && tokens.at(j + 1).kind == TokenKind::Identifier) {
                        parts.append(tokens.at(j + 1).text);
                        j += 2;
                    }
                    if (parts.size() >= 2) {
                        const QString dotted = parts.join(QLatin1Char('.'));
                        if (technicalKey.isEmpty())
                            technicalKey = dotted;
                        appendUnique(extraTerms, dotted);
                        const QString& leaf = parts.constLast();
                        appendUnique(extraTerms, leaf);
                        const QStringList words = SettingsQmlScanner::splitIdentifierWords(leaf);
                        if (words.size() >= 2)
                            appendUnique(extraTerms, words.join(QLatin1Char(' ')));
                    }
                    i = j - 1;
                    continue;
                }

                // SplitButton / choice model entries: display: "H.264" / qsTr("High")
                if (tok.kind == TokenKind::Identifier && tok.text == QLatin1String("display") && i + 1 < bodyEnd && tokens.at(i + 1).kind == TokenKind::Colon) {
                    const size_t exprEnd = findPropertyExprEnd(tokens, i + 2, bodyEnd);
                    const auto   lits    = extractStringLiterals(tokens, i + 2, exprEnd);
                    for (const QString& s : lits.strings) {
                        if (s.size() <= 32)
                            appendUnique(extraTerms, s);
                    }
                    i = exprEnd > i ? (exprEnd - 1) : i;
                }
            }
        }

        // Scans a SettingRow block and emits a SettingsRawEntry.
        void parseSettingRow(const std::vector<Token>& tokens, size_t openBrace, size_t closeBrace, const FileScanState& state, const ActiveCard& card) {
            QString     sourceLabel;
            QString     sourceDesc;
            QString     explicitKey;
            QStringList extraTerms;

            size_t      i = openBrace + 1;
            while (i < closeBrace) {
                const Token& tok = tokens.at(i);

                // Skip nested child object blocks at this level; we scan them
                // separately with collectRowHints().
                if (tok.kind == TokenKind::LBrace) {
                    i = findMatchingBrace(tokens, i) + 1;
                    continue;
                }

                if (tok.kind == TokenKind::Identifier && i + 1 < closeBrace && tokens.at(i + 1).kind == TokenKind::Colon) {
                    const QString& prop    = tok.text;
                    const size_t   exprEnd = findPropertyExprEnd(tokens, i + 2, closeBrace);

                    if (prop == QLatin1String("label")) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        if (!lits.strings.isEmpty()) {
                            sourceLabel = lits.hasTernary ? lits.strings.constLast() : lits.strings.constFirst();
                            for (const QString& s : lits.strings) {
                                if (s != sourceLabel)
                                    appendUnique(extraTerms, SettingsQmlScanner::cleanOptionLabel(s));
                            }
                        }
                    } else if (prop == QLatin1String("description")) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        if (!lits.strings.isEmpty()) {
                            sourceDesc = lits.hasTernary ? lits.strings.constLast() : lits.strings.constFirst();
                            for (const QString& s : lits.strings) {
                                if (s != sourceDesc)
                                    appendUnique(extraTerms, s);
                            }
                        }
                    } else if (prop == QLatin1String("searchKey")) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        if (!lits.strings.isEmpty())
                            explicitKey = lits.strings.constFirst();
                    } else if (prop == QLatin1String("searchKeywords")) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        for (const QString& s : lits.strings)
                            appendUnique(extraTerms, s);
                    }

                    i = exprEnd;
                    continue;
                }

                ++i;
            }

            if (sourceLabel.isEmpty())
                return;

            QString technicalKey;
            collectRowHints(tokens, openBrace + 1, closeBrace, technicalKey, extraTerms);

            SettingsRawEntry entry;
            entry.pageIndex          = state.page->pageIndex;
            entry.pageLabel          = state.page->pageLabel;
            entry.sourcePageLabel    = state.page->sourcePageLabel.isEmpty() ? state.page->pageLabel : state.page->sourcePageLabel;
            entry.groupLabel         = state.page->groupLabel;
            entry.sourceGroupLabel   = state.page->sourceGroupLabel.isEmpty() ? state.page->groupLabel : state.page->sourceGroupLabel;
            entry.pageIcon           = state.page->pageIcon;
            entry.translationContext = state.context;
            entry.cardKey            = card.hasCard ? card.cardKey : QString();
            entry.cardTitle          = card.hasCard ? card.cardTitle : QString();
            entry.optionKey          = explicitKey.isEmpty() ? SettingsQmlScanner::cleanOptionLabel(sourceLabel) : explicitKey;
            entry.optionLabel        = sourceLabel;
            entry.description        = sourceDesc;
            entry.technicalKey       = technicalKey;
            entry.extraTerms         = extraTerms;
            state.results->push_back(std::move(entry));
        }

        // Collects secondary searchable strings inside non-SettingRow widgets
        // (AboutPage Repeater models, PerformancePage MetricBadge, TemplatesPage
        // MaterialTextField, WallpaperPage ConnectedButtonGroup, IdlePage labels).
        void collectCardWidgetTerms(const std::vector<Token>& tokens, const QString& typeName, size_t openBrace, size_t closeBrace, ActiveCard& card) {
            const bool isBadge  = (typeName == QLatin1String("MetricBadge"));
            const bool isField  = (typeName == QLatin1String("MaterialTextField") || typeName == QLatin1String("StyledTextInput"));
            const bool isGroup  = (typeName == QLatin1String("ConnectedButtonGroup"));
            const bool isText   = (typeName == QLatin1String("StyledText"));
            const bool isRepeat = (typeName == QLatin1String("Repeater"));
            const bool isButton = typeName.endsWith(QLatin1String("Button"));

            if (!isBadge && !isField && !isGroup && !isText && !isRepeat && !isButton)
                return;

            size_t i = openBrace + 1;
            while (i < closeBrace) {
                if (tokens.at(i).kind == TokenKind::LBrace) {
                    i = findMatchingBrace(tokens, i) + 1;
                    continue;
                }
                if (tokens.at(i).kind == TokenKind::Identifier && i + 1 < closeBrace && tokens.at(i + 1).kind == TokenKind::Colon) {
                    const QString& prop    = tokens.at(i).text;
                    const size_t   exprEnd = findPropertyExprEnd(tokens, i + 2, closeBrace);

                    if ((isBadge || isField) && (prop == QLatin1String("label") || prop == QLatin1String("placeholderText"))) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        for (const QString& s : lits.strings)
                            appendUnique(card.extraTerms, SettingsQmlScanner::cleanOptionLabel(s));
                    } else if (isGroup && prop == QLatin1String("model")) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        for (const QString& s : lits.strings) {
                            if (s.size() <= 32)
                                appendUnique(card.extraTerms, s);
                        }
                    } else if (isButton && (prop == QLatin1String("text") || prop == QLatin1String("tooltipText"))) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        for (const QString& s : lits.strings) {
                            if (s.size() <= 36)
                                appendUnique(card.extraTerms, s);
                        }
                    } else if (isText && prop == QLatin1String("text")) {
                        const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                        for (const QString& s : lits.strings) {
                            if (s.endsWith(QLatin1Char(':')) && s.size() <= K_MAX_LABEL_TEXT_LEN)
                                appendUnique(card.extraTerms, SettingsQmlScanner::cleanOptionLabel(s));
                        }
                    } else if (isRepeat && prop == QLatin1String("model")) {
                        // Look for object-array entries with `label:` (e.g. AboutPage)
                        for (size_t k = i + 2; k + 2 < exprEnd; ++k) {
                            if (tokens.at(k).kind == TokenKind::Identifier && tokens.at(k).text == QLatin1String("label") && tokens.at(k + 1).kind == TokenKind::Colon) {
                                const size_t labelEnd = findPropertyExprEnd(tokens, k + 2, exprEnd);
                                const auto   lits     = extractStringLiterals(tokens, k + 2, labelEnd);
                                for (const QString& s : lits.strings)
                                    appendUnique(card.extraTerms, SettingsQmlScanner::cleanOptionLabel(s));
                                k = labelEnd > k ? (labelEnd - 1) : k;
                            }
                        }
                    }

                    i = exprEnd;
                    continue;
                }
                ++i;
            }
        }

        void walkBlock(const std::vector<Token>& tokens, size_t start, size_t end, const FileScanState& state, ActiveCard& card);

        void processObject(const std::vector<Token>& tokens, const QString& typeName, size_t openBrace, size_t closeBrace, const FileScanState& state, ActiveCard& activeCard,
                           bool isRootObject) {
            // 1. SettingsCard (or inline subtype)
            if (state.cardTypes.contains(typeName)) {
                ActiveCard localCard;
                localCard.context = state.context;
                localCard.hasCard = true;

                size_t i = openBrace + 1;
                while (i < closeBrace) {
                    if (tokens.at(i).kind == TokenKind::LBrace) {
                        i = findMatchingBrace(tokens, i) + 1;
                        continue;
                    }
                    if (tokens.at(i).kind == TokenKind::Identifier && i + 1 < closeBrace && tokens.at(i + 1).kind == TokenKind::Colon) {
                        const QString& prop    = tokens.at(i).text;
                        const size_t   exprEnd = findPropertyExprEnd(tokens, i + 2, closeBrace);

                        if (prop == QLatin1String("title")) {
                            const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                            if (!lits.strings.isEmpty()) {
                                localCard.cardTitle = lits.hasTernary ? lits.strings.constLast() : lits.strings.constFirst();
                                if (localCard.cardKey.isEmpty())
                                    localCard.cardKey = localCard.cardTitle;
                                for (const QString& s : lits.strings) {
                                    if (s != localCard.cardTitle)
                                        appendUnique(localCard.extraTerms, s);
                                }
                            }
                        } else if (prop == QLatin1String("searchKey")) {
                            const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                            if (!lits.strings.isEmpty())
                                localCard.cardKey = lits.strings.constFirst();
                        } else if (prop == QLatin1String("searchKeywords")) {
                            const auto lits = extractStringLiterals(tokens, i + 2, exprEnd);
                            for (const QString& s : lits.strings)
                                appendUnique(localCard.extraTerms, s);
                        }

                        i = exprEnd;
                        continue;
                    }
                    ++i;
                }

                // Walk children inside this card
                walkBlock(tokens, openBrace + 1, closeBrace, state, localCard);

                // Emit card-level entry if it has a static title
                if (!localCard.cardTitle.isEmpty()) {
                    SettingsRawEntry cardEntry;
                    cardEntry.pageIndex          = state.page->pageIndex;
                    cardEntry.pageLabel          = state.page->pageLabel;
                    cardEntry.sourcePageLabel    = state.page->sourcePageLabel.isEmpty() ? state.page->pageLabel : state.page->sourcePageLabel;
                    cardEntry.groupLabel         = state.page->groupLabel;
                    cardEntry.sourceGroupLabel   = state.page->sourceGroupLabel.isEmpty() ? state.page->groupLabel : state.page->sourceGroupLabel;
                    cardEntry.pageIcon           = state.page->pageIcon;
                    cardEntry.translationContext = state.context;
                    cardEntry.cardKey            = localCard.cardKey;
                    cardEntry.cardTitle          = localCard.cardTitle;
                    cardEntry.extraTerms         = localCard.extraTerms;
                    state.results->push_back(std::move(cardEntry));
                }
                return;
            }

            // 2. SettingRow (or inline subtype such as AppSettingRow)
            if (state.rowTypes.contains(typeName)) {
                parseSettingRow(tokens, openBrace, closeBrace, state, activeCard);
                return;
            }

            // 3. TabLoader (e.g. VolumePage tabs) -> inspect sourceComponent
            if (state.tabLoaderTypes.contains(typeName)) {
                for (size_t i = openBrace + 1; i + 3 < closeBrace; ++i) {
                    if (tokens.at(i).kind == TokenKind::Identifier && tokens.at(i).text == QLatin1String("sourceComponent") && tokens.at(i + 1).kind == TokenKind::Colon &&
                        tokens.at(i + 2).kind == TokenKind::Identifier && tokens.at(i + 3).kind == TokenKind::LBrace) {
                        const QString targetType = tokens.at(i + 2).text;
                        const QString targetFile = resolveLocalComponent(state, targetType);
                        if (!targetFile.isEmpty() && state.depth < K_MAX_SUBCOMPONENT_DEPTH)
                            scanFileInternal(targetFile, *state.page, activeCard, *state.visitedFiles, *state.results, state.depth + 1);
                        break;
                    }
                }
                return;
            }

            // 4. Plain Loader / Dialogs -> skip so modal/editor subviews
            //    (e.g. ConnectionEditorView, ConfirmDialog) are not indexed
            //    as top-level cards.
            if (typeName == QLatin1String("Loader") || typeName.endsWith(QLatin1String("Dialog")))
                return;

            // 5. Local subcomponent file (e.g. WiredDeviceCard, MonitorCard,
            //    or root inheritance like WindowRulesPage -> HyprlandRulesPage)
            const QString localFile = resolveLocalComponent(state, typeName);
            if (!localFile.isEmpty() && state.depth < K_MAX_SUBCOMPONENT_DEPTH) {
                scanFileInternal(localFile, *state.page, activeCard, *state.visitedFiles, *state.results, state.depth + 1);
                if (!isRootObject)
                    return;
            }

            // 6. Collect secondary widget terms inside active card & recurse
            if (activeCard.hasCard)
                collectCardWidgetTerms(tokens, typeName, openBrace, closeBrace, activeCard);

            walkBlock(tokens, openBrace + 1, closeBrace, state, activeCard);
        }

        void walkBlock(const std::vector<Token>& tokens, size_t start, size_t end, const FileScanState& state, ActiveCard& card) {
            size_t i = start;
            while (i < end) {
                const Token& tok = tokens.at(i);

                // Skip inline `component Foo: Base { ... }` definitions
                if (tok.kind == TokenKind::Identifier && tok.text == QLatin1String("component") && i + 4 < end && tokens.at(i + 1).kind == TokenKind::Identifier &&
                    tokens.at(i + 2).kind == TokenKind::Colon && tokens.at(i + 3).kind == TokenKind::Identifier) {
                    size_t bracePos = i + 4;
                    while (bracePos < end && tokens.at(bracePos).kind != TokenKind::LBrace)
                        ++bracePos;
                    if (bracePos < end) {
                        i = findMatchingBrace(tokens, bracePos) + 1;
                        continue;
                    }
                }

                // Skip JS function declarations: `function name(...) { ... }`
                if (tok.kind == TokenKind::Identifier && tok.text == QLatin1String("function")) {
                    size_t probe = i + 1;
                    while (probe < end && tokens.at(probe).kind != TokenKind::LBrace)
                        ++probe;
                    if (probe < end) {
                        i = findMatchingBrace(tokens, probe) + 1;
                        continue;
                    }
                }

                // Skip `property` / `readonly property` / `required property` / `default property`
                if (tok.kind == TokenKind::Identifier &&
                    (tok.text == QLatin1String("property") || tok.text == QLatin1String("readonly") || tok.text == QLatin1String("required") ||
                     tok.text == QLatin1String("default"))) {
                    // Find colon (if initialized) or jump past declaration
                    size_t probe = i + 1;
                    while (probe < end && tokens.at(probe).kind != TokenKind::Colon && tokens.at(probe).kind != TokenKind::LBrace &&
                           tokens.at(probe).kind != TokenKind::Semicolon) {
                        ++probe;
                    }
                    if (probe < end && tokens.at(probe).kind == TokenKind::Colon) {
                        i = findPropertyExprEnd(tokens, probe + 1, end);
                        continue;
                    }
                    ++i;
                    continue;
                }

                // Child object: `TypeName { ... }` or `Alias.TypeName { ... }`
                if (tok.kind == TokenKind::Identifier && !tok.text.isEmpty() && tok.text.at(0).isUpper() && i + 1 < end && tokens.at(i + 1).kind == TokenKind::LBrace) {
                    const size_t openBrace  = i + 1;
                    const size_t closeBrace = findMatchingBrace(tokens, openBrace);
                    processObject(tokens, tok.text, openBrace, closeBrace, state, card, false);
                    i = closeBrace + 1;
                    continue;
                }
                if (tok.kind == TokenKind::Identifier && i + 3 < end && tokens.at(i + 1).kind == TokenKind::Dot && tokens.at(i + 2).kind == TokenKind::Identifier &&
                    !tokens.at(i + 2).text.isEmpty() && tokens.at(i + 2).text.at(0).isUpper() && tokens.at(i + 3).kind == TokenKind::LBrace) {
                    const size_t openBrace  = i + 3;
                    const size_t closeBrace = findMatchingBrace(tokens, openBrace);
                    processObject(tokens, tokens.at(i + 2).text, openBrace, closeBrace, state, card, false);
                    i = closeBrace + 1;
                    continue;
                }

                // `delegate: TypeName { ... }` (e.g., Repeater delegates that
                // are SettingsCards or SettingRows)
                if (tok.kind == TokenKind::Identifier && tok.text == QLatin1String("delegate") && i + 3 < end && tokens.at(i + 1).kind == TokenKind::Colon &&
                    tokens.at(i + 2).kind == TokenKind::Identifier && !tokens.at(i + 2).text.isEmpty() && tokens.at(i + 2).text.at(0).isUpper() &&
                    tokens.at(i + 3).kind == TokenKind::LBrace) {
                    const size_t openBrace  = i + 3;
                    const size_t closeBrace = findMatchingBrace(tokens, openBrace);
                    processObject(tokens, tokens.at(i + 2).text, openBrace, closeBrace, state, card, false);
                    i = closeBrace + 1;
                    continue;
                }

                // Skip arbitrary property expressions (including JS blocks & handlers)
                if (tok.kind == TokenKind::Identifier && i + 1 < end && tokens.at(i + 1).kind == TokenKind::Colon) {
                    i = findPropertyExprEnd(tokens, i + 2, end);
                    continue;
                }

                // Skip standalone brace/bracket blocks we didn't handle above
                if (tok.kind == TokenKind::LBrace) {
                    i = findMatchingBrace(tokens, i) + 1;
                    continue;
                }
                if (tok.kind == TokenKind::LBracket) {
                    i = findMatchingBracket(tokens, i) + 1;
                    continue;
                }

                ++i;
            }
        }

        void discoverImportsAndInlineComponents(const std::vector<Token>& tokens, FileScanState& state) {
            state.localImportDirs.append(state.fileDir);

            // Relative directory imports at top of file: `import "./Volume"`
            for (size_t i = 0; i + 1 < tokens.size(); ++i) {
                if (tokens.at(i).kind == TokenKind::Identifier && tokens.at(i).text == QLatin1String("import") && tokens.at(i + 1).kind == TokenKind::String) {
                    const QString rel = tokens.at(i + 1).text;
                    if (rel.startsWith(QLatin1String("./")) || (!rel.startsWith(QLatin1String("..")) && !rel.isEmpty())) {
                        const QString absDir = QDir(state.fileDir).filePath(rel);
                        if (QFileInfo(absDir).isDir())
                            state.localImportDirs.append(QFileInfo(absDir).canonicalFilePath());
                    }
                }
            }

            // Inline component aliases: `component AppSettingRow: SettingRow { ... }`
            // and `component TabLoader: Loader { required property int tabIndex ... }`
            for (size_t i = 0; i + 4 < tokens.size(); ++i) {
                if (tokens.at(i).kind == TokenKind::Identifier && tokens.at(i).text == QLatin1String("component") && tokens.at(i + 1).kind == TokenKind::Identifier &&
                    tokens.at(i + 2).kind == TokenKind::Colon && tokens.at(i + 3).kind == TokenKind::Identifier) {
                    const QString& aliasName = tokens.at(i + 1).text;
                    const QString& baseName  = tokens.at(i + 3).text;

                    if (state.rowTypes.contains(baseName))
                        state.rowTypes.insert(aliasName);
                    else if (state.cardTypes.contains(baseName))
                        state.cardTypes.insert(aliasName);
                    else if (baseName == QLatin1String("Loader")) {
                        size_t bracePos = i + 4;
                        while (bracePos < tokens.size() && tokens.at(bracePos).kind != TokenKind::LBrace)
                            ++bracePos;
                        if (bracePos < tokens.size()) {
                            const size_t closePos = findMatchingBrace(tokens, bracePos);
                            for (size_t k = bracePos + 1; k < closePos; ++k) {
                                if (tokens.at(k).kind == TokenKind::Identifier && tokens.at(k).text == QLatin1String("tabIndex")) {
                                    state.tabLoaderTypes.insert(aliasName);
                                    break;
                                }
                            }
                        }
                    }
                }
            }
        }

        void scanFileInternal(const QString& filePath, const SettingsPageDescriptor& page, const ActiveCard& inheritedCard, QSet<QString>& visitedFiles,
                              std::vector<SettingsRawEntry>& results, int depth) {
            const QFileInfo info(filePath);
            if (!info.exists() || !info.isFile())
                return;

            const QString canonical = info.canonicalFilePath();
            if (visitedFiles.contains(canonical))
                return;
            visitedFiles.insert(canonical);

            QFile file(canonical);
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
                return;

            const QString            content = QString::fromUtf8(file.readAll());
            const std::vector<Token> tokens  = tokenize(content);
            if (tokens.empty())
                return;

            FileScanState state;
            state.filePath       = canonical;
            state.fileDir        = info.absolutePath();
            state.context        = info.completeBaseName();
            state.cardTypes      = {QStringLiteral("SettingsCard")};
            state.rowTypes       = {QStringLiteral("SettingRow")};
            state.tabLoaderTypes = {QStringLiteral("TabLoader")};
            state.page           = &page;
            state.visitedFiles   = &visitedFiles;
            state.results        = &results;
            state.depth          = depth;

            discoverImportsAndInlineComponents(tokens, state);

            // Locate root object: first `UpperCaseType {` at depth 0.
            for (size_t i = 0; i + 1 < tokens.size(); ++i) {
                if (tokens.at(i).kind == TokenKind::Identifier && !tokens.at(i).text.isEmpty() && tokens.at(i).text.at(0).isUpper() && tokens.at(i + 1).kind == TokenKind::LBrace) {
                    const size_t openBrace  = i + 1;
                    const size_t closeBrace = findMatchingBrace(tokens, openBrace);
                    ActiveCard   cardCopy   = inheritedCard;
                    processObject(tokens, tokens.at(i).text, openBrace, closeBrace, state, cardCopy, true);
                    break;
                }
            }
        }

    }

    QString SettingsQmlScanner::cleanOptionLabel(const QString& rawLabel) {
        static const QRegularExpression kArgPlaceholder(QStringLiteral(R"(%\d+)"));
        static const QRegularExpression kEmptyParens(QStringLiteral(R"(\(\s*\))"));
        static const QRegularExpression kSpaceAfterOpenParen(QStringLiteral(R"(\(\s+)"));
        static const QRegularExpression kSpaceBeforeCloseParen(QStringLiteral(R"(\s+\))"));
        static const QRegularExpression kMultiSpace(QStringLiteral(R"(\s{2,})"));

        QString                         out = rawLabel.trimmed();
        out.remove(kArgPlaceholder);
        out.replace(kSpaceAfterOpenParen, QStringLiteral("("));
        out.replace(kSpaceBeforeCloseParen, QStringLiteral(")"));
        out.remove(kEmptyParens);
        out.replace(kMultiSpace, QStringLiteral(" "));
        out = out.trimmed();

        while (out.endsWith(QLatin1Char(':')))
            out.chop(1);

        return out.trimmed();
    }

    QStringList SettingsQmlScanner::splitIdentifierWords(const QString& identifier) {
        QStringList words;
        QString     current;

        for (qsizetype i = 0; i < identifier.size(); ++i) {
            const QChar c = identifier.at(i);
            if (!c.isLetterOrNumber()) {
                if (!current.isEmpty()) {
                    words.append(current);
                    current.clear();
                }
                continue;
            }

            if (!current.isEmpty()) {
                const QChar prev    = current.at(current.size() - 1);
                const bool  camelUp = prev.isLower() && c.isUpper();
                const bool  acronym = prev.isUpper() && c.isUpper() && i + 1 < identifier.size() && identifier.at(i + 1).isLower();
                if (camelUp || acronym) {
                    words.append(current);
                    current.clear();
                }
            }
            current.append(c);
        }

        if (!current.isEmpty())
            words.append(current);

        return words;
    }

    std::vector<SettingsRawEntry> SettingsQmlScanner::scanFile(const QString& filePath, const SettingsPageDescriptor& page) {
        std::vector<SettingsRawEntry> results;
        QSet<QString>                 visited;
        const ActiveCard              emptyCard;
        scanFileInternal(filePath, page, emptyCard, visited, results, 0);
        return results;
    }

    std::vector<SettingsRawEntry> SettingsQmlScanner::scanPages(const QString& settingsDir, const std::vector<SettingsPageDescriptor>& pages) {
        std::vector<SettingsRawEntry> allResults;
        const QDir                    baseDir(settingsDir);

        for (const SettingsPageDescriptor& page : pages) {
            if (page.qmlFile.isEmpty())
                continue;

            const QString filePath = baseDir.filePath(page.qmlFile);
            auto          entries  = scanFile(filePath, page);
            for (auto& entry : entries)
                allResults.push_back(std::move(entry));
        }

        return allResults;
    }

}
