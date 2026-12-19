#pragma once

#include <optional>

#include <qrect.h>
#include <qstring.h>

namespace vast::capture {

    class CRegionSelectionStore {
      public:
        explicit CRegionSelectionStore(QString filePath = {});

        [[nodiscard]] static QString defaultStoragePath();

        [[nodiscard]] const QString& filePath() const {
            return mFilePath;
        }

        [[nodiscard]] std::optional<QRect> load(QString* errorMessage = nullptr) const;
        [[nodiscard]] bool                 save(const QRect& region, QString* errorMessage = nullptr) const;

      private:
        QString mFilePath;
    };

} // namespace vast::capture
