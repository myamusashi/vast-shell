#include "EditDistance.hpp"

#include <qchar.h>
#include <qstringview.h>
#include <qtypes.h>

#include <algorithm>
#include <bit>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <limits>
#include <span>
#include <utility>
#include <vector>

namespace vast::edit {

    namespace {

        // Maximum row width kept on the stack for the >64-char banded fallback
        // before spilling to heap storage.
        constexpr qsizetype K_STACK_DP_LIMIT = 1024;

        struct SAffixPair {
            QStringView a;
            QStringView b;
            qsizetype   prefixLen = 0;
            qsizetype   suffixLen = 0;
        };

        // Strips identical leading and trailing QChars in O(affix).
        // Preserves OSA distance, Levenshtein distance, and shifts LCS length
        // by +(prefixLen + suffixLen).
        [[nodiscard]] SAffixPair stripCommonAffix(QStringView a, QStringView b) {
            const qsizetype minLen = std::min(a.size(), b.size());
            qsizetype       prefix = 0;
            while (prefix < minLen && a.at(prefix) == b.at(prefix))
                ++prefix;

            qsizetype aEnd   = a.size();
            qsizetype bEnd   = b.size();
            qsizetype suffix = 0;
            while (aEnd > prefix && bEnd > prefix && a.at(aEnd - 1) == b.at(bEnd - 1)) {
                --aEnd;
                --bEnd;
                ++suffix;
            }

            return {
                .a         = a.sliced(prefix, aEnd - prefix),
                .b         = b.sliced(prefix, bEnd - prefix),
                .prefixLen = prefix,
                .suffixLen = suffix,
            };
        }

        // Exact OSA distance test for maxDist <= 1.
        // Proof after common prefix & suffix stripping (so a'[0] != b'[0] and
        // a'[m'-1] != b'[n'-1] whenever both are non-empty):
        //   - Both empty            -> distance 0
        //   - One empty, other len1 -> distance 1 (single insert/delete)
        //   - Both len 1            -> distance 1 (single substitution)
        //   - Both len 2 & swapped  -> distance 1 (single adjacent swap)
        //   - Anything else         -> >= 2 (impossible to fix two distinct
        //                              mismatched endpoints with 1 edit).
        [[nodiscard]] int osaAtMostOne(QStringView a, QStringView b) {
            if (std::abs(a.size() - b.size()) > 1)
                return 2;

            const SAffixPair s = stripCommonAffix(a, b);
            const qsizetype  m = s.a.size();
            const qsizetype  n = s.b.size();

            if (m == 0 && n == 0)
                return 0;
            if (m == 0 || n == 0)
                return (std::max(m, n) == 1) ? 1 : 2;
            if (m == 1 && n == 1)
                return 1;
            if (m == 2 && n == 2 && s.a.at(0) == s.b.at(1) && s.a.at(1) == s.b.at(0))
                return 1;

            return 2;
        }

        // Exact OSA distance test for maxDist <= 2.
        // After stripping common prefix & suffix, s.a[0] != s.b[0], so every
        // optimal edit script must spend at least 1 edit at index 0:
        //   1. Delete s.a[0]
        //   2. Insert s.b[0]
        //   3. Substitute s.a[0] -> s.b[0]
        //   4. Adjacent transpose s.a[0..1] <-> s.b[0..1] (when applicable)
        // Each branch leaves at most 1 remaining edit, dispatched to O(n)
        // osaAtMostOne(). Zero heap allocations and zero bit-vector setup.
        [[nodiscard]] int osaAtMostTwo(QStringView a, QStringView b) {
            if (std::abs(a.size() - b.size()) > 2)
                return 3;

            const SAffixPair s = stripCommonAffix(a, b);
            const qsizetype  m = s.a.size();
            const qsizetype  n = s.b.size();

            if (m == 0 && n == 0)
                return 0;
            if (m == 0 || n == 0)
                return (std::max(m, n) <= 2) ? static_cast<int>(std::max(m, n)) : 3;
            if (m == 1 && n == 1)
                return 1;
            if (m == 2 && n == 2 && s.a.at(0) == s.b.at(1) && s.a.at(1) == s.b.at(0))
                return 1;

            int best = 3;
            // Branch 1: delete s.a[0]
            if (std::abs((m - 1) - n) <= 1)
                best = std::min(best, 1 + osaAtMostOne(s.a.sliced(1), s.b));
            if (best <= 2)
                return best;

            // Branch 2: insert s.b[0]
            if (std::abs(m - (n - 1)) <= 1)
                best = std::min(best, 1 + osaAtMostOne(s.a, s.b.sliced(1)));
            if (best <= 2)
                return best;

            // Branch 3: substitute s.a[0] -> s.b[0]
            if (std::abs((m - 1) - (n - 1)) <= 1)
                best = std::min(best, 1 + osaAtMostOne(s.a.sliced(1), s.b.sliced(1)));
            if (best <= 2)
                return best;

            // Branch 4: adjacent transposition s.a[0..1] <-> s.b[0..1]
            if (m >= 2 && n >= 2 && s.a.at(0) == s.b.at(1) && s.a.at(1) == s.b.at(0))
                best = std::min(best, 1 + osaAtMostOne(s.a.sliced(2), s.b.sliced(2)));

            return best;
        }

