#include "OcrTextSelectionController.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

namespace vast::capture {

    namespace {
        constexpr double   K_WORD_HIT_EXPAND_PX = 4.0;
        constexpr int      K_DRAG_THRESHOLD_PX  = 3;

        [[nodiscard]] bool isCjkCodePoint(char32_t cp) {
            return (cp >= 0x3040u && cp <= 0x30FFu) || // Hiragana & Katakana
                (cp >= 0x3400u && cp <= 0x4DBFu) ||    // CJK Extension A
                (cp >= 0x4E00u && cp <= 0x9FFFu) ||    // CJK Unified Ideographs
                (cp >= 0xAC00u && cp <= 0xD7AFu) ||    // Hangul Syllables
                (cp >= 0xF900u && cp <= 0xFAFFu) ||    // CJK Compatibility Ideographs
                (cp >= 0xFF00u && cp <= 0xFFEFu);      // Fullwidth Forms
        }

        [[nodiscard]] bool shouldOmitSpaceBetween(const QString& prev, const QString& next) {
            if (prev.isEmpty() || next.isEmpty())
                return false;
            const char32_t lastCp  = prev.back().unicode();
            const char32_t firstCp = next.front().unicode();
            return isCjkCodePoint(lastCp) && isCjkCodePoint(firstCp);
        }

        [[nodiscard]] double squaredDistanceToRect(double px, double py, const QRectF& rect) {
            const double dx = px < rect.left() ? (rect.left() - px) : (px > rect.right() ? (px - rect.right()) : 0.0);
            const double dy = py < rect.top() ? (rect.top() - py) : (py > rect.bottom() ? (py - rect.bottom()) : 0.0);
            return dx * dx + dy * dy;
        }
    } // namespace

    COcrTextSelectionController::COcrTextSelectionController(QObject* parent) : QObject(parent) {}

    void COcrTextSelectionController::loadWords(const QVariantList& normalizedWords, int selectionX, int selectionY, int selectionWidth, int selectionHeight,
                                                const QString& fullText) {
        mWords.clear();
        mWords.reserve(normalizedWords.size());

        const double selX = static_cast<double>(selectionX);
        const double selY = static_cast<double>(selectionY);
        const double selW = static_cast<double>(std::max(1, selectionWidth));
        const double selH = static_cast<double>(std::max(1, selectionHeight));

        for (const QVariant& entry : normalizedWords) {
            const QVariantMap map  = entry.toMap();
            const QString     text = map.value(QStringLiteral("text")).toString();
            if (text.isEmpty())
                continue;

            const double nx = map.value(QStringLiteral("x")).toDouble();
            const double ny = map.value(QStringLiteral("y")).toDouble();
            const double nw = map.value(QStringLiteral("width")).toDouble();
            const double nh = map.value(QStringLiteral("height")).toDouble();
            if (nw <= 0.0 || nh <= 0.0)
                continue;

            mWords.push_back(SPositionedWord{
                .text           = text,
                .virtualRect    = QRectF(selX + nx * selW, selY + ny * selH, nw * selW, nh * selH),
                .lineIndex      = map.value(QStringLiteral("lineIndex")).toInt(),
                .paragraphIndex = map.value(QStringLiteral("paragraphIndex")).toInt(),
            });
        }

        mAllText   = fullText.isEmpty() && !mWords.isEmpty() ? buildRangeText(0, static_cast<int>(mWords.size()) - 1) : fullText;
        mActive    = !mWords.isEmpty() || !mAllText.isEmpty();
        mDragging  = false;
        mDragMoved = false;
        mHasCursor = false;
        mHoveredWordText.clear();
        mAnchorWord     = -1;
        mSelectionStart = -1;
        mSelectionEnd   = -1;
        mSelectedText.clear();
        ++mRevision;

        Q_EMIT stateChanged();
        Q_EMIT selectionChanged();
        Q_EMIT cursorChanged();
    }

    void COcrTextSelectionController::clear() {
        if (!mActive && mWords.isEmpty() && !hasSelection() && mAllText.isEmpty() && !mHasCursor)
            return;

        mActive    = false;
        mDragging  = false;
        mDragMoved = false;
        mHasCursor = false;
        mHoveredWordText.clear();
        mAnchorWord     = -1;
        mSelectionStart = -1;
        mSelectionEnd   = -1;
        mAllText.clear();
        mSelectedText.clear();
        mWords.clear();
        ++mRevision;

        Q_EMIT stateChanged();
        Q_EMIT selectionChanged();
        Q_EMIT cursorChanged();
    }

    void COcrTextSelectionController::clearTextSelection() {
        mDragging   = false;
        mDragMoved  = false;
        mAnchorWord = -1;
        setSelectionRange(-1, -1);
    }

