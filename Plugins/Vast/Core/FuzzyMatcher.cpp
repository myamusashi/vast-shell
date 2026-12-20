#include "FuzzyMatcher.hpp"
#include "EditDistance.hpp"
#include "FuzzyCore.hpp"

#include <qhash.h>
#include <array>
#include <iterator>
#include <qlatin1stringview.h>
#include <qcontainerfwd.h>
#include <qhashfunctions.h>
#include <cstddef>
#include <qnamespace.h>
#include <qregularexpression.h>
#include <qstringview.h>
#include <algorithm>
#include <cmath>
#include <qtypes.h>
#include <utility>
#include <vector>

namespace vast {

    namespace {
        constexpr double  K_DECISIVE_PER_CHAR    = 1.0;
        constexpr double  K_MAX_FZY_PER_CHAR     = 2.0;
        constexpr double  K_TYPO_EXPONENT        = 1.5;
        constexpr double  K_INV_TYPO_EXPONENT    = 1.0 / K_TYPO_EXPONENT;
        constexpr double  K_GLOBAL_LEN_GAP_LIMIT = 0.7;
        constexpr double  K_CUTOFF_EPSILON       = 1e-9;

        [[nodiscard]] int substringMaxDist(qsizetype wordLen) {
            // Keep semi-global substring edit radius tight enough that:
            //   1. Short/medium words (4..9 chars) only allow 1-edit typos
            //      (substitutions, deletions, insertions, or OSA swaps),
            //      preventing 2-edit noise inside long file paths/descriptions.
            //   2. Every length >= 5 satisfies (m - k)/(k + 1) >= 2, activating
            //      the exact gapped pigeonhole pre-filter on misses.
            if (wordLen < 4)
                return 0;
            if (wordLen <= 9)
                return 1;
            if (wordLen <= 14)
                return 2;
            return std::min<int>(3, static_cast<int>(wordLen / 5));
        }

        [[nodiscard]] int maxDistFromScoreCutoff(qsizetype denomLen, double minScore, double maxPossibleScore) {
            if (minScore <= 0.0)
                return static_cast<int>(denomLen) - 1;
            if (minScore > maxPossibleScore || maxPossibleScore <= 0.0)
                return -1;

            const double reqRatio = std::pow(minScore / maxPossibleScore, K_INV_TYPO_EXPONENT);
            const double allowed  = static_cast<double>(denomLen) * (1.0 - reqRatio) + K_CUTOFF_EPSILON;
            return static_cast<int>(std::floor(allowed));
        }
    }

    // char normalisation table
    const QHash<QChar, QChar>& FuzzyMatcher::charLookup() {
        static QHash<QChar, QChar> const map = []() {
            static constexpr std::array entries = {
                std::pair{'a', "aàáâãäåāăą4@"}, std::pair{'e', "eèéêëēėę3"}, std::pair{'i', "iìíîïīįı1!|l"}, std::pair{'o', "oòóôõöøōő0"},
                std::pair{'u', "uùúûüūůű"},     std::pair{'c', "cçćč"},      std::pair{'n', "nñńň"},         std::pair{'s', "sśšş5$"},
                std::pair{'z', "zźżž2"},        std::pair{'l', "l1!|i"},     std::pair{'g', "g9"},           std::pair{'t', "t7+"},
            };
            QHash<QChar, QChar> h;
            for (const auto& [key, chars] : entries) {
                const QString str = QString::fromUtf8(chars);
                const QChar   canon(key);
                for (QChar const c : str)
                    h.insert(c, canon);
            }
            return h;
        }();
        return map;
    }

    QChar FuzzyMatcher::normalizeChar(QChar c) {
        const QChar lower = c.toLower();
        return charLookup().value(lower, lower);
    }

    QString FuzzyMatcher::normalizeText(const QString& text) {
        QString out;
        out.reserve(text.size());
        std::ranges::transform(text, std::back_inserter(out), &FuzzyMatcher::normalizeChar);
        return out;
    }

