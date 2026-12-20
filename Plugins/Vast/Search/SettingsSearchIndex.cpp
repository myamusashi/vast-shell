#include "SettingsSearchIndex.hpp"

#include "../Core/EditDistance.hpp"
#include "../Core/FuzzyCore.hpp"
#include "../Core/FuzzyMatcher.hpp"
#include "SettingsQmlScanner.hpp"

#include <qbytearray.h>
#include <qchar.h>
#include <qcoreapplication.h>
#include <qset.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtypes.h>

#include <algorithm>
#include <cmath>
#include <cstddef>
#include <utility>
#include <vector>

namespace vast {

    namespace {

        constexpr double K_WEIGHT_LABEL        = 1.00;
        constexpr double K_WEIGHT_TECHNICAL    = 0.95;
        constexpr double K_WEIGHT_SOURCE_LABEL = 0.92;
        constexpr double K_WEIGHT_CARD         = 0.78;
        constexpr double K_WEIGHT_SOURCE_CARD  = 0.74;
        constexpr double K_WEIGHT_PAGE         = 0.68;
        constexpr double K_WEIGHT_SOURCE_PAGE  = 0.64;
        constexpr double K_WEIGHT_EXTRA        = 0.62;
        constexpr double K_WEIGHT_DESC         = 0.52;
        constexpr double K_WEIGHT_SOURCE_DESC  = 0.48;

        constexpr double K_MIN_FINAL_SCORE   = 0.24;
        constexpr double K_TIE_EPSILON       = 0.01;
        constexpr double K_FZY_CONCISE_FLOOR = 0.55;
        constexpr double K_FZY_WORD_FLOOR    = 0.65;

        struct QueryToken {
            QString             text;
            QByteArray          utf8;
            qsizetype           charCount = 0;
            edit::SPatternMasks masks{};
        };

        QString translateText(const QString& context, const QString& sourceText) {
            if (sourceText.isEmpty() || context.isEmpty())
                return sourceText;
            const QByteArray ctxUtf8 = context.toUtf8();
            const QByteArray srcUtf8 = sourceText.toUtf8();
            return QCoreApplication::translate(ctxUtf8.constData(), srcUtf8.constData());
        }

        // Returns a normalized [0.0, 1.0] score for one query token against one
        // SearchField. `allowFullFzy` enables full-field fzy subsequence matching
        // for concise fields (label/card/page/key) while restricting long
        // descriptions to per-word subsequence matching to prevent scattered
        // false positives. `minRawScore` enables monotonic stage pruning when
        // another higher-weighted field has already scored better.
        double scoreTokenAgainstField(const QueryToken& tok, const QString& fieldNorm, const QByteArray& fieldUtf8, const QStringList& fieldWords,
                                      const std::vector<QByteArray>& fieldWordsUtf8, bool allowFullFzy, double minRawScore) {
            if (fieldNorm.isEmpty() || tok.text.isEmpty())
                return 0.0;

            if (fieldNorm == tok.text)
                return 1.0;

            double best = 0.0;

            // 1. Exact word & word-prefix match (max 0.96)
            for (qsizetype i = 0; i < fieldWords.size(); ++i) {
                const QString& w = fieldWords.at(i);
                if (w == tok.text) {
                    const double candidate = (i == 0) ? 0.96 : 0.94;
                    best                   = std::max(best, candidate);
                } else if (w.startsWith(tok.text)) {
                    const double coverage  = static_cast<double>(tok.charCount) / static_cast<double>(w.size());
                    const double firstBump = (i == 0) ? 0.03 : 0.0;
                    const double candidate = 0.80 + (0.10 * coverage) + firstBump;
                    best                   = std::max(best, candidate);
                }
            }
            if (best >= 0.80)
                return best;

            // 2. Contiguous substring match (max 0.74)
            if (minRawScore < 0.74 && fieldNorm.contains(tok.text)) {
                const double coverage  = std::min(1.0, static_cast<double>(tok.charCount) / static_cast<double>(fieldNorm.size()));
                const double candidate = 0.68 + (0.06 * coverage);
                best                   = std::max(best, candidate);
            }
            if (best > 0.0)
                return best;

            // 3. Fzy subsequence match (max 0.72 concise / 0.62 word)
            if (allowFullFzy && minRawScore < 0.72 && tok.charCount >= 2 && fieldUtf8.size() <= fzy::K_MATCH_MAX_LEN) {
                const fzy::ScoreOutcome outcome = fzy::scoredMatchUtf8(tok.utf8, tok.charCount, fieldUtf8);
                if (outcome.matched && outcome.score >= static_cast<double>(tok.charCount) * K_FZY_CONCISE_FLOOR) {
                    const double ratio     = std::clamp(outcome.score / (2.0 * static_cast<double>(tok.charCount)), 0.0, 1.0);
                    const double candidate = 0.45 + (0.27 * ratio);
                    best                   = std::max(best, candidate);
                }
            } else if (!allowFullFzy && minRawScore < 0.62 && tok.charCount >= 3) {
                for (const QByteArray& wUtf8 : fieldWordsUtf8) {
                    if (wUtf8.size() < tok.utf8.size() || wUtf8.size() > fzy::K_MATCH_MAX_LEN)
                        continue;
                    const fzy::ScoreOutcome outcome = fzy::scoredMatchUtf8(tok.utf8, tok.charCount, wUtf8);
                    if (outcome.matched && outcome.score >= static_cast<double>(tok.charCount) * K_FZY_WORD_FLOOR) {
                        const double ratio     = std::clamp(outcome.score / (2.0 * static_cast<double>(tok.charCount)), 0.0, 1.0);
                        const double candidate = 0.40 + (0.22 * ratio);
                        best                   = std::max(best, candidate);
                    }
                }
            }
            if (best > 0.0)
                return best;

            // 4. Per-word bit-parallel OSA typo fallback (max 0.56)
            if (minRawScore < 0.56 && tok.charCount >= 3) {
                const int maxDist = (tok.charCount <= 5) ? 1 : 2;
                for (const QString& w : fieldWords) {
                    if (w.size() < 3)
                        continue;
                    const int dist = edit::cachedOsa(tok.masks, tok.text, w, maxDist);
                    if (dist <= maxDist) {
                        const double maxLen    = static_cast<double>(std::max(tok.charCount, w.size()));
                        const double candidate = 0.42 + (0.14 * (1.0 - static_cast<double>(dist) / maxLen));
                        best                   = std::max(best, candidate);
                    }
                }
            }

            return best;
        }