    void COcrTextSelectionController::selectAll() {
        if (mWords.isEmpty())
            return;
        mDragging   = false;
        mDragMoved  = false;
        mAnchorWord = 0;
        setSelectionRange(0, static_cast<int>(mWords.size()) - 1);
    }

    void COcrTextSelectionController::pointerPress(int vx, int vy) {
        if (!mActive || mWords.isEmpty())
            return;

        updateCursor(vx, vy);
        mPressX    = vx;
        mPressY    = vy;
        mDragMoved = false;

        const int hit = hitTestWord(vx, vy, K_WORD_HIT_EXPAND_PX);
        if (hit >= 0) {
            mAnchorWord = hit;
            mDragging   = true;
            setSelectionRange(hit, hit);
            return;
        }

        // Pressing in whitespace between/around words arms a drag-start from the nearest word,
        // while a plain click without dragging clears any existing selection.
        mAnchorWord = nearestWordInReadingOrder(vx, vy);
        mDragging   = true;
        setSelectionRange(-1, -1);
    }

    void COcrTextSelectionController::pointerMove(int vx, int vy) {
        if (!mActive || mWords.isEmpty())
            return;

        updateCursor(vx, vy);
        if (!mDragging)
            return;

        if (!mDragMoved && (std::abs(vx - mPressX) >= K_DRAG_THRESHOLD_PX || std::abs(vy - mPressY) >= K_DRAG_THRESHOLD_PX))
            mDragMoved = true;

        if (!mDragMoved && !hasSelection())
            return;

        if (mAnchorWord < 0)
            mAnchorWord = nearestWordInReadingOrder(mPressX, mPressY);
        if (mAnchorWord < 0)
            return;

        int focus = hitTestWord(vx, vy, K_WORD_HIT_EXPAND_PX);
        if (focus < 0)
            focus = nearestWordInReadingOrder(vx, vy);
        if (focus < 0)
            return;

        setSelectionRange(std::min(mAnchorWord, focus), std::max(mAnchorWord, focus));
    }

    void COcrTextSelectionController::pointerRelease(int vx, int vy) {
        if (!mDragging)
            return;

        if (mDragMoved)
            pointerMove(vx, vy);
        else
            updateCursor(vx, vy);

        mDragging = false;
        Q_EMIT selectionChanged();
    }

    void COcrTextSelectionController::pointerLeave() {
        if (mDragging || (!mHasCursor && mHoveredWordText.isEmpty()))
            return;
        mHasCursor = false;
        mHoveredWordText.clear();
        Q_EMIT cursorChanged();
    }

    void COcrTextSelectionController::doubleClick(int vx, int vy) {
        if (!mActive || mWords.isEmpty())
            return;

        const int hit = hitTestWord(vx, vy, K_WORD_HIT_EXPAND_PX);
        if (hit < 0)
            return;

        mDragging   = false;
        mAnchorWord = hit;
        setSelectionRange(hit, hit);
    }

    void COcrTextSelectionController::tripleClick(int vx, int vy) {
        if (!mActive || mWords.isEmpty())
            return;

        const int hit = hitTestWord(vx, vy, K_WORD_HIT_EXPAND_PX);
        if (hit < 0)
            return;

        const int targetLine = mWords.at(hit).lineIndex;
        int       first      = hit;
        int       last       = hit;
        while (first > 0 && mWords.at(first - 1).lineIndex == targetLine)
            --first;
        while (last + 1 < mWords.size() && mWords.at(last + 1).lineIndex == targetLine)
            ++last;

        mDragging   = false;
        mAnchorWord = first;
        setSelectionRange(first, last);
    }

    bool COcrTextSelectionController::isPointOverWord(int vx, int vy) const {
        return mActive && hitTestWord(vx, vy, K_WORD_HIT_EXPAND_PX) >= 0;
    }

    QVariantList COcrTextSelectionController::wordsForScreen(int screenX, int screenY, int screenWidth, int screenHeight) const {
        QVariantList result;
        if (!mActive || mWords.isEmpty() || screenWidth <= 0 || screenHeight <= 0)
            return result;

        const QRectF screenRect(static_cast<double>(screenX), static_cast<double>(screenY), static_cast<double>(screenWidth), static_cast<double>(screenHeight));
        const int    count = static_cast<int>(mWords.size());
        result.reserve(count);

        for (int i = 0; i < count; ++i) {
            const SPositionedWord& word = mWords.at(i);
            const QRectF           hit  = word.virtualRect.intersected(screenRect);
            if (hit.isEmpty())
                continue;

            const bool selected = hasSelection() && i >= mSelectionStart && i <= mSelectionEnd;
            result.push_back(QVariantMap{
                {QStringLiteral("index"), i},
                {QStringLiteral("x"), hit.x() - screenRect.x()},
                {QStringLiteral("y"), hit.y() - screenRect.y()},
                {QStringLiteral("width"), hit.width()},
                {QStringLiteral("height"), hit.height()},
                {QStringLiteral("text"), word.text},
                {QStringLiteral("selected"), selected},
            });
        }
        return result;
    }