        // Hyyrö (2003) single-word bit-parallel OSA distance for pattern length
        // 1..64 ("A Bit-Vector Algorithm for Computing Levenshtein and Damerau
        // Edit Distances", Nordic Journal of Computing 10(1):29-39).
        //
        // Bit-vector invariants at column j (pattern index i in 0..m-1):
        //   vp[i]     = 1  iff  D[i+1, j] - D[i, j]     == +1  (vertical +1)
        //   vn[i]     = 1  iff  D[i+1, j] - D[i, j]     == -1  (vertical -1)
        //   d0[i]     = 1  iff  D[i+1, j] - D[i, j-1]   ==  0  (diagonal  0)
        //   hp[i]     = 1  iff  D[i+1, j] - D[i+1, j-1] == +1  (horizontal +1)
        //   hn[i]     = 1  iff  D[i+1, j] - D[i+1, j-1] == -1  (horizontal -1)
        //   pmPrev    = pattern match mask of text[j-1]
        //
        // Transposition rule:
        //   A restricted adjacent swap ending at (i, j) requires pattern[i] ==
        //   text[j-1] (bit i of pmPrev) and pattern[i-1] == text[j] (bit i-1 of
        //   pm). It achieves D[i+1, j] == D[i, j-1] (diagonal delta 0) iff the
        //   previous diagonal step at (i-1, j-1) had delta +1 (~d0 bit i-1 == 1).
        //   Merging `trans` into `eq = pm | trans` before Myers' carry addition
        //   propagates vertical -1 deltas down through `vp` identically to a
        //   direct character match.
        // Inline exact substring check for short pigeonhole pieces (2..8 QChars).
        // Avoids per-piece PLT calls into QtPrivate::findString on hot miss paths.
        [[nodiscard]] bool containsInline(QStringView haystack, QStringView piece) {
            const qsizetype n = haystack.size();
            const qsizetype p = piece.size();
            if (p == 0)
                return true;
            if (p > n)
                return false;

            const QChar* const h     = haystack.data();
            const QChar* const s     = piece.data();
            const QChar        first = s[0];
            const qsizetype    limit = n - p;

            if (p == 2) {
                const QChar second = s[1];
                for (qsizetype i = 0; i <= limit; ++i) {
                    if (h[i] == first && h[i + 1] == second)
                        return true;
                }
                return false;
            }

            if (p == 3) {
                const QChar second = s[1];
                const QChar third  = s[2];
                for (qsizetype i = 0; i <= limit; ++i) {
                    if (h[i] == first && h[i + 1] == second && h[i + 2] == third)
                        return true;
                }
                return false;
            }

            for (qsizetype i = 0; i <= limit; ++i) {
                if (h[i] != first)
                    continue;
                bool match = true;
                for (qsizetype k = 1; k < p; ++k) {
                    if (h[i + k] != s[k]) {
                        match = false;
                        break;
                    }
                }
                if (match)
                    return true;
            }
            return false;
        }

