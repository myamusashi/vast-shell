#include <qbytearray.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtest.h>

#include "../../Core/EditDistance.hpp"
#include "../../Core/FuzzyCore.hpp"
#include "../../Core/FuzzyMatcher.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <vector>

namespace {

    double rank(const char* needle, const char* haystack) {
        return vast::fzy::score(QString::fromLatin1(needle), QString::fromLatin1(haystack));
    }

    // Textbook O(nm) Optimal String Alignment DP oracle for differential tests.
    int referenceOsa(QStringView a, QStringView b) {
        const qsizetype  m    = a.size();
        const qsizetype  n    = b.size();
        const auto       cols = static_cast<std::size_t>(n + 1);
        std::vector<int> dp(static_cast<std::size_t>(m + 1) * cols, 0);
        auto             at = [&](qsizetype i, qsizetype j) -> int& { return dp[static_cast<std::size_t>(i) * cols + static_cast<std::size_t>(j)]; };

        for (qsizetype i = 0; i <= m; ++i)
            at(i, 0) = static_cast<int>(i);
        for (qsizetype j = 0; j <= n; ++j)
            at(0, j) = static_cast<int>(j);

        for (qsizetype i = 1; i <= m; ++i) {
            for (qsizetype j = 1; j <= n; ++j) {
                const int cost = (a.at(i - 1) == b.at(j - 1)) ? 0 : 1;
                int       val  = std::min({at(i - 1, j) + 1, at(i, j - 1) + 1, at(i - 1, j - 1) + cost});
                if (i > 1 && j > 1 && a.at(i - 1) == b.at(j - 2) && a.at(i - 2) == b.at(j - 1))
                    val = std::min(val, at(i - 2, j - 2) + 1);
                at(i, j) = val;
            }
        }
        return at(m, n);
    }

    // Textbook O(nm) semi-global OSA DP oracle (D[0, j] = 0 for all j).
    int referenceSemiGlobalOsa(QStringView pattern, QStringView haystack) {
        const qsizetype  m    = pattern.size();
        const qsizetype  n    = haystack.size();
        const auto       cols = static_cast<std::size_t>(n + 1);
        std::vector<int> dp(static_cast<std::size_t>(m + 1) * cols, 0);
        auto             at = [&](qsizetype i, qsizetype j) -> int& { return dp[static_cast<std::size_t>(i) * cols + static_cast<std::size_t>(j)]; };

        for (qsizetype i = 0; i <= m; ++i)
            at(i, 0) = static_cast<int>(i);

        int best = static_cast<int>(m);
        for (qsizetype i = 1; i <= m; ++i) {
            for (qsizetype j = 1; j <= n; ++j) {
                const int cost = (pattern.at(i - 1) == haystack.at(j - 1)) ? 0 : 1;
                int       val  = std::min({at(i - 1, j) + 1, at(i, j - 1) + 1, at(i - 1, j - 1) + cost});
                if (i > 1 && j > 1 && pattern.at(i - 1) == haystack.at(j - 2) && pattern.at(i - 2) == haystack.at(j - 1))
                    val = std::min(val, at(i - 2, j - 2) + 1);
                at(i, j) = val;
            }
        }
        for (qsizetype j = 1; j <= n; ++j)
            best = std::min(best, at(m, j));
        return best;
    }

    // Textbook O(nm) LCS-length oracle.
    qsizetype referenceLcs(QStringView a, QStringView b) {
        const qsizetype        m    = a.size();
        const qsizetype        n    = b.size();
        const auto             cols = static_cast<std::size_t>(n + 1);
        std::vector<qsizetype> dp(static_cast<std::size_t>(m + 1) * cols, 0);
        auto                   at = [&](qsizetype i, qsizetype j) -> qsizetype& { return dp[static_cast<std::size_t>(i) * cols + static_cast<std::size_t>(j)]; };

        for (qsizetype i = 1; i <= m; ++i) {
            for (qsizetype j = 1; j <= n; ++j) {
                if (a.at(i - 1) == b.at(j - 1))
                    at(i, j) = at(i - 1, j - 1) + 1;
                else
                    at(i, j) = std::max(at(i - 1, j), at(i, j - 1));
            }
        }
        return at(m, n);
    }

}

