#pragma once

#include <qlist.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qrect.h>
#include <qstring.h>
#include <qvariant.h>

namespace vast::capture {

    // Ownership: QML instantiates COcrTextSelectionController (QML-owned). Manages in-place
    // Live Text word hit-testing, reading-order drag selection, double/triple-click selection,
    // and multi-monitor screen-local word projection with zero business logic in QML.
    class COcrTextSelectionController : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(OcrTextSelectionController)

        Q_PROPERTY(bool active READ isActive NOTIFY stateChanged)
        Q_PROPERTY(bool hasText READ hasText NOTIFY stateChanged)
        Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
        Q_PROPERTY(bool dragging READ isDragging NOTIFY selectionChanged)
        Q_PROPERTY(int wordCount READ wordCount NOTIFY stateChanged)
        Q_PROPERTY(int selectedWordCount READ selectedWordCount NOTIFY selectionChanged)
        Q_PROPERTY(QString selectedText READ selectedText NOTIFY selectionChanged)
        Q_PROPERTY(QString allText READ allText NOTIFY stateChanged)
        Q_PROPERTY(int revision READ revision NOTIFY selectionChanged)
        Q_PROPERTY(bool hasCursor READ hasCursor NOTIFY cursorChanged)
        Q_PROPERTY(int cursorX READ cursorX NOTIFY cursorChanged)
        Q_PROPERTY(int cursorY READ cursorY NOTIFY cursorChanged)
        Q_PROPERTY(QString hoveredWordText READ hoveredWordText NOTIFY cursorChanged)

      public:
        explicit COcrTextSelectionController(QObject* parent = nullptr);
        ~COcrTextSelectionController() override = default;
        Q_DISABLE_COPY_MOVE(COcrTextSelectionController)

        [[nodiscard]] bool isActive() const {
            return mActive;
        }
        [[nodiscard]] bool hasText() const {
            return !mWords.isEmpty();
        }
        [[nodiscard]] bool hasSelection() const {
            return mSelectionStart >= 0 && mSelectionEnd >= mSelectionStart && mSelectionEnd < mWords.size();
        }
        [[nodiscard]] bool isDragging() const {
            return mDragging;
        }
        [[nodiscard]] int wordCount() const {
            return static_cast<int>(mWords.size());
        }
        [[nodiscard]] int selectedWordCount() const {
            return hasSelection() ? (mSelectionEnd - mSelectionStart + 1) : 0;
        }
        [[nodiscard]] QString selectedText() const {
            return mSelectedText;
        }
        [[nodiscard]] QString allText() const {
            return mAllText;
        }
        [[nodiscard]] int revision() const {
            return mRevision;
        }
        [[nodiscard]] bool hasCursor() const {
            return mHasCursor;
        }
        [[nodiscard]] int cursorX() const {
            return mCursorX;
        }
        [[nodiscard]] int cursorY() const {
            return mCursorY;
        }
        [[nodiscard]] QString hoveredWordText() const {
            return mHoveredWordText;
        }

        Q_INVOKABLE void loadWords(const QVariantList& normalizedWords, int selectionX, int selectionY, int selectionWidth, int selectionHeight, const QString& fullText);
        Q_INVOKABLE void clear();
        Q_INVOKABLE void clearTextSelection();
        Q_INVOKABLE void selectAll();

        Q_INVOKABLE void pointerPress(int vx, int vy);
        Q_INVOKABLE void pointerMove(int vx, int vy);
        Q_INVOKABLE void pointerRelease(int vx, int vy);
        Q_INVOKABLE void pointerLeave();
        Q_INVOKABLE void doubleClick(int vx, int vy);
        Q_INVOKABLE void tripleClick(int vx, int vy);

        [[nodiscard]] Q_INVOKABLE bool         isPointOverWord(int vx, int vy) const;
        [[nodiscard]] Q_INVOKABLE QVariantList wordsForScreen(int screenX, int screenY, int screenWidth, int screenHeight) const;

      Q_SIGNALS:
        void stateChanged();
        void selectionChanged();
        void cursorChanged();

      private:
        struct SPositionedWord {
            QString text;
            QRectF  virtualRect;
            int     lineIndex      = 0;
            int     paragraphIndex = 0;
        };

        [[nodiscard]] int      hitTestWord(int vx, int vy, double expandPx = 4.0) const;
        [[nodiscard]] int      nearestWordInReadingOrder(int vx, int vy) const;
        [[nodiscard]] QString  buildRangeText(int startIndex, int endIndex) const;
        void                   setSelectionRange(int startIndex, int endIndex);
        void                   updateCursor(int vx, int vy);

        bool                   mActive         = false;
        bool                   mDragging       = false;
        bool                   mDragMoved      = false;
        bool                   mHasCursor      = false;
        int                    mCursorX        = 0;
        int                    mCursorY        = 0;
        int                    mPressX         = 0;
        int                    mPressY         = 0;
        int                    mAnchorWord     = -1;
        int                    mSelectionStart = -1;
        int                    mSelectionEnd   = -1;
        int                    mRevision       = 0;
        QString                mHoveredWordText;
        QString                mAllText;
        QString                mSelectedText;
        QList<SPositionedWord> mWords;
    };

} // namespace vast::capture