        // Exact gapped pigeonhole pre-filter for semi-global OSA with maxDist k:
        // Partition `pattern` (length m) into (k + 1) disjoint pieces of length
        // L = (m - k) / (k + 1), separated by 1-QChar gaps. Because every OSA
        // operation (insert, delete, substitute, or adjacent transposition
        // touching {i, i+1}) can disrupt at most ONE piece across a 1-QChar gap,
        // k edits can disrupt at most k pieces. Hence at least one piece MUST
        // occur verbatim in `haystack` (zero false negatives).
        // Activated when L >= 2 (e.g. m >= 5 for k=1, m >= 8 for k=2, m >= 11
        // for k=3), rejecting >95% of non-matching haystacks via an inline scan
        // before entering the bit-parallel DP loop.
        [[nodiscard]] bool hasGappedPigeonholeAnchor(QStringView pattern, QStringView haystack, int maxDist) {
            if (maxDist <= 0)
                return containsInline(haystack, pattern);

            const qsizetype m = pattern.size();
            const qsizetype k = static_cast<qsizetype>(maxDist);
            if (m <= k)
                return true;

            const qsizetype pieceLen = (m - k) / (k + 1);
            if (pieceLen < 2)
                return true;

            const qsizetype stride = pieceLen + 1;
            for (qsizetype r = 0; r <= k; ++r) {
                if (containsInline(haystack, pattern.sliced(r * stride, pieceLen)))
                    return true;
            }
            return false;
        }

        [[nodiscard]] int bitParallelGlobalOsa(const SPatternMasks& pat, QStringView text, int maxDist) {
            const qsizetype m = pat.length();
            const qsizetype n = text.size();

            if (std::abs(m - n) > maxDist)
                return maxDist + 1;
            if (n == 0)
                return (m <= maxDist) ? static_cast<int>(m) : (maxDist + 1);

            const std::uint64_t maskLast = std::uint64_t{1} << static_cast<unsigned>(m - 1);
            const QChar* const  data     = text.data();
            const bool          wide     = pat.hasWideChars();
            std::uint64_t       vp       = ~std::uint64_t{0};
            std::uint64_t       vn       = 0ULL;
            std::uint64_t       d0Prev   = 0ULL;
            std::uint64_t       pmPrev   = 0ULL;
            int                 score    = static_cast<int>(m);

            auto                step = [&](std::uint64_t pm) {
                const std::uint64_t trans = ((~d0Prev & pm) << 1U) & pmPrev;
                const std::uint64_t eq    = pm | trans;
                const std::uint64_t d0    = (((eq & vp) + vp) ^ vp) | eq | vn;
                const std::uint64_t hp    = vn | ~(d0 | vp);
                const std::uint64_t hn    = vp & d0;

                if ((hp & maskLast) != 0ULL)
                    ++score;
                else if ((hn & maskLast) != 0ULL)
                    --score;

                // Global edit distance has D[0, j] = j, so row 0 has horizontal
                // delta +1 on every column (inject bit 0 into hpShift).
                const std::uint64_t hpShift = (hp << 1U) | std::uint64_t{1};
                const std::uint64_t hnShift = hn << 1U;
                vp                          = hnShift | ~(d0 | hpShift);
                vn                          = hpShift & d0;

                d0Prev = d0;
                pmPrev = pm;
            };

            if (!wide) {
                for (qsizetype j = 0; j < n; ++j)
                    step(pat.asciiMaskFor(data[j]));
            } else {
                for (qsizetype j = 0; j < n; ++j)
                    step(pat.maskFor(data[j]));
            }

            return (score <= maxDist) ? score : (maxDist + 1);
        }