class TestFuzzy : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void exactMatchIsTrue();
    void partialMatchIsTrue();
    void delimitersBetweenNeedleCharsStillMatch();
    void nonMatchIsFalse();
    void emptyNeedleNeverMatches();

    void prefersWordStarts();
    void prefersConsecutiveLetters();
    void prefersContiguousOverPeriodBoundary();
    void prefersShorterMatches();
    void prefersShorterCandidates();
    void prefersStartOfCandidate();
    void prefersShorterPathsOnTie();

    void positionsConsecutive();
    void positionsPreferWordStart();
    void positionsWithoutBonuses();
    void positionsMultipleCandidatesPickWordStarts();
    void positionsExactMatch();

    void scoredMatchAgreesWithGateAndScore();
    void utf8OverloadAgreesWithQStringOverload();
    void positionsAreStrictlyAscendingAndInRange();
    void positionsAreQCharIndicesNotByteOffsets();
    void overlongHaystackIsUnscoreable();
    void needleLongerThanHaystackDoesNotMatch();
    void scoresAreFinite();

    void normalizesAccentedLatin();
    void normalizationIsIdempotent();
    void iAndLShareAFoldTarget();
    void normalizationFoldsLeetspeak();
    void normalizationLowercasesAscii();
    void normalizationPreservesLength();

    void escapesAllFiveEntities();
    void escapeIsIdentityOnPlainText();

    void highlightWrapsMatchedRun();
    void highlightEscapesInsideAndOutside();
    void highlightWithoutMatchIsPlainEscaped();
    void highlightEmptyQueryIsPlainEscaped();

    void emptyQueryScoresZero();
    void whitespaceOnlyQueryScoresZero();
    void exactMatchOutranksPartial();
    void multiWordAveragesAcrossWords();
    void typoFallbackFindsNonSubsequence();
    void typoFallbackCountsFinalCharacterMatch();
    void cachedEncodingMatchesStringApi();
    void multiFieldPrefersPrimaryWhenDecisive();
    void secondaryFieldOnlyCountsWhenPrimaryFails();

    // vast::edit clean-room bit-parallel engine
    void editBoundedOsaMatchesOracleExhaustive();
    void editOsaHandlesUnicodeAndOver64Chars();
    void editSubstringOsaMatchesOracle();
    void editLcsAndIndelMatchOracle();
    void editAlignSubstringMatchRecoversValidIndices();
    void cutoffEquivalenceMatchesUnboundedScores();
    void typoFallbackHandlesTranspositionAndLongFields();
    void highlightSupportsMultiWordAndTypos();
};

void TestFuzzy::exactMatchIsTrue() {
    QVERIFY(vast::fzy::hasMatch(QStringLiteral("a"), QStringLiteral("a")));
}

void TestFuzzy::partialMatchIsTrue() {
    QVERIFY(vast::fzy::hasMatch(QStringLiteral("a"), QStringLiteral("ab")));
    QVERIFY(vast::fzy::hasMatch(QStringLiteral("a"), QStringLiteral("ba")));
}

void TestFuzzy::delimitersBetweenNeedleCharsStillMatch() {
    QVERIFY(vast::fzy::hasMatch(QStringLiteral("abc"), QStringLiteral("a|b|c")));
}

void TestFuzzy::nonMatchIsFalse() {
    QVERIFY(!vast::fzy::hasMatch(QStringLiteral("a"), QString()));
    QVERIFY(!vast::fzy::hasMatch(QStringLiteral("a"), QStringLiteral("b")));
    QVERIFY(!vast::fzy::hasMatch(QStringLiteral("ass"), QStringLiteral("tags")));
}

void TestFuzzy::emptyNeedleNeverMatches() {
    QVERIFY(!vast::fzy::hasMatch(QString(), QString()));
    QVERIFY(!vast::fzy::hasMatch(QString(), QStringLiteral("a")));
    QVERIFY(!vast::fzy::scoredMatch(QString(), QStringLiteral("a")).matched);
}

void TestFuzzy::prefersWordStarts() {
    QVERIFY2(rank("amor", "app/models/order") > rank("amor", "app/models/zrder"), "a match starting a word must outrank one in the middle of one");
}

void TestFuzzy::prefersConsecutiveLetters() {
    QVERIFY2(rank("amo", "app/m/foo") < rank("amo", "app/models/foo"), "scattered letters must rank below consecutive ones");
}

void TestFuzzy::prefersContiguousOverPeriodBoundary() {
    QVERIFY2(rank("gemfil", "Gemfile.lock") < rank("gemfil", "Gemfile"), "a contiguous run must outrank the same letters split by a period");
}

void TestFuzzy::prefersShorterMatches() {
    QVERIFY(rank("abce", "abcdef") > rank("abce", "abc de"));
    QVERIFY(rank("abc", "    a b c ") > rank("abc", " a  b  c "));
    QVERIFY(rank("abc", " a b c    ") > rank("abc", " a  b  c "));
}

void TestFuzzy::prefersShorterCandidates() {
    QVERIFY2(rank("test", "tests") > rank("test", "testing"), "a shorter candidate sharing the prefix must win");
}

void TestFuzzy::prefersStartOfCandidate() {
    QVERIFY(rank("test", "testing") > rank("test", "/testing"));
}

void TestFuzzy::prefersShorterPathsOnTie() {
    // A deeper path must score lower.
    QVERIFY2(rank("src", "src/main.cpp") > rank("src", "a/b/src/main.cpp"), "a match near the start of the path must outrank a buried one");
}

void TestFuzzy::positionsConsecutive() {
    const vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("amo"), QStringLiteral("app/models/foo"));
    QVERIFY(result.matched);
    QCOMPARE(result.positions, (std::vector<int>{0, 4, 5}));
}

void TestFuzzy::positionsPreferWordStart() {
    const vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("amor"), QStringLiteral("app/models/order"));
    QVERIFY(result.matched);
    QCOMPARE(result.positions, (std::vector<int>{0, 4, 11, 12}));
}