        bool tokensAppearInOrder(const std::vector<QueryToken>& tokens, const QString& haystack) {
            qsizetype cursor = 0;
            for (const QueryToken& tok : tokens) {
                const qsizetype found = haystack.indexOf(tok.text, cursor);
                if (found < 0)
                    return false;
                cursor = found + tok.text.size();
            }
            return true;
        }

        // Maps each character of `text` to its lowercased, diacritic-stripped
        // representation while keeping original QChar indices for highlighting.
        void buildNormalizedCharMap(const QString& text, QString& normOut, std::vector<qsizetype>& origIndexOut) {
            normOut.clear();
            origIndexOut.clear();
            normOut.reserve(text.size());
            origIndexOut.reserve(static_cast<size_t>(text.size()));

            for (qsizetype i = 0; i < text.size(); ++i) {
                const QString decomp = QString(text.at(i)).normalized(QString::NormalizationForm_KD);
                for (const QChar dc : decomp) {
                    if (dc.category() == QChar::Mark_NonSpacing)
                        continue;
                    normOut.append(dc.toLower());
                    origIndexOut.push_back(i);
                }
            }
        }

    }

    QString SettingsSearchIndex::normalizeForSettings(const QString& text) {
        const QString decomposed = text.normalized(QString::NormalizationForm_KD);
        QString       out;
        out.reserve(decomposed.size());

        bool lastWasSpace = true;
        for (const QChar c : decomposed) {
            if (c.category() == QChar::Mark_NonSpacing)
                continue;
            if (c.isSpace()) {
                if (!lastWasSpace) {
                    out.append(QLatin1Char(' '));
                    lastWasSpace = true;
                }
                continue;
            }
            out.append(c.toLower());
            lastWasSpace = false;
        }

        if (out.endsWith(QLatin1Char(' ')))
            out.chop(1);

        return out;
    }

    QStringList SettingsSearchIndex::tokenizeWords(const QString& text) {
        const QStringList rawPieces = SettingsQmlScanner::splitIdentifierWords(text);
        QStringList       words;
        words.reserve(rawPieces.size());

        for (const QString& piece : rawPieces) {
            const QString norm = normalizeForSettings(piece);
            if (!norm.isEmpty())
                words.append(norm);
        }

        return words;
    }