        // Banded Ukkonen 3-row OSA DP fallback for patterns longer than 64
        // QChars. Only computes columns within diagonal band [i - k, i + k],
        // early-exiting whenever a row's minimum exceeds maxDist.
        [[nodiscard]] int bandedGlobalOsaFallback(QStringView a, QStringView b, int maxDist) {
            if (a.size() > b.size())
                std::swap(a, b);

            const qsizetype m = a.size();
            const qsizetype n = b.size();
            if (n - m > maxDist)
                return maxDist + 1;
            if (m == 0)
                return (n <= maxDist) ? static_cast<int>(n) : (maxDist + 1);

            const int  inf      = maxDist + 1;
            const auto rowWidth = static_cast<std::size_t>(n + 1);

            auto       runBanded = [&](std::span<int> prev2, std::span<int> prev1, std::span<int> curr) -> int {
                for (std::size_t j = 0; j < rowWidth; ++j)
                    prev1[j] = (j <= static_cast<std::size_t>(maxDist)) ? static_cast<int>(j) : inf;

                for (qsizetype i = 1; i <= m; ++i) {
                    const qsizetype jMin = std::max<qsizetype>(1, i - maxDist);
                    const qsizetype jMax = std::min<qsizetype>(n, i + maxDist);

                    curr[0] = (i <= maxDist) ? static_cast<int>(i) : inf;
                    if (jMin > 1)
                        curr[static_cast<std::size_t>(jMin - 1)] = inf;
                    if (jMax < n)
                        curr[static_cast<std::size_t>(jMax + 1)] = inf;

                    int rowMin = curr[0];
                    for (qsizetype j = jMin; j <= jMax; ++j) {
                        const auto uj   = static_cast<std::size_t>(j);
                        const int  cost = (a.at(i - 1) == b.at(j - 1)) ? 0 : 1;
                        int        val  = std::min({prev1[uj] + 1, curr[uj - 1] + 1, prev1[uj - 1] + cost});

                        if (i > 1 && j > 1 && a.at(i - 1) == b.at(j - 2) && a.at(i - 2) == b.at(j - 1))
                            val = std::min(val, prev2[uj - 2] + 1);

                        curr[uj] = val;
                        rowMin   = std::min(rowMin, val);
                    }

                    if (rowMin > maxDist)
                        return inf;

                    std::swap(prev2, prev1);
                    std::swap(prev1, curr);
                }

                const int finalDist = prev1[static_cast<std::size_t>(n)];
                return (finalDist <= maxDist) ? finalDist : inf;
            };

            if (n <= K_STACK_DP_LIMIT) {
                std::array<int, static_cast<std::size_t>(K_STACK_DP_LIMIT + 1)> prev2Buf;
                std::array<int, static_cast<std::size_t>(K_STACK_DP_LIMIT + 1)> prev1Buf;
                std::array<int, static_cast<std::size_t>(K_STACK_DP_LIMIT + 1)> currBuf;
                std::fill_n(prev2Buf.begin(), rowWidth, inf);
                std::fill_n(prev1Buf.begin(), rowWidth, inf);
                std::fill_n(currBuf.begin(), rowWidth, inf);
                return runBanded(std::span<int>(prev2Buf).first(rowWidth), std::span<int>(prev1Buf).first(rowWidth), std::span<int>(currBuf).first(rowWidth));
            }

            std::vector<int> prev2(rowWidth, inf);
            std::vector<int> prev1(rowWidth, inf);
            std::vector<int> curr(rowWidth, inf);
            return runBanded(prev2, prev1, curr);
        }

        [[nodiscard]] bool isBoundaryChar(QChar ch) {
            return !ch.isLetterOrNumber();
        }

        // Scores how cleanly a semi-global substring match of length ~m ending
        // at `endPos` aligns with word/path boundaries in `haystack`:
        //   2 = starts and ends on word/path boundaries (full token match)
        //   1 = starts on a word/path boundary (prefix match)
        //   0 = interior match
        // Preferring full-token boundary alignment on distance ties prevents a
        // trailing transposition (e.g. "wallpapre" vs "wallpaper") from
        // stopping one character early as a trailing deletion ("wallpape").
        [[nodiscard]] int boundaryAlignmentRank(QStringView haystack, qsizetype endPos, qsizetype patternLen, int dist) {
            if (endPos < 0 || endPos >= haystack.size() || isBoundaryChar(haystack.at(endPos)))
                return 0;

            const qsizetype baseStart = endPos + 1 - patternLen;
            const qsizetype loStart   = baseStart - dist;
            const qsizetype hiStart   = std::min(endPos, baseStart + dist);
            bool            startOk   = (loStart <= 0);
            for (qsizetype s = std::max<qsizetype>(1, loStart); !startOk && s <= hiStart; ++s) {
                if (isBoundaryChar(haystack.at(s - 1)))
                    startOk = true;
            }

            const bool endOk = (endPos + 1 >= haystack.size()) || isBoundaryChar(haystack.at(endPos + 1));
            if (startOk && endOk)
                return 3;
            if (endOk)
                return 2;
            if (startOk)
                return 1;
            return 0;
        }