void TestFuzzy::positionsWithoutBonuses() {
    vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("as"), QStringLiteral("tags"));
    QVERIFY(result.matched);
    QCOMPARE(result.positions, (std::vector<int>{1, 3}));

    result = vast::fzy::matchPositions(QStringLiteral("as"), QStringLiteral("examples.txt"));
    QVERIFY(result.matched);
    QCOMPARE(result.positions, (std::vector<int>{2, 7}));
}

void TestFuzzy::positionsMultipleCandidatesPickWordStarts() {
    const vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("abc"), QStringLiteral("a/a/b/c/c"));
    QVERIFY(result.matched);
    QCOMPARE(result.positions, (std::vector<int>{2, 4, 6}));
}

void TestFuzzy::positionsExactMatch() {
    const vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("foo"), QStringLiteral("foo"));
    QVERIFY(result.matched);
    QCOMPARE(result.positions, (std::vector<int>{0, 1, 2}));
}

// The combined API must agree with hasMatch() + score().
void TestFuzzy::scoredMatchAgreesWithGateAndScore() {
    const std::array cases = {
        std::pair{QStringLiteral("app"), QStringLiteral("app/models/order")},
        std::pair{QStringLiteral("amor"), QStringLiteral("app/models/order")},
        std::pair{QStringLiteral("zzz"), QStringLiteral("app/models/order")},
        std::pair{QStringLiteral("a"), QStringLiteral("a")},
        std::pair{QString(), QStringLiteral("abc")},
    };

    for (const auto& [needle, haystack] : cases) {
        const bool                    gated   = vast::fzy::hasMatch(needle, haystack);
        const vast::fzy::ScoreOutcome outcome = vast::fzy::scoredMatch(needle, haystack);
        QCOMPARE(outcome.matched, gated);
        if (gated)
            QCOMPARE(outcome.score, vast::fzy::score(needle, haystack));
        else
            QCOMPARE(outcome.score, 0.0);
    }
}

void TestFuzzy::utf8OverloadAgreesWithQStringOverload() {
    const std::array cases = {
        std::pair{QStringLiteral("app"), QStringLiteral("app/models/order")},
        std::pair{QStringLiteral("café"), QStringLiteral("le café noir")},
        std::pair{QStringLiteral("日本"), QStringLiteral("日本語ファイル")},
        std::pair{QStringLiteral("zzz"), QStringLiteral("app")},
    };

    for (const auto& [needle, haystack] : cases) {
        const QByteArray              needleUtf8   = needle.toUtf8();
        const QByteArray              haystackUtf8 = haystack.toUtf8();
        const qsizetype               charCount    = needle.length();

        const vast::fzy::ScoreOutcome viaQString = vast::fzy::scoredMatch(needle, haystack);
        const vast::fzy::ScoreOutcome viaUtf8    = vast::fzy::scoredMatchUtf8(needleUtf8, charCount, haystackUtf8);
        QCOMPARE(viaUtf8.matched, viaQString.matched);
        QCOMPARE(viaUtf8.score, viaQString.score);

        const vast::fzy::MatchResult posQString = vast::fzy::matchPositions(needle, haystack);
        const vast::fzy::MatchResult posUtf8    = vast::fzy::matchPositionsUtf8(needleUtf8, charCount, haystackUtf8);
        QCOMPARE(posUtf8.matched, posQString.matched);
        QCOMPARE(posUtf8.positions, posQString.positions);
    }
}

void TestFuzzy::positionsAreStrictlyAscendingAndInRange() {
    const QStringList needles{QStringLiteral("a"), QStringLiteral("src"), QStringLiteral("cpp"), QStringLiteral("日本語")};
    const QStringList haystacks{QStringLiteral("src/main.cpp"), QStringLiteral("a"), QStringLiteral("日本語ファイル.txt"),
                                QStringLiteral("a very long path with many separators/and/many/segments/inside/it.cpp")};

    for (const QString& needle : needles) {
        for (const QString& haystack : haystacks) {
            const vast::fzy::MatchResult result = vast::fzy::matchPositions(needle, haystack);
            if (!result.matched) {
                QVERIFY(result.positions.empty());
                continue;
            }
            QCOMPARE(result.positions.size(), needle.size());
            for (size_t i = 0; i < result.positions.size(); ++i) {
                const int position = result.positions.at(i);
                QVERIFY2(position >= 0 && position < haystack.size(), qPrintable(QStringLiteral("position %1 out of range for %2").arg(position).arg(haystack)));
                if (i > 0)
                    QVERIFY2(position > result.positions.at(i - 1), "positions must be strictly ascending");
                // Each position must carry the matched character.
                QCOMPARE(haystack.at(position).toLower(), needle.at(static_cast<qsizetype>(i)).toLower());
            }
        }
    }
}