    SettingsSearchIndex::SearchField SettingsSearchIndex::buildField(const QString& text) {
        SearchField field;
        if (text.trimmed().isEmpty())
            return field;

        field.normalized = normalizeForSettings(text);
        field.utf8       = field.normalized.toUtf8();
        field.words      = tokenizeWords(text);
        field.wordsUtf8.reserve(static_cast<size_t>(field.words.size()));
        for (const QString& w : std::as_const(field.words))
            field.wordsUtf8.push_back(w.toUtf8());

        return field;
    }

    void SettingsSearchIndex::rebuildEntryCache(IndexedEntry& item) {
        const SettingsRawEntry& raw = item.raw;

        // Dynamic schema entries (Hyprland) already come translated from QML's
        // qsTr() bindings; static QML-scanned entries are translated via
        // QCoreApplication::translate(context, source).
        if (raw.isDynamic) {
            item.pageLabel   = raw.pageLabel;
            item.groupLabel  = raw.groupLabel;
            item.cardTitle   = raw.cardTitle;
            item.optionLabel = SettingsQmlScanner::cleanOptionLabel(raw.optionLabel);
            item.description = raw.description;
        } else {
            item.pageLabel   = raw.pageLabel;
            item.groupLabel  = raw.groupLabel;
            item.cardTitle   = translateText(raw.translationContext, raw.cardTitle);
            item.optionLabel = SettingsQmlScanner::cleanOptionLabel(translateText(raw.translationContext, raw.optionLabel));
            item.description = translateText(raw.translationContext, raw.description);
        }

        const QString displayPrimary = item.optionLabel.isEmpty() ? item.cardTitle : item.optionLabel;
        const QString sourcePrimary  = raw.optionLabel.isEmpty() ? raw.cardKey : SettingsQmlScanner::cleanOptionLabel(raw.optionLabel);

        item.labelField = buildField(displayPrimary);
        if (normalizeForSettings(sourcePrimary) != item.labelField.normalized)
            item.sourceLabelField = buildField(sourcePrimary);
        else
            item.sourceLabelField = {};

        // Technical key includes both raw key (e.g. `general.gaps_in`) and
        // word-separated form (`general gaps in`).
        if (!raw.technicalKey.isEmpty()) {
            const QString expanded = raw.technicalKey + QLatin1Char(' ') + SettingsQmlScanner::splitIdentifierWords(raw.technicalKey).join(QLatin1Char(' '));
            item.technicalField    = buildField(expanded);
        } else {
            item.technicalField = {};
        }

        item.cardField = buildField(item.cardTitle);
        if (normalizeForSettings(raw.cardKey) != item.cardField.normalized)
            item.sourceCardField = buildField(raw.cardKey);
        else
            item.sourceCardField = {};

        const QString pageCombined       = item.groupLabel.isEmpty() ? item.pageLabel : (item.pageLabel + QLatin1Char(' ') + item.groupLabel);
        const QString sourcePageCombined = raw.sourceGroupLabel.isEmpty() ? raw.sourcePageLabel : (raw.sourcePageLabel + QLatin1Char(' ') + raw.sourceGroupLabel);
        item.pageField                   = buildField(pageCombined);
        if (normalizeForSettings(sourcePageCombined) != item.pageField.normalized)
            item.sourcePageField = buildField(sourcePageCombined);
        else
            item.sourcePageField = {};

        item.descriptionField = buildField(item.description);
        if (!raw.isDynamic && normalizeForSettings(raw.description) != item.descriptionField.normalized)
            item.sourceDescriptionField = buildField(raw.description);
        else
            item.sourceDescriptionField = {};

        item.extraTermsFields.clear();
        item.extraTermsFields.reserve(static_cast<size_t>(raw.extraTerms.size()));
        QSet<QString> seenTerms;
        for (const QString& term : raw.extraTerms) {
            const QString translated = raw.isDynamic ? term : translateText(raw.translationContext, term);
            const QString normT      = normalizeForSettings(translated);
            if (!normT.isEmpty() && !seenTerms.contains(normT)) {
                seenTerms.insert(normT);
                item.extraTermsFields.push_back(buildField(translated));
            }
            const QString normSrc = normalizeForSettings(term);
            if (!normSrc.isEmpty() && !seenTerms.contains(normSrc)) {
                seenTerms.insert(normSrc);
                item.extraTermsFields.push_back(buildField(term));
            }
        }

        item.combinedPathNorm = normalizeForSettings(item.pageLabel + QLatin1Char(' ') + item.cardTitle + QLatin1Char(' ') + displayPrimary);
    }