        // Sellers (1980) semi-global approximate substring OSA fallback for
        // patterns > 64 chars: D[0, j] = 0 for all j so a match can start
        // freely at any position in `haystack`.
        [[nodiscard]] SSubstringMatch semiGlobalOsaFallback(QStringView pattern, QStringView haystack, int maxDist) {
            const qsizetype m = pattern.size();
            const qsizetype n = haystack.size();
            if (m == 0 || n == 0 || maxDist < 0)
                return {};

            const auto       colHeight = static_cast<std::size_t>(m + 1);
            std::vector<int> prev2(colHeight, 0);
            std::vector<int> prev1(colHeight, 0);
            std::vector<int> curr(colHeight, 0);

            for (qsizetype i = 0; i <= m; ++i)
                prev1[static_cast<std::size_t>(i)] = static_cast<int>(i);

            int       bestDist         = maxDist + 1;
            qsizetype bestEnd          = -1;
            int       bestBoundaryRank = -1;

            for (qsizetype j = 1; j <= n; ++j) {
                curr[0] = 0;
                for (qsizetype i = 1; i <= m; ++i) {
                    const auto ui   = static_cast<std::size_t>(i);
                    const int  cost = (pattern.at(i - 1) == haystack.at(j - 1)) ? 0 : 1;
                    int        val  = std::min({prev1[ui] + 1, curr[ui - 1] + 1, prev1[ui - 1] + cost});
                    if (i > 1 && j > 1 && pattern.at(i - 1) == haystack.at(j - 2) && pattern.at(i - 2) == haystack.at(j - 1))
                        val = std::min(val, prev2[ui - 2] + 1);
                    curr[ui] = val;
                }

                const int d = curr[static_cast<std::size_t>(m)];
                if (d <= maxDist) {
                    const qsizetype endIdx = j - 1;
                    const int       rank   = boundaryAlignmentRank(haystack, endIdx, m, d);
                    if (d < bestDist || (d == bestDist && rank > bestBoundaryRank)) {
                        bestDist         = d;
                        bestEnd          = endIdx;
                        bestBoundaryRank = rank;
                    }
                }

                std::swap(prev2, prev1);
                std::swap(prev1, curr);
            }

            if (bestEnd < 0)
                return {};
            return {.distance = bestDist, .endPos = bestEnd, .matched = true};
        }

        // Hyyrö (2004) single-word bit-parallel LCS-length ("Bit-Parallel
        // LCS-length Computation Revisited", AWOCA 2004).
        //
        // Invariant: bit i of `s` is 0 iff LCS[i+1, j] - LCS[i, j] == 1, and
        // 1 iff 0. Starting from s = ~0 (all differences 0), each text char
        // updates s in four bitwise/arithmetic operations:
        //   u = s & pm
        //   s = (s + u) | (s - u)
        // Because u is a bit-subset of s, (s - u) never borrows across bits,
        // and carries in (s + u) only propagate leftward. At the end, the
        // number of 0-bits in the low `m` bits of `s` equals LCS(pattern, text).
        [[nodiscard]] qsizetype bitParallelLcs(const SPatternMasks& pat, QStringView text) {
            const qsizetype m = pat.length();
            if (m == 0 || text.isEmpty())
                return 0;

            const std::uint64_t allBits = (m == K_BIT_PARALLEL_MAX_LEN) ? ~std::uint64_t{0} : ((std::uint64_t{1} << static_cast<unsigned>(m)) - std::uint64_t{1});
            std::uint64_t       s       = allBits;

            for (const QChar ch : text) {
                const std::uint64_t pm = pat.maskFor(ch);
                const std::uint64_t u  = s & pm;
                s                      = (s + u) | (s - u);
            }

            return static_cast<qsizetype>(std::popcount((~s) & allBits));
        }