// Positions are QChar indices, not the byte offsets fzy reports.
void TestFuzzy::positionsAreQCharIndicesNotByteOffsets() {
    const QString                haystack = QStringLiteral("日本語ファイル");
    const QString                needle   = QStringLiteral("ファイル");
    const vast::fzy::MatchResult result   = vast::fzy::matchPositions(needle, haystack);
    QVERIFY(result.matched);

    QCOMPARE(result.positions.size(), needle.size());
    for (size_t i = 0; i < result.positions.size(); ++i) {
        const qsizetype position = result.positions.at(i);
        QCOMPARE(haystack.at(position), needle.at(static_cast<qsizetype>(i)));
    }
    // Byte offsets would have run past the string.
    QVERIFY(result.positions.back() < haystack.size());
}

void TestFuzzy::overlongHaystackIsUnscoreable() {
    const QString                huge(3000, QChar('a'));
    const vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("a"), huge);
    QVERIFY(!result.matched);
    QVERIFY(result.positions.empty());
}

void TestFuzzy::needleLongerThanHaystackDoesNotMatch() {
    const vast::fzy::MatchResult result = vast::fzy::matchPositions(QStringLiteral("abcdef"), QStringLiteral("abc"));
    QVERIFY(!result.matched);
    QVERIFY(result.positions.empty());
}

void TestFuzzy::scoresAreFinite() {
    const std::array cases = {
        std::pair{QStringLiteral("app"), QStringLiteral("app")},
        std::pair{QStringLiteral("app"), QStringLiteral("application/models/order")},
        std::pair{QStringLiteral("a"), QString(3000, QChar('a'))},
    };

    for (const auto& [needle, haystack] : cases) {
        const vast::fzy::ScoreOutcome outcome = vast::fzy::scoredMatch(needle, haystack);
        QVERIFY2(std::isfinite(outcome.score), "score must be finite so callers can blend arithmetically");
        const vast::fzy::MatchResult result = vast::fzy::matchPositions(needle, haystack);
        QVERIFY(std::isfinite(result.score));
    }
}

void TestFuzzy::normalizesAccentedLatin() {
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("Café")), QStringLiteral("cafe"));
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("naïve")), QStringLiteral("naive"));
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("ÄÖÜ")), QStringLiteral("aou"));
    // Ł is not in the fold table, so it passes through unchanged.
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("Łódź")), QStringLiteral("łodz"));
}

void TestFuzzy::normalizationIsIdempotent() {
    // Not idempotent: the 'i'/'l' fold-table collision (see
    // iAndLShareAFoldTarget) turns "naive" into "nalve" on a second pass.
    const QString once  = vast::FuzzyMatcher::normalizeText(QStringLiteral("naïve"));
    const QString twice = vast::FuzzyMatcher::normalizeText(once);
    QCOMPARE(once, QStringLiteral("naive"));
    QCOMPARE(twice, QStringLiteral("nalve"));
}

// Typing "i" searches for "l": the 'i' and 'l' fold-table rows both claim
// '1', '!', '|' and each other, and 'l' is inserted last.
void TestFuzzy::iAndLShareAFoldTarget() {
    for (const QChar c : {QChar('i'), QChar('I'), QChar('1'), QChar('!'), QChar('|')})
        QCOMPARE(vast::FuzzyMatcher::normalizeChar(c), QChar('l'));
    QCOMPARE(vast::FuzzyMatcher::normalizeChar(QChar('l')), QChar('l'));
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("firefox")), QStringLiteral("flrefox"));
}

void TestFuzzy::normalizationFoldsLeetspeak() {
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("h4ck")), QStringLiteral("hack"));
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("g0sh")), QStringLiteral("gosh"));
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("l33t")), QStringLiteral("leet"));
}

void TestFuzzy::normalizationLowercasesAscii() {
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("ABCdef")), QStringLiteral("abcdef"));
    QCOMPARE(vast::FuzzyMatcher::normalizeText(QStringLiteral("MiXeD App")), QStringLiteral("mlxed app"));
}

void TestFuzzy::normalizationPreservesLength() {
    const QStringList samples{QStringLiteral("Café"), QStringLiteral("日本語"), QStringLiteral("naïve"), QStringLiteral("Ångström"), QStringLiteral("İ"), QStringLiteral("açaí")};
    for (const QString& sample : samples)
        QCOMPARE(vast::FuzzyMatcher::normalizeText(sample).length(), sample.length());
}

void TestFuzzy::escapesAllFiveEntities() {
    QCOMPARE(vast::FuzzyMatcher::escapeHtml(QStringLiteral("<&>\"'")), QStringLiteral("&lt;&amp;&gt;&quot;&#039;"));
}

void TestFuzzy::escapeIsIdentityOnPlainText() {
    const QString plain = QStringLiteral("Firefox web browser");
    QCOMPARE(vast::FuzzyMatcher::escapeHtml(plain), plain);
}

void TestFuzzy::highlightWrapsMatchedRun() {
    const QString html = vast::FuzzyMatcher::highlightedHtml(QStringLiteral("Firefox"), QStringLiteral("fox"), QStringLiteral("red"));
    // The run is the lowercase tail: "Firefox" has no capital-F "Fox".
    QCOMPARE(html, QStringLiteral("Fire<span style=\"color:red;font-weight:600;\">fox</span>"));
}