    int COcrTextSelectionController::hitTestWord(int vx, int vy, double expandPx) const {
        const double px = static_cast<double>(vx);
        const double py = static_cast<double>(vy);

        int          bestIndex  = -1;
        double       bestDistSq = std::numeric_limits<double>::max();
        const int    count      = static_cast<int>(mWords.size());

        for (int i = 0; i < count; ++i) {
            const QRectF expanded = mWords.at(i).virtualRect.adjusted(-expandPx, -expandPx, expandPx, expandPx);
            if (!expanded.contains(px, py))
                continue;
            const double distSq = squaredDistanceToRect(px, py, mWords.at(i).virtualRect);
            if (distSq < bestDistSq) {
                bestDistSq = distSq;
                bestIndex  = i;
            }
        }
        return bestIndex;
    }

    int COcrTextSelectionController::nearestWordInReadingOrder(int vx, int vy) const {
        if (mWords.isEmpty())
            return -1;

        const double px    = static_cast<double>(vx);
        const double py    = static_cast<double>(vy);
        const int    count = static_cast<int>(mWords.size());

        // Prefer words on the same horizontal band (vertical overlap with cursor Y) before falling back to 2D distance.
        int    bestSameLineIndex = -1;
        double bestSameLineDistX = std::numeric_limits<double>::max();
        int    bestOverallIndex  = 0;
        double bestOverallDistSq = std::numeric_limits<double>::max();

        for (int i = 0; i < count; ++i) {
            const QRectF& rect = mWords.at(i).virtualRect;
            if (py >= rect.top() - 4.0 && py <= rect.bottom() + 4.0) {
                const double dx = px < rect.left() ? (rect.left() - px) : (px > rect.right() ? (px - rect.right()) : 0.0);
                if (dx < bestSameLineDistX) {
                    bestSameLineDistX = dx;
                    bestSameLineIndex = i;
                }
            }

            // Weight vertical distance slightly heavier than horizontal so dragging across lines snaps cleanly.
            const double dx     = px < rect.left() ? (rect.left() - px) : (px > rect.right() ? (px - rect.right()) : 0.0);
            const double dy     = py < rect.top() ? (rect.top() - py) : (py > rect.bottom() ? (py - rect.bottom()) : 0.0);
            const double distSq = dx * dx + (dy * 2.5) * (dy * 2.5);
            if (distSq < bestOverallDistSq) {
                bestOverallDistSq = distSq;
                bestOverallIndex  = i;
            }
        }

        return bestSameLineIndex >= 0 ? bestSameLineIndex : bestOverallIndex;
    }

    QString COcrTextSelectionController::buildRangeText(int startIndex, int endIndex) const {
        if (startIndex < 0 || endIndex < startIndex || endIndex >= mWords.size())
            return {};

        QString out;
        for (int i = startIndex; i <= endIndex; ++i) {
            const SPositionedWord& word = mWords.at(i);
            if (i > startIndex) {
                const SPositionedWord& prev = mWords.at(i - 1);
                if (word.paragraphIndex != prev.paragraphIndex)
                    out.append(QStringLiteral("\n\n"));
                else if (word.lineIndex != prev.lineIndex)
                    out.append(QLatin1Char('\n'));
                else if (!shouldOmitSpaceBetween(prev.text, word.text))
                    out.append(QLatin1Char(' '));
            }
            out.append(word.text);
        }
        return out;
    }

    void COcrTextSelectionController::setSelectionRange(int startIndex, int endIndex) {
        if (startIndex < 0 || endIndex < startIndex || endIndex >= mWords.size()) {
            startIndex = -1;
            endIndex   = -1;
        }

        if (mSelectionStart == startIndex && mSelectionEnd == endIndex)
            return;

        mSelectionStart = startIndex;
        mSelectionEnd   = endIndex;
        mSelectedText   = hasSelection() ? buildRangeText(mSelectionStart, mSelectionEnd) : QString{};
        ++mRevision;
        Q_EMIT selectionChanged();
    }

    void COcrTextSelectionController::updateCursor(int vx, int vy) {
        const int     hit     = hitTestWord(vx, vy, K_WORD_HIT_EXPAND_PX);
        const QString hovered = hit >= 0 ? mWords.at(hit).text : QString{};
        if (mHasCursor && mCursorX == vx && mCursorY == vy && mHoveredWordText == hovered)
            return;
        mHasCursor       = true;
        mCursorX         = vx;
        mCursorY         = vy;
        mHoveredWordText = hovered;
        Q_EMIT cursorChanged();
    }

} // namespace vast::capture