    QString FuzzyMatcher::escapeHtml(const QString& text) {
        QString out;
        out.reserve(text.size() + text.size() / 10);
        for (QChar c : text)
            switch (c.unicode()) {
                case '&': out += QLatin1String("&amp;"); break;
                case '<': out += QLatin1String("&lt;"); break;
                case '>': out += QLatin1String("&gt;"); break;
                case '"': out += QLatin1String("&quot;"); break;
                case '\'': out += QLatin1String("&#039;"); break;
                default: out += c;
            }

        return out;
    }

    int FuzzyMatcher::boundedLevenshtein(const QString& a, const QString& b, int maxDist) {
        return edit::boundedOsa(a, b, maxDist);
    }

    int FuzzyMatcher::boundedOsa(QStringView a, QStringView b, int maxDist) {
        return edit::boundedOsa(a, b, maxDist);
    }

    QString FuzzyMatcher::highlightedHtml(const QString& text, const QString& query, const QString& color) {
        if (query.trimmed().isEmpty())
            return escapeHtml(text);

        const QString normQuery = normalizeText(query).trimmed();
        if (normQuery.isEmpty())
            return escapeHtml(text);

        const QString normText = normalizeText(text);
        if (normText.isEmpty())
            return escapeHtml(text);

        static const QRegularExpression kWhitespace(QStringLiteral(R"(\s+)"));
        const QStringList               words = normQuery.split(kWhitespace, Qt::SkipEmptyParts);
        if (words.isEmpty())
            return escapeHtml(text);

        std::vector<bool> highlighted(static_cast<std::size_t>(text.size()), false);
        bool              anyHit = false;

        auto              markPositions = [&](const std::vector<int>& positions) {
            for (const int pos : positions) {
                if (pos >= 0 && pos < text.size()) {
                    highlighted[static_cast<std::size_t>(pos)] = true;
                    anyHit                                     = true;
                }
            }
        };

        for (const QString& word : words) {
            if (word.isEmpty())
                continue;

            // Stage 1: fzy optimal-alignment subsequence positions (prefer a
            // tight contiguous OSA match if fzy only matched via a wide jump).
            if (normText.length() <= fzy::K_MATCH_MAX_LEN) {
                const fzy::MatchResult result = fzy::matchPositions(word, normText);
                if (result.matched && !result.positions.empty()) {
                    const auto fzySpan = static_cast<qsizetype>(result.positions.back()) - static_cast<qsizetype>(result.positions.front()) + 1;
                    const int  maxDist = substringMaxDist(word.size());
                    if (maxDist > 0 && fzySpan > word.size() + 2) {
                        const edit::SSubstringMatch tight = edit::substringOsa(word, normText, maxDist);
                        if (tight.matched) {
                            const std::vector<int> aligned = edit::alignSubstringMatch(word, normText, tight.endPos, tight.distance);
                            if (!aligned.empty()) {
                                markPositions(aligned);
                                continue;
                            }
                        }
                    }
                    markPositions(result.positions);
                    continue;
                }
            }

            // Stage 2: typo-aware substring OSA alignment for visible UI rows
            const int maxDist = substringMaxDist(word.size());
            if (maxDist > 0) {
                const edit::SSubstringMatch sub = edit::substringOsa(word, normText, maxDist);
                if (sub.matched)
                    markPositions(edit::alignSubstringMatch(word, normText, sub.endPos, sub.distance));
            }
        }

        if (!anyHit)
            return escapeHtml(text);

        QString   out;
        qsizetype i = 0;
        while (i < text.size()) {
            const bool      isHl  = highlighted[static_cast<std::size_t>(i)];
            const qsizetype start = i;
            while (i < text.size() && highlighted[static_cast<std::size_t>(i)] == isHl)
                ++i;

            const QString chunk = escapeHtml(text.mid(start, i - start));
            if (isHl) {
                out += QStringLiteral("<span style=\"color:%1;font-weight:600;\">").arg(color);
                out += chunk;
                out += QStringLiteral("</span>");
            } else {
                out += chunk;
            }
        }

        return out;
    }