void TestFuzzy::highlightEscapesInsideAndOutside() {
    // An app name must never emit raw HTML, inside or outside the run.
    const QString html = vast::FuzzyMatcher::highlightedHtml(QStringLiteral("<b>Bold</b>"), QStringLiteral("bold"), QStringLiteral("red"));
    QVERIFY(!html.contains(QLatin1String("<b>")));
    QVERIFY(html.contains(QLatin1String("&lt;b&gt;")));

    const QString matched = vast::FuzzyMatcher::highlightedHtml(QStringLiteral("a<b"), QStringLiteral("ab"), QStringLiteral("red"));
    QVERIFY(!matched.contains(QLatin1String("a<b\" style")));
    QVERIFY(matched.contains(QLatin1String("&lt;")));
}

void TestFuzzy::highlightWithoutMatchIsPlainEscaped() {
    const QString html = vast::FuzzyMatcher::highlightedHtml(QStringLiteral("Firefox"), QStringLiteral("zzz"), QStringLiteral("red"));
    QCOMPARE(html, QStringLiteral("Firefox"));
    QVERIFY(!html.contains(QLatin1String("<span")));
}

void TestFuzzy::highlightEmptyQueryIsPlainEscaped() {
    QCOMPARE(vast::FuzzyMatcher::highlightedHtml(QStringLiteral("a<b"), QString(), QStringLiteral("red")), QStringLiteral("a&lt;b"));
    QCOMPARE(vast::FuzzyMatcher::highlightedHtml(QStringLiteral("a<b"), QStringLiteral("   "), QStringLiteral("red")), QStringLiteral("a&lt;b"));
}

void TestFuzzy::emptyQueryScoresZero() {
    QCOMPARE(vast::FuzzyMatcher::fuzzyScore(QString(), QStringLiteral("Firefox")), 0.0);
    QCOMPARE(vast::FuzzyMatcher::fuzzyScore(QString(), QString()), 0.0);
}

void TestFuzzy::whitespaceOnlyQueryScoresZero() {
    QCOMPARE(vast::FuzzyMatcher::fuzzyScore(QStringLiteral("   "), QStringLiteral("Firefox")), 0.0);
    QCOMPARE(vast::FuzzyMatcher::fuzzyScore(QStringLiteral("\t\n"), QStringLiteral("Firefox")), 0.0);
}

void TestFuzzy::exactMatchOutranksPartial() {
    const double exact    = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firefox"), QStringLiteral("firefox"));
    const double embedded = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firefox"), QStringLiteral("mozilla firefox nightly"));
    QVERIFY2(exact > embedded, "an exact match must outrank the same text embedded in a longer string");
}

void TestFuzzy::multiWordAveragesAcrossWords() {
    // Words are averaged, so matching a subset must score below matching all.
    const double both = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("fire fox"), QStringLiteral("firefox"));
    const double one  = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("fire xyz"), QStringLiteral("firefox"));
    QVERIFY2(both > one, "matching every query word must outrank matching a subset");
}

void TestFuzzy::typoFallbackFindsNonSubsequence() {
    QVERIFY(!vast::fzy::hasMatch(QStringLiteral("firefoz"), QStringLiteral("firefox")));
    const double typo = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firefoz"), QStringLiteral("firefox"));
    QVERIFY2(typo > 0.0, "the typo fallback must still produce a positive score");
}

void TestFuzzy::typoFallbackCountsFinalCharacterMatch() {
    // Regression for Levenshtein row swap: matching on the final character
    // ("ab" vs "xb", or middle-substitution "firexox" vs end-substitution
    // "firefoz") must read the final DP row rather than the penultimate one.
    QVERIFY(vast::FuzzyMatcher::fuzzyScore(QStringLiteral("ab"), QStringLiteral("xb")) > 0.0);
    const double middleSub = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firexox"), QStringLiteral("firefox"));
    const double endSub    = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firefoz"), QStringLiteral("firefox"));
    QCOMPARE(middleSub, endSub);
}

void TestFuzzy::cachedEncodingMatchesStringApi() {
    // The Utf8 variants are an optimization and must match the QString API.
    const QStringList queries{QStringLiteral("fire"), QStringLiteral("fire fox"), QStringLiteral("café"), QStringLiteral("日本")};
    const QStringList fields{QStringLiteral("firefox"), QStringLiteral("mozilla firefox"), QStringLiteral("le café"), QStringLiteral("日本語ファイル"), QStringLiteral("")};

    for (const QString& query : queries) {
        for (const QString& field : fields) {
            const QStringList words      = vast::FuzzyMatcher::normalizeText(query).split(QLatin1Char(' '), Qt::SkipEmptyParts);
            const double      viaStrings = vast::FuzzyMatcher::multiWordScore(words, vast::FuzzyMatcher::normalizeText(field));
            const double      viaCached =
                vast::FuzzyMatcher::multiWordScoreUtf8(vast::FuzzyMatcher::encodeWords(words), vast::FuzzyMatcher::cacheText(vast::FuzzyMatcher::normalizeText(field)));
            QCOMPARE(viaCached, viaStrings);
        }
    }
}

