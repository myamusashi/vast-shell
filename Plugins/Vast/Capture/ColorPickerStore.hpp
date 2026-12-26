#pragma once

#include <qlist.h>
#include <qstring.h>

#include "ColorPickerFormatter.hpp"

namespace vast::capture {

    struct SColorHistoryEntry {
        QString            hex;
        QString            formatted;
        EColorPickerFormat format = EColorPickerFormat::Hex;

        [[nodiscard]] bool operator==(const SColorHistoryEntry& other) const = default;
    };

    struct SColorPickerState {
        EColorPickerFormat        format = EColorPickerFormat::Hex;
        QList<SColorHistoryEntry> history;
    };

    class CColorPickerStore {
      public:
        static constexpr int K_MAX_HISTORY = 5;

        explicit CColorPickerStore(QString filePath = {});

        [[nodiscard]] static QString defaultStoragePath();

        [[nodiscard]] const QString& filePath() const {
            return mFilePath;
        }

        [[nodiscard]] SColorPickerState load(QString* errorMessage = nullptr) const;
        [[nodiscard]] bool              save(const SColorPickerState& state, QString* errorMessage = nullptr) const;

        static void                     recordHistoryEntry(QList<SColorHistoryEntry>& history, const SColorHistoryEntry& entry, int maxCount = K_MAX_HISTORY);

      private:
        QString mFilePath;
    };

} // namespace vast::capture