    void SettingsSearchIndex::setEntries(std::vector<SettingsRawEntry> entries) {
        mEntries.clear();
        mEntries.reserve(entries.size());
        for (auto& raw : entries) {
            IndexedEntry item;
            item.raw = std::move(raw);
            rebuildEntryCache(item);
            mEntries.push_back(std::move(item));
        }
    }

    void SettingsSearchIndex::retranslate() {
        for (IndexedEntry& item : mEntries)
            rebuildEntryCache(item);
    }

    void SettingsSearchIndex::clear() {
        mEntries.clear();
    }

    int SettingsSearchIndex::entryCount() const {
        return static_cast<int>(mEntries.size());
    }

    std::vector<SettingsSearchHit> SettingsSearchIndex::search(const QString& query, int maxResults) const {
        if (maxResults <= 0 || mEntries.empty())
            return {};

        const QString normQuery = normalizeForSettings(query);
        if (normQuery.isEmpty())
            return {};

        const QStringList rawWords = tokenizeWords(normQuery);
        if (rawWords.isEmpty())
            return {};

        std::vector<QueryToken> tokens;
        tokens.reserve(static_cast<size_t>(rawWords.size()));
        QSet<QString> seenTokens;
        for (const QString& w : rawWords) {
            if (seenTokens.contains(w))
                continue;
            seenTokens.insert(w);
            tokens.push_back({.text = w, .utf8 = w.toUtf8(), .charCount = w.size(), .masks = edit::SPatternMasks::build(w)});
        }

        struct ScoredCandidate {
            SettingsSearchHit hit;
            bool              isOption    = false;
            bool              labelHit    = false;
            qsizetype         labelLength = 0;
        };

        std::vector<ScoredCandidate> candidates;
        candidates.reserve(32);

        auto evalField = [](const QueryToken& tok, const SearchField& field, double weight, bool allowFullFzy, const QString& reason, double& bestScore, QString& bestReason) {
            if (field.normalized.isEmpty())
                return;
            // Upper-bound prune: even a perfect 1.0 cannot beat current best.
            if (weight <= bestScore)
                return;
            const double minRawScore = bestScore / weight;
            const double rawScore    = scoreTokenAgainstField(tok, field.normalized, field.utf8, field.words, field.wordsUtf8, allowFullFzy, minRawScore);
            const double weighted    = rawScore * weight;
            if (weighted > bestScore) {
                bestScore  = weighted;
                bestReason = reason;
            }
        };

        for (const IndexedEntry& item : mEntries) {
            double  totalScore = 0.0;
            bool    allMatched = true;
            bool    anyLabel   = false;
            bool    anyKey     = false;
            double  topTok     = -1.0;
            QString topReason;

            for (const QueryToken& tok : tokens) {
                double  bestTokScore = 0.0;
                QString bestTokReason;

                evalField(tok, item.labelField, K_WEIGHT_LABEL, true, QStringLiteral("label"), bestTokScore, bestTokReason);
                evalField(tok, item.technicalField, K_WEIGHT_TECHNICAL, true, QStringLiteral("key"), bestTokScore, bestTokReason);
                evalField(tok, item.sourceLabelField, K_WEIGHT_SOURCE_LABEL, true, QStringLiteral("label"), bestTokScore, bestTokReason);
                evalField(tok, item.cardField, K_WEIGHT_CARD, true, QStringLiteral("card"), bestTokScore, bestTokReason);
                evalField(tok, item.sourceCardField, K_WEIGHT_SOURCE_CARD, true, QStringLiteral("card"), bestTokScore, bestTokReason);
                evalField(tok, item.pageField, K_WEIGHT_PAGE, true, QStringLiteral("page"), bestTokScore, bestTokReason);
                evalField(tok, item.sourcePageField, K_WEIGHT_SOURCE_PAGE, true, QStringLiteral("page"), bestTokScore, bestTokReason);

                for (const SearchField& extra : item.extraTermsFields)
                    evalField(tok, extra, K_WEIGHT_EXTRA, true, QStringLiteral("term"), bestTokScore, bestTokReason);

                evalField(tok, item.descriptionField, K_WEIGHT_DESC, false, QStringLiteral("description"), bestTokScore, bestTokReason);
                evalField(tok, item.sourceDescriptionField, K_WEIGHT_SOURCE_DESC, false, QStringLiteral("description"), bestTokScore, bestTokReason);

                if (bestTokScore <= 0.0) {
                    allMatched = false;
                    break;
                }

                if (bestTokReason == QLatin1String("label"))
                    anyLabel = true;
                else if (bestTokReason == QLatin1String("key"))
                    anyKey = true;

                if (bestTokScore > topTok) {
                    topTok    = bestTokScore;
                    topReason = bestTokReason;
                }
                totalScore += bestTokScore;
            }

            if (!allMatched)
                continue;

            double finalScore = totalScore / static_cast<double>(tokens.size());

            // Multi-word phrase & ordering bonuses
            if (tokens.size() >= 2) {
                if (item.labelField.normalized.contains(normQuery) || item.sourceLabelField.normalized.contains(normQuery))
                    finalScore += 0.18;
                else if (item.cardField.normalized.contains(normQuery) || item.technicalField.normalized.contains(normQuery))
                    finalScore += 0.12;
                else if (tokensAppearInOrder(tokens, item.combinedPathNorm))
                    finalScore += 0.06;
            }

            const bool isOption = !item.optionLabel.isEmpty();
            if (isOption && (anyLabel || anyKey))
                finalScore += 0.05;

            if (finalScore < K_MIN_FINAL_SCORE)
                continue;

            // Surface description/key snippet cleanly when match wasn't solely
            // on the primary label.
            QString reason = topReason;
            if (anyKey && !anyLabel)
                reason = QStringLiteral("key");
            else if (!anyLabel && !anyKey && topReason == QLatin1String("description"))
                reason = QStringLiteral("description");

            SettingsSearchHit hit;
            hit.pageIndex     = item.raw.pageIndex;
            hit.pageLabel     = item.pageLabel;
            hit.groupLabel    = item.groupLabel;
            hit.pageIcon      = item.raw.pageIcon;
            hit.cardTitle     = item.cardTitle;
            hit.cardKey       = item.raw.cardKey;
            hit.optionLabel   = item.optionLabel;
            hit.optionKey     = item.raw.optionKey;
            hit.description   = item.description;
            hit.technicalKey  = item.raw.technicalKey;
            hit.matchedReason = reason;
            hit.score         = finalScore;

            const QString primaryTitle = isOption ? item.optionLabel : item.cardTitle;
            candidates.push_back({.hit = std::move(hit), .isOption = isOption, .labelHit = (anyLabel || anyKey), .labelLength = primaryTitle.size()});
        }

        std::ranges::sort(candidates, [](const ScoredCandidate& a, const ScoredCandidate& b) {
            if (std::abs(a.hit.score - b.hit.score) < K_TIE_EPSILON) {
                if (a.labelHit != b.labelHit)
                    return a.labelHit;
                if (a.isOption != b.isOption)
                    return a.isOption;
                if (a.labelLength != b.labelLength)
                    return a.labelLength < b.labelLength;
                return a.hit.pageIndex < b.hit.pageIndex;
            }
            return a.hit.score > b.hit.score;
        });

        // Deduplicate: drop a card-only entry if an option inside the same
        // (page, card) already appears earlier with the same normalized title.
        QSet<QString>                  seenOptionKeys;
        std::vector<SettingsSearchHit> out;
        out.reserve(static_cast<size_t>(maxResults));

        for (const ScoredCandidate& cand : candidates) {
            if (std::cmp_greater_equal(out.size(), maxResults))
                break;

            const QString primaryNorm = normalizeForSettings(cand.isOption ? cand.hit.optionLabel : cand.hit.cardTitle);
            const QString dedupKey    = QString::number(cand.hit.pageIndex) + QLatin1Char('|') + normalizeForSettings(cand.hit.cardKey) + QLatin1Char('|') + primaryNorm;

            if (seenOptionKeys.contains(dedupKey))
                continue;
            seenOptionKeys.insert(dedupKey);
            out.push_back(cand.hit);
        }

        return out;
    }