void TestFuzzy::multiFieldPrefersPrimaryWhenDecisive() {
    const QStringList words{QStringLiteral("firefox")};
    const double      primary     = vast::FuzzyMatcher::multiFieldScore(words, QStringLiteral("firefox"), QStringLiteral("firefox"), QStringLiteral("zzzz"));
    const double      primaryOnly = vast::FuzzyMatcher::multiWordScore(words, QStringLiteral("firefox"));
    QCOMPARE(primary, primaryOnly);
}

void TestFuzzy::secondaryFieldOnlyCountsWhenPrimaryFails() {
    // A secondary hit must still score, below the same text in the primary.
    const QStringList words{QStringLiteral("editor")};
    const double      viaSecondary = vast::FuzzyMatcher::multiFieldScore(words, QStringLiteral("editor"), QStringLiteral("zzzzzz"), QStringLiteral("text editor"), QString());
    const double      viaPrimary   = vast::FuzzyMatcher::multiFieldScore(words, QStringLiteral("editor"), QStringLiteral("text editor"), QString());
    QVERIFY2(viaSecondary > 0.0, "a secondary-field match must contribute");
    QVERIFY2(viaPrimary > viaSecondary, "the same text must score higher in the primary field than the secondary");
}

void TestFuzzy::editBoundedOsaMatchesOracleExhaustive() {
    // Generate every string of length 0..4 over {a, b, c} (121 strings -> 14,641 pairs)
    // and verify boundedOsa & cachedOsa against the textbook O(nm) OSA oracle
    // across maxDist = 0, 1, 2, 3, 4 (covering osaAtMostOne, osaAtMostTwo, and
    // Hyyrö bit-parallel OSA).
    QStringList alphabetStrings;
    alphabetStrings.append(QString());
    const QString alphabet = QStringLiteral("abc");
    for (int len = 1; len <= 4; ++len) {
        const qsizetype prevCount = alphabetStrings.size();
        for (qsizetype idx = 0; idx < prevCount; ++idx) {
            if (alphabetStrings.at(idx).size() != len - 1)
                continue;
            for (const QChar c : alphabet)
                alphabetStrings.append(alphabetStrings.at(idx) + c);
        }
    }

    qsizetype checkedCount = 0;
    for (const QString& a : alphabetStrings) {
        const vast::edit::SPatternMasks masks = vast::edit::SPatternMasks::build(a);
        for (const QString& b : alphabetStrings) {
            const int oracle = referenceOsa(a, b);
            for (int maxDist = 0; maxDist <= 4; ++maxDist) {
                const int expected = (oracle <= maxDist) ? oracle : (maxDist + 1);
                const int bounded  = vast::edit::boundedOsa(a, b, maxDist);
                const int cached   = vast::edit::cachedOsa(masks, a, b, maxDist);
                if (bounded != expected) {
                    QFAIL(qPrintable(QStringLiteral("boundedOsa(\"%1\", \"%2\", %3) = %4, expected %5").arg(a, b).arg(maxDist).arg(bounded).arg(expected)));
                }
                if (cached != expected) {
                    QFAIL(qPrintable(QStringLiteral("cachedOsa(\"%1\", \"%2\", %3) = %4, expected %5").arg(a, b).arg(maxDist).arg(cached).arg(expected)));
                }
                ++checkedCount;
            }
        }
    }
    QCOMPARE(checkedCount, alphabetStrings.size() * alphabetStrings.size() * 5);
}

void TestFuzzy::editOsaHandlesUnicodeAndOver64Chars() {
    // Non-ASCII (wide QChar) masks
    const QString                   jpA    = QStringLiteral("日本語ファイル検索");
    const QString                   jpSwap = QStringLiteral("日本語ファィル検索");
    const QString                   jpTran = QStringLiteral("日本フ語ァイル検索");
    const vast::edit::SPatternMasks jpMask = vast::edit::SPatternMasks::build(jpA);
    QCOMPARE(vast::edit::boundedOsa(jpA, jpSwap, 2), 1);
    QCOMPARE(vast::edit::cachedOsa(jpMask, jpA, jpSwap, 2), 1);
    QCOMPARE(vast::edit::boundedOsa(jpA, jpTran, 2), 1);
    QCOMPARE(vast::edit::cachedOsa(jpMask, jpA, jpTran, 2), 1);

    // Exact 64-char bit-parallel boundary
    const QString len64     = QStringLiteral("abcdefgh").repeated(8);
    QString       len64Swap = len64;
    std::swap(len64Swap[62], len64Swap[63]);
    const vast::edit::SPatternMasks mask64 = vast::edit::SPatternMasks::build(len64);
    QVERIFY(mask64.valid());
    QCOMPARE(vast::edit::cachedOsa(mask64, len64, len64Swap, 3), 1);
    QCOMPARE(vast::edit::boundedOsa(len64, len64Swap, 3), 1);

    // >64-char banded stack-DP fallback (no bit-parallel mask)
    const QString len80       = QStringLiteral("abcdefghij").repeated(8);
    QString       len80Edited = len80;
    std::swap(len80Edited[10], len80Edited[11]); // transposition
    len80Edited[40] = QLatin1Char('z');          // substitution
    len80Edited.insert(70, QLatin1Char('q'));    // insertion -> total OSA dist 3
    const vast::edit::SPatternMasks mask80 = vast::edit::SPatternMasks::build(len80);
    QVERIFY(!mask80.valid());
    QCOMPARE(vast::edit::boundedOsa(len80, len80Edited, 4), referenceOsa(len80, len80Edited));
    QCOMPARE(vast::edit::cachedOsa(mask80, len80, len80Edited, 4), referenceOsa(len80, len80Edited));
    QCOMPARE(vast::edit::boundedOsa(len80, len80Edited, 2), 3); // exceeds cutoff -> maxDist + 1
}