    double FuzzyMatcher::typoFallbackScore(const EncodedWord& word, QStringView fieldNorm, double minWordScore) {
        const qsizetype wordLen  = word.charCount;
        const qsizetype fieldLen = fieldNorm.size();
        if (wordLen == 0 || fieldLen == 0)
            return 0.0;

        const double maxGlobalScore = K_TYPO_FALLBACK_WEIGHT * static_cast<double>(wordLen);
        if (minWordScore > maxGlobalScore)
            return 0.0;

        double          best    = 0.0;
        const qsizetype maxLen  = std::max(wordLen, fieldLen);
        const qsizetype lenDiff = std::abs(wordLen - fieldLen);

        // Path A: Global OSA when field length is comparable to query word.
        if (static_cast<double>(lenDiff) / static_cast<double>(maxLen) <= K_GLOBAL_LEN_GAP_LIMIT) {
            const int maxDist = maxDistFromScoreCutoff(maxLen, minWordScore, maxGlobalScore);
            if (maxDist >= 0 && lenDiff <= maxDist) {
                const int dist = edit::cachedOsa(word.masks, word.text, fieldNorm, maxDist);
                if (dist <= maxDist) {
                    const double ratio = static_cast<double>(maxLen - dist) / static_cast<double>(maxLen);
                    best               = std::pow(ratio, K_TYPO_EXPONENT) * maxGlobalScore;
                }
            }
        }

        // Path B: O(n) semi-global substring OSA for >= 4-char words inside
        // longer haystacks (app titles, file paths, descriptions).
        const int baseSubMaxDist = substringMaxDist(wordLen);
        if (baseSubMaxDist > 0 && fieldLen > wordLen) {
            const double maxBoundaryScore = K_TYPO_SUBSTRING_BOUNDARY_WEIGHT * static_cast<double>(wordLen);
            const double effectiveMin     = std::max(minWordScore, best);
            if (effectiveMin <= maxBoundaryScore) {
                const int cutoffSubMaxDist = maxDistFromScoreCutoff(wordLen, effectiveMin, maxBoundaryScore);
                const int subMaxDist       = std::min(baseSubMaxDist, cutoffSubMaxDist);
                if (subMaxDist >= 1) {
                    const edit::SSubstringMatch sub = edit::cachedSubstringOsa(word.masks, word.text, fieldNorm, subMaxDist);
                    if (sub.matched) {
                        const qsizetype approxStart = sub.endPos + 1 - wordLen;
                        const bool      atBoundary  = (approxStart <= 0) || !fieldNorm.at(approxStart - 1).isLetterOrNumber();
                        const double    weight      = atBoundary ? K_TYPO_SUBSTRING_BOUNDARY_WEIGHT : K_TYPO_SUBSTRING_INNER_WEIGHT;
                        const double    ratio       = static_cast<double>(wordLen - sub.distance) / static_cast<double>(wordLen);
                        const double    subScore    = std::pow(ratio, K_TYPO_EXPONENT) * weight * static_cast<double>(wordLen);
                        best                        = std::max(best, subScore);
                    }
                }
            }
        }

        return best;
    }

    std::vector<FuzzyMatcher::EncodedWord> FuzzyMatcher::encodeWords(const QStringList& normalizedWords) {
        std::vector<EncodedWord> out;
        out.reserve(static_cast<size_t>(normalizedWords.size()));
        for (const QString& word : normalizedWords) {
            out.push_back({
                .text      = word,
                .utf8      = word.toUtf8(),
                .charCount = word.length(),
                .masks     = edit::SPatternMasks::build(word),
            });
        }
        return out;
    }

    FuzzyMatcher::CachedText FuzzyMatcher::cacheText(const QString& normalizedText) {
        return {.normalized = normalizedText, .utf8 = normalizedText.toUtf8()};
    }