    QString SettingsSearchIndex::highlightHtml(const QString& text, const QString& query, const QString& color) {
        if (text.isEmpty())
            return {};

        const QStringList tokens = tokenizeWords(query);
        if (tokens.isEmpty())
            return FuzzyMatcher::escapeHtml(text);

        QString                normText;
        std::vector<qsizetype> origIndices;
        buildNormalizedCharMap(text, normText, origIndices);
        if (normText.isEmpty())
            return FuzzyMatcher::escapeHtml(text);

        std::vector<bool> highlighted(static_cast<size_t>(text.size()), false);
        bool              anyHit = false;

        for (const QString& tok : tokens) {
            if (tok.isEmpty())
                continue;

            // Prefer word-boundary match, then any contiguous substring match.
            qsizetype matchPos = -1;
            qsizetype searchAt = 0;
            while (searchAt < normText.size()) {
                const qsizetype found = normText.indexOf(tok, searchAt);
                if (found < 0)
                    break;
                if (matchPos < 0)
                    matchPos = found;
                const bool atBoundary = (found == 0) || !normText.at(found - 1).isLetterOrNumber();
                if (atBoundary) {
                    matchPos = found;
                    break;
                }
                searchAt = found + 1;
            }

            if (matchPos >= 0) {
                for (qsizetype k = 0; k < tok.size(); ++k) {
                    const qsizetype origIdx                      = origIndices.at(static_cast<size_t>(matchPos + k));
                    highlighted.at(static_cast<size_t>(origIdx)) = true;
                }
                anyHit = true;
                continue;
            }

            // Fallback 1: fzy optimal-alignment positions for subsequence token.
            // If fzy only matched by jumping across a wide gap (e.g. "wallpapre"
            // grabbing the trailing 'e' of "& Style"), prefer a tight 1-edit
            // contiguous OSA match when one exists.
            bool matchedToken = false;
            if (tok.size() >= 2 && normText.size() <= fzy::K_MATCH_MAX_LEN) {
                const fzy::MatchResult res = fzy::matchPositions(tok, normText);
                if (res.matched && res.score >= static_cast<double>(tok.size()) * K_FZY_CONCISE_FLOOR && !res.positions.empty()) {
                    const auto fzySpan = static_cast<qsizetype>(res.positions.back()) - static_cast<qsizetype>(res.positions.front()) + 1;
                    if (tok.size() >= 4 && fzySpan > tok.size() + 2) {
                        const int                   maxDist = (tok.size() <= 5) ? 1 : 2;
                        const edit::SSubstringMatch tight   = edit::substringOsa(tok, normText, maxDist);
                        if (tight.matched) {
                            const std::vector<int> positions = edit::alignSubstringMatch(tok, normText, tight.endPos, tight.distance);
                            for (const int pos : positions) {
                                if (pos >= 0 && static_cast<size_t>(pos) < origIndices.size())
                                    highlighted.at(static_cast<size_t>(origIndices.at(static_cast<size_t>(pos)))) = true;
                            }
                            anyHit       = anyHit || !positions.empty();
                            matchedToken = !positions.empty();
                        }
                    }

                    if (!matchedToken) {
                        for (const int pos : res.positions) {
                            if (pos >= 0 && static_cast<size_t>(pos) < origIndices.size())
                                highlighted.at(static_cast<size_t>(origIndices.at(static_cast<size_t>(pos)))) = true;
                        }
                        anyHit       = true;
                        matchedToken = true;
                    }
                }
            }

            // Fallback 2: typo-aware semi-global OSA alignment (e.g. "walpapre" -> "Wallpaper")
            if (!matchedToken && tok.size() >= 3) {
                const int                   maxDist = (tok.size() <= 5) ? 1 : 2;
                const edit::SSubstringMatch sub     = edit::substringOsa(tok, normText, maxDist);
                if (sub.matched) {
                    const std::vector<int> positions = edit::alignSubstringMatch(tok, normText, sub.endPos, sub.distance);
                    for (const int pos : positions) {
                        if (pos >= 0 && static_cast<size_t>(pos) < origIndices.size())
                            highlighted.at(static_cast<size_t>(origIndices.at(static_cast<size_t>(pos)))) = true;
                    }
                    anyHit = anyHit || !positions.empty();
                }
            }
        }

        if (!anyHit)
            return FuzzyMatcher::escapeHtml(text);

        QString   out;
        qsizetype i = 0;
        while (i < text.size()) {
            const bool      isHl  = highlighted.at(static_cast<size_t>(i));
            const qsizetype start = i;
            while (i < text.size() && highlighted.at(static_cast<size_t>(i)) == isHl)
                ++i;

            const QString chunk = FuzzyMatcher::escapeHtml(text.mid(start, i - start));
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

}
