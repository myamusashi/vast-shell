#pragma once

#include <qstring.h>
#include <qstringlist.h>

#include <cstddef>
#include <cstdint>
#include <vector>

namespace vast::qml_scan {

    enum class TokenKind : uint8_t {
        Identifier,
        String,
        LBrace,
        RBrace,
        LBracket,
        RBracket,
        LParen,
        RParen,
        Colon,
        Comma,
        Dot,
        Semicolon,
        Question,
        Other,
    };

    struct Token {
        TokenKind kind = TokenKind::Other;
        QString   text;
    };

    struct ExtractedStrings {
        QStringList strings;
        bool        hasTernary = false;
    };

    [[nodiscard]] std::vector<Token> tokenize(const QString& src);
    [[nodiscard]] size_t             findMatchingBrace(const std::vector<Token>& tokens, size_t openIdx);
    [[nodiscard]] size_t             findMatchingBracket(const std::vector<Token>& tokens, size_t openIdx);
    [[nodiscard]] size_t             findMatchingParen(const std::vector<Token>& tokens, size_t openIdx);
    [[nodiscard]] size_t             findPropertyExprEnd(const std::vector<Token>& tokens, size_t exprStart, size_t blockEnd);
    [[nodiscard]] ExtractedStrings   extractStringLiterals(const std::vector<Token>& tokens, size_t start, size_t end);

} // namespace vast::qml_scan
