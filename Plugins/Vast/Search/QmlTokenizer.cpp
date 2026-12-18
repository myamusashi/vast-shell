#include "QmlTokenizer.hpp"

#include <qchar.h>
#include <qtypes.h>

namespace vast::qml_scan {

    namespace {

        bool isIdentStart(QChar c) {
            return c.isLetter() || c == QLatin1Char('_') || c == QLatin1Char('$');
        }

        bool isIdentPart(QChar c) {
            return c.isLetterOrNumber() || c == QLatin1Char('_') || c == QLatin1Char('$');
        }

        QString readQuotedString(const QString& src, qsizetype& pos, QChar quote) {
            QString out;
            ++pos;
            while (pos < src.size()) {
                const QChar c = src.at(pos);
                if (c == QLatin1Char('\\') && pos + 1 < src.size()) {
                    const QChar next = src.at(pos + 1);
                    switch (next.unicode()) {
                        case 'n': out.append(QLatin1Char('\n')); break;
                        case 't': out.append(QLatin1Char('\t')); break;
                        case 'r': out.append(QLatin1Char('\r')); break;
                        case '\\': out.append(QLatin1Char('\\')); break;
                        case '"': out.append(QLatin1Char('"')); break;
                        case '\'': out.append(QLatin1Char('\'')); break;
                        case '`': out.append(QLatin1Char('`')); break;
                        default: out.append(next); break;
                    }
                    pos += 2;
                    continue;
                }
                if (c == quote) {
                    ++pos;
                    return out;
                }
                out.append(c);
                ++pos;
            }
            return out;
        }

        void skipTemplateLiteral(const QString& src, qsizetype& pos) {
            ++pos;
            while (pos < src.size()) {
                const QChar c = src.at(pos);
                if (c == QLatin1Char('\\') && pos + 1 < src.size()) {
                    pos += 2;
                    continue;
                }
                if (c == QLatin1Char('`')) {
                    ++pos;
                    return;
                }
                if (c == QLatin1Char('$') && pos + 1 < src.size() && src.at(pos + 1) == QLatin1Char('{')) {
                    pos += 2;
                    int depth = 1;
                    while (pos < src.size() && depth > 0) {
                        const QChar ic = src.at(pos);
                        if (ic == QLatin1Char('"') || ic == QLatin1Char('\'')) {
                            (void)readQuotedString(src, pos, ic);
                            continue;
                        }
                        if (ic == QLatin1Char('`')) {
                            skipTemplateLiteral(src, pos);
                            continue;
                        }
                        if (ic == QLatin1Char('{'))
                            ++depth;
                        else if (ic == QLatin1Char('}'))
                            --depth;
                        ++pos;
                    }
                    continue;
                }
                ++pos;
            }
        }

    } // namespace

    std::vector<Token> tokenize(const QString& src) {
        std::vector<Token> tokens;
        tokens.reserve(static_cast<size_t>(src.size() / 6));

        qsizetype  pos = 0;
        const auto len = src.size();

        while (pos < len) {
            const QChar c = src.at(pos);

            if (c.isSpace()) {
                ++pos;
                continue;
            }

            if (c == QLatin1Char('/') && pos + 1 < len && src.at(pos + 1) == QLatin1Char('/')) {
                pos += 2;
                while (pos < len && src.at(pos) != QLatin1Char('\n'))
                    ++pos;
                continue;
            }

            if (c == QLatin1Char('/') && pos + 1 < len && src.at(pos + 1) == QLatin1Char('*')) {
                pos += 2;
                while (pos + 1 < len && !(src.at(pos) == QLatin1Char('*') && src.at(pos + 1) == QLatin1Char('/')))
                    ++pos;
                pos = (pos + 1 < len) ? (pos + 2) : len;
                continue;
            }

            if (c == QLatin1Char('"') || c == QLatin1Char('\'')) {
                tokens.push_back({.kind = TokenKind::String, .text = readQuotedString(src, pos, c)});
                continue;
            }

            if (c == QLatin1Char('`')) {
                skipTemplateLiteral(src, pos);
                tokens.push_back({.kind = TokenKind::Other, .text = {}});
                continue;
            }

            if (isIdentStart(c)) {
                const qsizetype start = pos;
                ++pos;
                while (pos < len && isIdentPart(src.at(pos)))
                    ++pos;
                tokens.push_back({.kind = TokenKind::Identifier, .text = src.mid(start, pos - start)});
                continue;
            }

            TokenKind kind = TokenKind::Other;
            switch (c.unicode()) {
                case '{': kind = TokenKind::LBrace; break;
                case '}': kind = TokenKind::RBrace; break;
                case '[': kind = TokenKind::LBracket; break;
                case ']': kind = TokenKind::RBracket; break;
                case '(': kind = TokenKind::LParen; break;
                case ')': kind = TokenKind::RParen; break;
                case ':': kind = TokenKind::Colon; break;
                case ',': kind = TokenKind::Comma; break;
                case '.': kind = TokenKind::Dot; break;
                case ';': kind = TokenKind::Semicolon; break;
                case '?': kind = TokenKind::Question; break;
                default: kind = TokenKind::Other; break;
            }
            tokens.push_back({.kind = kind, .text = QString(c)});
            ++pos;
        }

        return tokens;
    }

