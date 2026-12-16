#pragma once

#include "SettingsQmlScanner.hpp"

#include <qbytearray.h>
#include <qstring.h>
#include <qstringlist.h>

#include <vector>

namespace vast {

    struct SettingsSearchHit {
        int     pageIndex = -1;
        QString pageLabel;
        QString groupLabel;
        QString pageIcon;
        QString cardTitle;
        QString cardKey;
        QString optionLabel;
        QString optionKey;
        QString description;
        QString technicalKey;
        QString matchedReason;
        double  score = 0.0;
    };

    // Pre-normalized, dual-language settings search index with precision
    // token-level multi-field scoring, per-word typo tolerance, and multi-word
    // HTML highlighting.
    class SettingsSearchIndex {
      public:
        void                                         setEntries(std::vector<SettingsRawEntry> entries);
        void                                         retranslate();
        void                                         clear();

        [[nodiscard]] int                            entryCount() const;
        [[nodiscard]] std::vector<SettingsSearchHit> search(const QString& query, int maxResults = 10) const;

        [[nodiscard]] static QString                 normalizeForSettings(const QString& text);
        [[nodiscard]] static QStringList             tokenizeWords(const QString& text);
        [[nodiscard]] static QString                 highlightHtml(const QString& text, const QString& query, const QString& color);

      private:
        struct SearchField {
            QString                 normalized;
            QByteArray              utf8;
            QStringList             words;
            std::vector<QByteArray> wordsUtf8;
        };

        struct IndexedEntry {
            SettingsRawEntry raw;

            // Active-locale display strings
            QString pageLabel;
            QString groupLabel;
            QString cardTitle;
            QString optionLabel;
            QString description;

            // Pre-encoded search fields
            SearchField              labelField;
            SearchField              sourceLabelField;
            SearchField              technicalField;
            SearchField              cardField;
            SearchField              sourceCardField;
            SearchField              pageField;
            SearchField              sourcePageField;
            SearchField              descriptionField;
            SearchField              sourceDescriptionField;
            std::vector<SearchField> extraTermsFields;
            QString                  combinedPathNorm;
        };

        [[nodiscard]] static SearchField buildField(const QString& text);
        static void                      rebuildEntryCache(IndexedEntry& item);

        std::vector<IndexedEntry>        mEntries;
    };

}