        // Standard 2-row LCS DP fallback for patterns > 64 chars.
        [[nodiscard]] qsizetype scalarLcsFallback(QStringView a, QStringView b) {
            if (a.size() > b.size())
                std::swap(a, b);
            const qsizetype m = a.size();
            const qsizetype n = b.size();
            if (m <= 0 || n <= 0)
                return 0;

            const auto             width = static_cast<std::size_t>(m) + 1U;
            std::vector<qsizetype> prev(width, 0);
            std::vector<qsizetype> curr(width, 0);

            for (qsizetype j = 1; j <= n; ++j) {
                const QChar bj = b.at(j - 1);
                for (qsizetype i = 1; i <= m; ++i) {
                    const auto ui = static_cast<std::size_t>(i);
                    if (a.at(i - 1) == bj)
                        curr.at(ui) = prev.at(ui - 1U) + 1;
                    else
                        curr.at(ui) = std::max(prev.at(ui), curr.at(ui - 1U));
                }
                std::swap(prev, curr);
            }
            return prev.at(static_cast<std::size_t>(m));
        }

    }

    SPatternMasks SPatternMasks::build(QStringView pattern) {
        SPatternMasks masks;
        if (pattern.isEmpty() || pattern.size() > K_BIT_PARALLEL_MAX_LEN)
            return masks;

        masks.mLength = pattern.size();
        for (qsizetype i = 0; i < pattern.size(); ++i) {
            const char16_t      code = pattern.at(i).unicode();
            const std::uint64_t bit  = std::uint64_t{1} << static_cast<unsigned>(i);

            if (code < 256) {
                masks.mAsciiMasks[code] |= bit;
                continue;
            }

            bool found = false;
            for (std::size_t w = 0; w < masks.mWideCount; ++w) {
                if (masks.mWideMasks[w].first == code) {
                    masks.mWideMasks[w].second |= bit;
                    found = true;
                    break;
                }
            }
            if (!found)
                masks.mWideMasks[masks.mWideCount++] = {code, bit};
        }

        return masks;
    }

    int boundedOsa(QStringView a, QStringView b, int maxDist) {
        if (maxDist < 0)
            return 0;
        if (std::abs(a.size() - b.size()) > maxDist)
            return maxDist + 1;

        if (maxDist == 0)
            return (a == b) ? 0 : 1;
        if (maxDist == 1)
            return osaAtMostOne(a, b);
        if (maxDist == 2)
            return osaAtMostTwo(a, b);

        const SAffixPair s       = stripCommonAffix(a, b);
        QStringView      shorter = s.a;
        QStringView      longer  = s.b;
        if (shorter.size() > longer.size())
            std::swap(shorter, longer);

        if (shorter.isEmpty())
            return (longer.size() <= maxDist) ? static_cast<int>(longer.size()) : (maxDist + 1);

        if (shorter.size() <= K_BIT_PARALLEL_MAX_LEN) {
            const SPatternMasks masks = SPatternMasks::build(shorter);
            return bitParallelGlobalOsa(masks, longer, maxDist);
        }

        return bandedGlobalOsaFallback(shorter, longer, maxDist);
    }

    int cachedOsa(const SPatternMasks& pat, QStringView pattern, QStringView text, int maxDist) {
        if (maxDist < 0)
            return 0;
        if (std::abs(pattern.size() - text.size()) > maxDist)
            return maxDist + 1;
        if (pattern.isEmpty())
            return (text.size() <= maxDist) ? static_cast<int>(text.size()) : (maxDist + 1);
        if (text.isEmpty())
            return (pattern.size() <= maxDist) ? static_cast<int>(pattern.size()) : (maxDist + 1);

        if (maxDist == 0)
            return (pattern == text) ? 0 : 1;
        if (maxDist == 1)
            return osaAtMostOne(pattern, text);

        if (pat.valid() && pat.length() == pattern.size())
            return bitParallelGlobalOsa(pat, text, maxDist);

        return boundedOsa(pattern, text, maxDist);
    }

