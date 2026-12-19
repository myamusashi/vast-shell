#pragma once

#include <qchar.h>
#include <qstringview.h>
#include <qtypes.h>

#include <array>
#include <cstdint>
#include <utility>
#include <vector>

namespace vast::edit {

    // Maximum pattern length handled by the single-word uint64_t bit-parallel
    // kernels (Hyyrö OSA, Sellers semi-global OSA, Hyyrö LCSseq). Patterns
    // longer than this transparently fall back to stack-buffered banded DP.
    inline constexpr qsizetype K_BIT_PARALLEL_MAX_LEN = 64;

    // Precomputed per-character occurrence bitmasks for a query pattern of
    // length 1..64. Bit `i` of `maskFor(c)` is 1 iff `pattern[i] == c`.
    //
    // Layout:
    //   - Code points < 256 (ASCII + Latin-1, covering almost all normalized
    //     launcher/settings text) index directly into a 2 KB L1-hot LUT.
    //   - Code points >= 256 (CJK, Cyrillic, emoji, etc.) are stored in a tiny
    //     inline array (at most 64 distinct code points exist in a <= 64-char
    //     pattern), guaranteeing zero heap allocations in every case.
    struct SPatternMasks {
        std::array<std::uint64_t, 256>                     mAsciiMasks{};
        std::array<std::pair<char16_t, std::uint64_t>, 64> mWideMasks{};
        std::size_t                                        mWideCount = 0;
        qsizetype                                          mLength    = 0;

        [[nodiscard]] static SPatternMasks                 build(QStringView pattern);

        [[nodiscard]] bool                                 valid() const {
            return mLength > 0 && mLength <= K_BIT_PARALLEL_MAX_LEN;
        }

        [[nodiscard]] qsizetype length() const {
            return mLength;
        }

        [[nodiscard]] bool hasWideChars() const {
            return mWideCount != 0;
        }

        [[nodiscard]] std::uint64_t asciiMaskFor(QChar ch) const {
            const char16_t code = ch.unicode();
            return (code < 256) ? mAsciiMasks[code] : 0ULL;
        }

        [[nodiscard]] std::uint64_t maskFor(QChar ch) const {
            const char16_t code = ch.unicode();
            if (code < 256)
                return mAsciiMasks[code];
            for (std::size_t i = 0; i < mWideCount; ++i) {
                if (mWideMasks[i].first == code)
                    return mWideMasks[i].second;
            }
            return 0ULL;
        }
    };

    // Result of a semi-global approximate substring OSA search (Sellers 1980
    // boundary condition on Hyyrö 2003 bit-parallel OSA).
    // `endPos` is the inclusive ending QChar index in the haystack where the
    // best-scoring substring terminates (-1 when !matched).
    struct SSubstringMatch {
        int       distance = 0;
        qsizetype endPos   = -1;
        bool      matched  = false;
    };

    // Optimal String Alignment (restricted Damerau-Levenshtein) distance with
    // upper bound `maxDist`. Operations: insert, delete, substitute, and
    // adjacent transposition (cost 1 each; no substring edited more than once).
    // Returns a value > maxDist (specifically maxDist + 1) when the true
    // distance exceeds `maxDist`.
    //
    // Dispatch:
    //   1. O(1) length-difference rejection
    //   2. Common prefix/suffix stripping
    //   3. Exact linear-time hypothesis check for maxDist <= 2 (zero DP setup)
    //   4. Hyyrö (2003) uint64_t bit-parallel OSA for shorter <= 64
    //   5. Banded Ukkonen 3-row OSA DP for shorter > 64
    [[nodiscard]] int boundedOsa(QStringView a, QStringView b, int maxDist);

    // Hot-path global OSA using a precomputed SPatternMasks (built once per
    // query word per keystroke). Returns `maxDist + 1` if distance > maxDist.
    [[nodiscard]] int cachedOsa(const SPatternMasks& pat, QStringView pattern, QStringView text, int maxDist);

    // Hot-path O(n) semi-global approximate substring OSA: finds the minimum
    // OSA distance of `pattern` against *any* contiguous substring of
    // `haystack`, returning the best distance <= maxDist and its inclusive
    // ending QChar index. Ties prefer spans starting at a word/path boundary.
    [[nodiscard]] SSubstringMatch cachedSubstringOsa(const SPatternMasks& pat, QStringView pattern, QStringView haystack, int maxDist);

    // Uncached convenience overload for one-shot callers (e.g., render-time
    // highlighting): runs the O(n) gapped pigeonhole anchor check BEFORE
    // constructing SPatternMasks so misses avoid zeroing the 2 KB ASCII LUT.
    [[nodiscard]] SSubstringMatch substringOsa(QStringView pattern, QStringView haystack, int maxDist);

    // Render-only alignment recovery for UI highlighting: given a substring
    // match ending at `endPos` with distance <= `maxDist`, runs a tiny local
    // OSA backtrace over the matched haystack slice and returns strictly
    // ascending QChar indices in `haystack` that aligned to `needle` (exact
    // matches and adjacent transpositions).
    [[nodiscard]] std::vector<int> alignSubstringMatch(QStringView needle, QStringView haystack, qsizetype endPos, int maxDist);

    // Bit-parallel Longest Common Subsequence length (Hyyrö 2004) and derived
    // Indel metrics (insert/delete only; substitution costs 2).
    //   indelDistance(a, b) = |a| + |b| - 2 * lcsLength(a, b)
    //   indelRatio(a, b)    = 1.0 - indelDistance / (|a| + |b|)  in [0.0, 1.0]
    [[nodiscard]] qsizetype lcsLength(QStringView a, QStringView b);
    [[nodiscard]] qsizetype cachedLcsLength(const SPatternMasks& pat, QStringView pattern, QStringView text);
    [[nodiscard]] qsizetype indelDistance(QStringView a, QStringView b);
    [[nodiscard]] qsizetype cachedIndelDistance(const SPatternMasks& pat, QStringView pattern, QStringView text);
    [[nodiscard]] double    indelRatio(QStringView a, QStringView b);
    [[nodiscard]] double    cachedIndelRatio(const SPatternMasks& pat, QStringView pattern, QStringView text);

}