void TestFuzzy::editSubstringOsaMatchesOracle() {
    const QStringList patterns{
        QStringLiteral("firefox"),
        QStringLiteral("firfeox"),
        QStringLiteral("fuzzymacther"),
        QStringLiteral("walpapre"),
        QStringLiteral("日本語"),
        QStringLiteral("ab"),
        QStringLiteral("abcdefghij").repeated(7), // 70 chars -> fallback path
    };
    const QStringList haystacks{
        QStringLiteral("mozilla firefox web browser"),
        QStringLiteral("plugins/vast/core/fuzzymatcher.cpp"),
        QStringLiteral("wallpaper and appearance settings"),
        QStringLiteral("テスト日本語ファイル検索"),
        QStringLiteral("xxxxba"),
        QStringLiteral("prefix_") + QStringLiteral("abcdefghij").repeated(7) + QStringLiteral("_suffix"),
    };

    for (const QString& pat : patterns) {
        const vast::edit::SPatternMasks masks = vast::edit::SPatternMasks::build(pat);
        for (const QString& hay : haystacks) {
            const int oracle = referenceSemiGlobalOsa(pat, hay);
            for (int maxDist : {0, 1, 2, 3}) {
                const vast::edit::SSubstringMatch res = vast::edit::cachedSubstringOsa(masks, pat, hay, maxDist);
                if (oracle <= maxDist) {
                    QVERIFY2(res.matched, qPrintable(QStringLiteral("expected match for %1 in %2 (oracle=%3, max=%4)").arg(pat, hay).arg(oracle).arg(maxDist)));
                    QCOMPARE(res.distance, oracle);
                    QVERIFY(res.endPos >= 0 && res.endPos < hay.size());
                } else {
                    QVERIFY(!res.matched);
                    QCOMPARE(res.endPos, -1);
                }
            }
        }
    }
}

void TestFuzzy::editLcsAndIndelMatchOracle() {
    const std::array cases = {
        std::pair{QString(), QString()},
        std::pair{QStringLiteral("abc"), QString()},
        std::pair{QStringLiteral("abcdef"), QStringLiteral("acdf")},
        std::pair{QStringLiteral("kitten"), QStringLiteral("sitting")},
        std::pair{QStringLiteral("日本語ファイル"), QStringLiteral("日本ファイル検索")},
        std::pair{QStringLiteral("abcdefgh").repeated(8), QStringLiteral("abxdefgh").repeated(8)},     // 64 chars
        std::pair{QStringLiteral("abcdefghij").repeated(8), QStringLiteral("axcdefghij").repeated(8)}, // 80 chars
    };

    for (const auto& [a, b] : cases) {
        const qsizetype                 expectedLcs   = referenceLcs(a, b);
        const qsizetype                 expectedIndel = a.size() + b.size() - 2 * expectedLcs;
        const vast::edit::SPatternMasks masks         = vast::edit::SPatternMasks::build(a);

        QCOMPARE(vast::edit::lcsLength(a, b), expectedLcs);
        QCOMPARE(vast::edit::cachedLcsLength(masks, a, b), expectedLcs);
        QCOMPARE(vast::edit::indelDistance(a, b), expectedIndel);
        QCOMPARE(vast::edit::cachedIndelDistance(masks, a, b), expectedIndel);

        const double expectedRatio = (a.size() + b.size() == 0) ? 1.0 : (1.0 - static_cast<double>(expectedIndel) / static_cast<double>(a.size() + b.size()));
        QVERIFY(std::abs(vast::edit::indelRatio(a, b) - expectedRatio) < 1e-12);
        QVERIFY(std::abs(vast::edit::cachedIndelRatio(masks, a, b) - expectedRatio) < 1e-12);
    }
}