    SSubstringMatch cachedSubstringOsa(const SPatternMasks& pat, QStringView pattern, QStringView haystack, int maxDist) {
        if (pattern.isEmpty() || haystack.isEmpty() || maxDist < 0)
            return {};

        // Exact gapped pigeonhole rejection before touching bit-parallel DP.
        if (!hasGappedPigeonholeAnchor(pattern, haystack, maxDist))
            return {};

        const qsizetype m = pattern.size();
        const qsizetype n = haystack.size();

        if (!pat.valid() || pat.length() != m)
            return semiGlobalOsaFallback(pattern, haystack, maxDist);

        // Sellers (1980) semi-global boundary condition on Hyyrö (2003)
        // bit-parallel OSA: row 0 has D[0, j] = 0 for every column j, so
        // horizontal delta at row 0 is 0 (hpShift = hp << 1, without `| 1`).
        const std::uint64_t maskLast         = std::uint64_t{1} << static_cast<unsigned>(m - 1);
        const QChar* const  data             = haystack.data();
        const bool          wide             = pat.hasWideChars();
        std::uint64_t       vp               = ~std::uint64_t{0};
        std::uint64_t       vn               = 0ULL;
        std::uint64_t       d0Prev           = 0ULL;
        std::uint64_t       pmPrev           = 0ULL;
        int                 score            = static_cast<int>(m);
        int                 bestDist         = maxDist + 1;
        qsizetype           bestEnd          = -1;
        int                 bestBoundaryRank = -1;

        auto                step = [&](qsizetype j, std::uint64_t pm) {
            const std::uint64_t trans = ((~d0Prev & pm) << 1U) & pmPrev;
            const std::uint64_t eq    = pm | trans;
            const std::uint64_t d0    = (((eq & vp) + vp) ^ vp) | eq | vn;
            const std::uint64_t hp    = vn | ~(d0 | vp);
            const std::uint64_t hn    = vp & d0;

            if ((hp & maskLast) != 0ULL)
                ++score;
            else if ((hn & maskLast) != 0ULL)
                --score;

            if (score <= maxDist) {
                const int rank = boundaryAlignmentRank(haystack, j, m, score);
                if (score < bestDist || (score == bestDist && rank > bestBoundaryRank)) {
                    bestDist         = score;
                    bestEnd          = j;
                    bestBoundaryRank = rank;
                }
            }

            const std::uint64_t hpShift = hp << 1U;
            const std::uint64_t hnShift = hn << 1U;
            vp                          = hnShift | ~(d0 | hpShift);
            vn                          = hpShift & d0;

            d0Prev = d0;
            pmPrev = pm;
        };

        if (!wide) {
            for (qsizetype j = 0; j < n; ++j)
                step(j, pat.asciiMaskFor(data[j]));
        } else {
            for (qsizetype j = 0; j < n; ++j)
                step(j, pat.maskFor(data[j]));
        }

        if (bestEnd < 0)
            return {};
        return {.distance = bestDist, .endPos = bestEnd, .matched = true};
    }

    SSubstringMatch substringOsa(QStringView pattern, QStringView haystack, int maxDist) {
        if (pattern.isEmpty() || haystack.isEmpty() || maxDist < 0)
            return {};
        if (!hasGappedPigeonholeAnchor(pattern, haystack, maxDist))
            return {};
        const SPatternMasks masks = SPatternMasks::build(pattern);
        return cachedSubstringOsa(masks, pattern, haystack, maxDist);
    }