    double FuzzyMatcher::multiWordScoreUtf8(const std::vector<EncodedWord>& words, const CachedText& field, double minScore) {
        if (words.empty())
            return 0.0;

        const auto   wordCount     = static_cast<double>(words.size());
        const double requiredTotal = (minScore > 0.0) ? (minScore * wordCount) : 0.0;

        double       remainingMax = 0.0;
        if (requiredTotal > 0.0) {
            for (const EncodedWord& word : words)
                remainingMax += K_MAX_FZY_PER_CHAR * static_cast<double>(word.charCount);
            if (remainingMax < requiredTotal)
                return 0.0;
        }

        double total = 0.0;
        for (const EncodedWord& word : words) {
            const double wordMax = K_MAX_FZY_PER_CHAR * static_cast<double>(word.charCount);
            if (requiredTotal > 0.0) {
                remainingMax -= wordMax;
                if (total + wordMax + remainingMax < requiredTotal)
                    return 0.0;
            }

            // One gate + DP pass over pre-encoded buffers; the bit-parallel OSA
            // fallback only runs when the subsequence path fails and the cutoff
            // budget still permits reaching `minScore`.
            const fzy::ScoreOutcome outcome = fzy::scoredMatchUtf8(word.utf8, word.charCount, field.utf8);
            if (outcome.matched) {
                total += outcome.score;
            } else {
                const double minWordScore = (requiredTotal > 0.0) ? std::max(0.0, requiredTotal - total - remainingMax) : 0.0;
                total += typoFallbackScore(word, field.normalized, minWordScore);
            }
        }

        return total / wordCount;
    }

    double FuzzyMatcher::multiFieldScoreUtf8(const std::vector<EncodedWord>& words, qsizetype queryChars, const CachedText& primaryField, const CachedText* secondaryField,
                                             const CachedText* tertiaryField, double secondaryWeight, double tertiaryWeight, double minScore) {
        const double primaryScore = multiWordScoreUtf8(words, primaryField, minScore);

        double       best = primaryScore;
        if (primaryScore >= static_cast<double>(queryChars) * K_DECISIVE_PER_CHAR)
            return best;

        if (secondaryField && secondaryWeight > 0.0) {
            const double secCutoff = std::max(minScore, best) / secondaryWeight;
            best                   = std::max(best, multiWordScoreUtf8(words, *secondaryField, secCutoff) * secondaryWeight);
        }

        if (tertiaryField && tertiaryWeight > 0.0) {
            const double tertCutoff = std::max(minScore, best) / tertiaryWeight;
            best                    = std::max(best, multiWordScoreUtf8(words, *tertiaryField, tertCutoff) * tertiaryWeight);
        }

        return best;
    }

    double FuzzyMatcher::multiWordScore(const QStringList& queryWords, const QString& normalizedText) {
        return multiWordScoreUtf8(encodeWords(queryWords), cacheText(normalizedText));
    }

    double FuzzyMatcher::multiFieldScore(const QStringList& queryWords, const QString& normQuery, const QString& primaryField, const QString& secondaryField,
                                         const QString& tertiaryField, double secondaryWeight, double tertiaryWeight) {
        const std::vector<EncodedWord> words     = encodeWords(queryWords);
        const CachedText               primary   = cacheText(primaryField);
        const CachedText               secondary = cacheText(secondaryField);
        const CachedText               tertiary  = cacheText(tertiaryField);

        return multiFieldScoreUtf8(words, normQuery.length(), primary, secondaryField.isEmpty() ? nullptr : &secondary, tertiaryField.isEmpty() ? nullptr : &tertiary,
                                   secondaryWeight, tertiaryWeight);
    }

    double FuzzyMatcher::fuzzyScore(const QString& query, const QString& text) {
        static const QRegularExpression kWhitespace(QStringLiteral(R"(\s+)"));

        if (query.isEmpty())
            return 0.0;

        const QString normQuery = normalizeText(query).trimmed();
        if (normQuery.isEmpty())
            return 0.0;

        const QStringList queryWords = normQuery.split(kWhitespace, Qt::SkipEmptyParts);

        return multiWordScore(queryWords, normalizeText(text));
    }

}