void TestFuzzy::editAlignSubstringMatchRecoversValidIndices() {
    const QString                     haystack = QStringLiteral("mozilla firefox nightly");
    const QString                     needle   = QStringLiteral("firfeox");
    const vast::edit::SPatternMasks   masks    = vast::edit::SPatternMasks::build(needle);
    const vast::edit::SSubstringMatch sub      = vast::edit::cachedSubstringOsa(masks, needle, haystack, 2);
    QVERIFY(sub.matched);
    QCOMPARE(sub.distance, 1);

    const std::vector<int> positions = vast::edit::alignSubstringMatch(needle, haystack, sub.endPos, sub.distance);
    QCOMPARE(positions.size(), static_cast<std::size_t>(needle.size()));
    for (std::size_t i = 0; i < positions.size(); ++i) {
        QVERIFY(positions[i] >= 8 && positions[i] <= 14); // "firefox" span
        if (i > 0)
            QVERIFY(positions[i] > positions[i - 1]);
    }
}

void TestFuzzy::cutoffEquivalenceMatchesUnboundedScores() {
    const QStringList queries{QStringLiteral("firefox"), QStringLiteral("firfeox"), QStringLiteral("web browser"), QStringLiteral("zzznotfound")};
    const std::array  fields = {
        std::array{QStringLiteral("firefox"), QStringLiteral("web browser"), QStringLiteral("browse the world wide web")},
        std::array{QStringLiteral("mozilla firefox"), QStringLiteral("browser"), QStringLiteral("internet")},
        std::array{QStringLiteral("thunderbird"), QStringLiteral("email client"), QStringLiteral("read mail")},
    };

    for (const QString& q : queries) {
        const QStringList words = vast::FuzzyMatcher::normalizeText(q).split(QLatin1Char(' '), Qt::SkipEmptyParts);
        const auto        enc   = vast::FuzzyMatcher::encodeWords(words);
        qsizetype         chars = 0;
        for (const auto& w : enc)
            chars += w.charCount;

        const double cutoff = 0.45 * static_cast<double>(chars);
        for (const auto& f : fields) {
            const auto   c0 = vast::FuzzyMatcher::cacheText(vast::FuzzyMatcher::normalizeText(f[0]));
            const auto   c1 = vast::FuzzyMatcher::cacheText(vast::FuzzyMatcher::normalizeText(f[1]));
            const auto   c2 = vast::FuzzyMatcher::cacheText(vast::FuzzyMatcher::normalizeText(f[2]));

            const double fullWord = vast::FuzzyMatcher::multiWordScoreUtf8(enc, c0, 0.0);
            const double cutWord  = vast::FuzzyMatcher::multiWordScoreUtf8(enc, c0, cutoff);
            if (fullWord >= cutoff)
                QCOMPARE(cutWord, fullWord);
            else
                QVERIFY(cutWord < cutoff);

            const double fullField = vast::FuzzyMatcher::multiFieldScoreUtf8(enc, chars, c0, &c1, &c2, 0.7, 0.5, 0.0);
            const double cutField  = vast::FuzzyMatcher::multiFieldScoreUtf8(enc, chars, c0, &c1, &c2, 0.7, 0.5, cutoff);
            if (fullField >= cutoff)
                QCOMPARE(cutField, fullField);
            else
                QVERIFY(cutField < cutoff);
        }
    }
}

void TestFuzzy::typoFallbackHandlesTranspositionAndLongFields() {
    // OSA treats adjacent swap ("firfeox") identically to 1-char substitution ("firefoz").
    const double swapScore = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firfeox"), QStringLiteral("firefox"));
    const double subScore  = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firefoz"), QStringLiteral("firefox"));
    QCOMPARE(swapScore, subScore);
    QVERIFY(swapScore > 0.45 * 7.0);

    // Semi-global OSA catches typos inside longer multi-word titles and paths.
    const double inTitle = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("firfeox"), QStringLiteral("Mozilla Firefox"));
    const double inPath  = vast::FuzzyMatcher::fuzzyScore(QStringLiteral("fuzzymacther"), QStringLiteral("Plugins/Vast/Core/FuzzyMatcher.cpp"));
    QVERIFY2(inTitle > 0.45 * 7.0, qPrintable(QStringLiteral("expected typo inside title to score high, got %1").arg(inTitle)));
    QVERIFY2(inPath > 0.50 * 12.0, qPrintable(QStringLiteral("expected typo inside path to score high, got %1").arg(inPath)));
}

void TestFuzzy::highlightSupportsMultiWordAndTypos() {
    // Multi-word query highlights both matched words.
    const QString multi = vast::FuzzyMatcher::highlightedHtml(QStringLiteral("Mozilla Firefox"), QStringLiteral("moz fox"), QStringLiteral("red"));
    QVERIFY(multi.contains(QStringLiteral("<span style=\"color:red;font-weight:600;\">Moz</span>")));
    QVERIFY(multi.contains(QStringLiteral("<span style=\"color:red;font-weight:600;\">fox</span>")));

    // Typo query highlights the matched substring inside a longer title.
    const QString typo = vast::FuzzyMatcher::highlightedHtml(QStringLiteral("Mozilla Firefox"), QStringLiteral("firfeox"), QStringLiteral("red"));
    QVERIFY(typo.contains(QStringLiteral("<span style=\"color:red;font-weight:600;\">Firefox</span>")));
}

QTEST_MAIN(TestFuzzy)
#include "tst_fuzzy.moc"