    size_t findMatchingBrace(const std::vector<Token>& tokens, size_t openIdx) {
        int depth = 0;
        for (size_t i = openIdx; i < tokens.size(); ++i) {
            if (tokens.at(i).kind == TokenKind::LBrace)
                ++depth;
            else if (tokens.at(i).kind == TokenKind::RBrace) {
                --depth;
                if (depth == 0)
                    return i;
            }
        }
        return tokens.size() - 1;
    }

    size_t findMatchingBracket(const std::vector<Token>& tokens, size_t openIdx) {
        int depth = 0;
        for (size_t i = openIdx; i < tokens.size(); ++i) {
            if (tokens.at(i).kind == TokenKind::LBracket)
                ++depth;
            else if (tokens.at(i).kind == TokenKind::RBracket) {
                --depth;
                if (depth == 0)
                    return i;
            }
        }
        return tokens.size() - 1;
    }

    size_t findMatchingParen(const std::vector<Token>& tokens, size_t openIdx) {
        int depth = 0;
        for (size_t i = openIdx; i < tokens.size(); ++i) {
            if (tokens.at(i).kind == TokenKind::LParen)
                ++depth;
            else if (tokens.at(i).kind == TokenKind::RParen) {
                --depth;
                if (depth == 0)
                    return i;
            }
        }
        return tokens.size() - 1;
    }

    size_t findPropertyExprEnd(const std::vector<Token>& tokens, size_t exprStart, size_t blockEnd) {
        int braceDepth   = 0;
        int bracketDepth = 0;
        int parenDepth   = 0;

        for (size_t i = exprStart; i < blockEnd; ++i) {
            const TokenKind kind = tokens.at(i).kind;
            if (kind == TokenKind::LBrace) {
                ++braceDepth;
                continue;
            }
            if (kind == TokenKind::RBrace) {
                if (braceDepth == 0)
                    return i;
                --braceDepth;
                if (braceDepth == 0 && bracketDepth == 0 && parenDepth == 0)
                    return i + 1;
                continue;
            }
            if (kind == TokenKind::LBracket) {
                ++bracketDepth;
                continue;
            }
            if (kind == TokenKind::RBracket) {
                if (bracketDepth > 0)
                    --bracketDepth;
                continue;
            }
            if (kind == TokenKind::LParen) {
                ++parenDepth;
                continue;
            }
            if (kind == TokenKind::RParen) {
                if (parenDepth > 0)
                    --parenDepth;
                continue;
            }
            if (braceDepth > 0 || bracketDepth > 0 || parenDepth > 0)
                continue;

            if (kind == TokenKind::Semicolon)
                return i + 1;

            if (i > exprStart && kind == TokenKind::Identifier) {
                const QString& t = tokens.at(i).text;
                if (t == QLatin1String("property") || t == QLatin1String("readonly") || t == QLatin1String("required") || t == QLatin1String("default") ||
                    t == QLatin1String("function") || t == QLatin1String("signal") || t == QLatin1String("component")) {
                    return i;
                }
                if (i + 1 < blockEnd && !t.isEmpty() && t.at(0).isUpper() && tokens.at(i + 1).kind == TokenKind::LBrace)
                    return i;
                if (i + 3 < blockEnd && tokens.at(i + 1).kind == TokenKind::Dot && tokens.at(i + 2).kind == TokenKind::Identifier && !tokens.at(i + 2).text.isEmpty() &&
                    tokens.at(i + 2).text.at(0).isUpper() && tokens.at(i + 3).kind == TokenKind::LBrace) {
                    return i;
                }
                bool hasOpenTernary = false;
                for (size_t k = exprStart; k < i; ++k) {
                    if (tokens.at(k).kind == TokenKind::Question)
                        hasOpenTernary = true;
                    else if (tokens.at(k).kind == TokenKind::Colon && hasOpenTernary)
                        hasOpenTernary = false;
                }
                if (!hasOpenTernary) {
                    size_t probe = i + 1;
                    while (probe + 1 < blockEnd && tokens.at(probe).kind == TokenKind::Dot && tokens.at(probe + 1).kind == TokenKind::Identifier)
                        probe += 2;
                    if (probe < blockEnd && tokens.at(probe).kind == TokenKind::Colon)
                        return i;
                }
            }
        }
        return blockEnd;
    }

    ExtractedStrings extractStringLiterals(const std::vector<Token>& tokens, size_t start, size_t end) {
        ExtractedStrings out;
        for (size_t i = start; i < end; ++i) {
            const Token& tok = tokens.at(i);
            if (tok.kind == TokenKind::Question) {
                out.hasTernary = true;
                continue;
            }
            if (tok.kind == TokenKind::Identifier && (tok.text == QLatin1String("qsTr") || tok.text == QLatin1String("qsTranslate")) && i + 2 < end &&
                tokens.at(i + 1).kind == TokenKind::LParen) {
                const size_t closeParen  = findMatchingParen(tokens, i + 1);
                const int    targetIndex = (tok.text == QLatin1String("qsTranslate")) ? 1 : 0;
                int          seen        = 0;
                for (size_t j = i + 2; j < closeParen && j < end; ++j) {
                    if (tokens.at(j).kind == TokenKind::String) {
                        if (seen == targetIndex) {
                            if (!tokens.at(j).text.isEmpty())
                                out.strings.append(tokens.at(j).text);
                            break;
                        }
                        ++seen;
                    }
                }
                i = closeParen;
                continue;
            }
            if (tok.kind == TokenKind::String && !tok.text.isEmpty())
                out.strings.append(tok.text);
        }
        return out;
    }

} // namespace vast::qml_scan