    std::vector<int> alignSubstringMatch(QStringView needle, QStringView haystack, qsizetype endPos, int maxDist) {
        std::vector<int> positions;
        if (needle.isEmpty() || haystack.isEmpty() || endPos < 0 || endPos >= haystack.size() || maxDist < 0)
            return positions;

        const qsizetype m = needle.size();
        // A semi-global match ending at `endPos` with distance <= maxDist can
        // consume at most `m + maxDist` haystack characters.
        const qsizetype   windowStart = std::max<qsizetype>(0, endPos + 1 - m - maxDist);
        const qsizetype   windowLen   = endPos + 1 - windowStart;
        const QStringView window      = haystack.sliced(windowStart, windowLen);

        const auto        rows = static_cast<std::size_t>(m) + 1U;
        const auto        cols = static_cast<std::size_t>(windowLen) + 1U;
        if (windowLen <= 0 || rows > std::numeric_limits<std::size_t>::max() / cols)
            return positions;

        std::vector<int> dp(rows * cols, 0);

        auto             at = [&](qsizetype i, qsizetype j) -> int& { return dp.at(static_cast<std::size_t>(i) * cols + static_cast<std::size_t>(j)); };

        // Semi-global top row: free starting offset inside `window`.
        for (qsizetype i = 0; i <= m; ++i)
            at(i, 0) = static_cast<int>(i);

        for (qsizetype i = 1; i <= m; ++i) {
            for (qsizetype j = 1; j <= windowLen; ++j) {
                const int cost = (needle.at(i - 1) == window.at(j - 1)) ? 0 : 1;
                int       val  = std::min({at(i - 1, j) + 1, at(i, j - 1) + 1, at(i - 1, j - 1) + cost});
                if (i > 1 && j > 1 && needle.at(i - 1) == window.at(j - 2) && needle.at(i - 2) == window.at(j - 1))
                    val = std::min(val, at(i - 2, j - 2) + 1);
                at(i, j) = val;
            }
        }

        if (at(m, windowLen) > maxDist)
            return positions;

        // Backtrace from (m, windowLen) until i == 0 (free start along row 0).
        // Collect exact character matches and adjacent transposition pairs so
        // swapped letters highlight visibly as matched characters.
        qsizetype i = m;
        qsizetype j = windowLen;
        positions.reserve(static_cast<std::size_t>(m));

        while (i > 0 && j > 0) {
            const int cur = at(i, j);
            if (needle.at(i - 1) == window.at(j - 1) && cur == at(i - 1, j - 1)) {
                positions.push_back(static_cast<int>(windowStart + j - 1));
                --i;
                --j;
            } else if (i > 1 && j > 1 && needle.at(i - 1) == window.at(j - 2) && needle.at(i - 2) == window.at(j - 1) && cur == at(i - 2, j - 2) + 1) {
                positions.push_back(static_cast<int>(windowStart + j - 1));
                positions.push_back(static_cast<int>(windowStart + j - 2));
                i -= 2;
                j -= 2;
            } else if (cur == at(i - 1, j - 1) + 1) {
                // Substitution: skip the mismatched character in highlights.
                --i;
                --j;
            } else if (cur == at(i - 1, j) + 1) {
                --i;
            } else {
                --j;
            }
        }

        std::ranges::reverse(positions);
        return positions;
    }

    qsizetype lcsLength(QStringView a, QStringView b) {
        if (a.isEmpty() || b.isEmpty())
            return 0;

        const SAffixPair s       = stripCommonAffix(a, b);
        const qsizetype  affix   = s.prefixLen + s.suffixLen;
        QStringView      shorter = s.a;
        QStringView      longer  = s.b;
        if (shorter.size() > longer.size())
            std::swap(shorter, longer);

        if (shorter.isEmpty())
            return affix;

        if (shorter.size() <= K_BIT_PARALLEL_MAX_LEN) {
            const SPatternMasks masks = SPatternMasks::build(shorter);
            return affix + bitParallelLcs(masks, longer);
        }

        return affix + scalarLcsFallback(shorter, longer);
    }

    qsizetype cachedLcsLength(const SPatternMasks& pat, QStringView pattern, QStringView text) {
        if (pattern.isEmpty() || text.isEmpty())
            return 0;

        if (pat.valid() && pat.length() == pattern.size())
            return bitParallelLcs(pat, text);

        return lcsLength(pattern, text);
    }

    qsizetype indelDistance(QStringView a, QStringView b) {
        return a.size() + b.size() - 2 * lcsLength(a, b);
    }

    qsizetype cachedIndelDistance(const SPatternMasks& pat, QStringView pattern, QStringView text) {
        return pattern.size() + text.size() - 2 * cachedLcsLength(pat, pattern, text);
    }

    double indelRatio(QStringView a, QStringView b) {
        const qsizetype total = a.size() + b.size();
        if (total == 0)
            return 1.0;
        const qsizetype dist = indelDistance(a, b);
        return 1.0 - (static_cast<double>(dist) / static_cast<double>(total));
    }

    double cachedIndelRatio(const SPatternMasks& pat, QStringView pattern, QStringView text) {
        const qsizetype total = pattern.size() + text.size();
        if (total == 0)
            return 1.0;
        const qsizetype dist = cachedIndelDistance(pat, pattern, text);
        return 1.0 - (static_cast<double>(dist) / static_cast<double>(total));
    }

}
