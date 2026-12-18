#pragma once

#include "BrightnessProfileStore.hpp"
#include "DisplayWorker.hpp"

#include <qcontainerfwd.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtmetamacros.h>
#include <qvariant.h>
#include <qvariantmap.h>

#include <expected>
#include <filesystem>
#include <map>
#include <memory>

namespace vast {

    class BrightnessManager final : public QObject {
        Q_OBJECT
        QML_ELEMENT
        QML_SINGLETON

      public:
        using WorkerMap = std::map<QString, std::shared_ptr<DisplayWorker>>;

        explicit BrightnessManager(QObject* parent = nullptr);
        ~BrightnessManager() override                            = default;
        BrightnessManager(const BrightnessManager&)              = delete;
        BrightnessManager& operator=(const BrightnessManager&)   = delete;
        BrightnessManager(BrightnessManager&&)                   = delete;
        BrightnessManager&        operator=(BrightnessManager&&) = delete;

        [[nodiscard]] Q_INVOKABLE QList<QVariant> displays() const;
        Q_INVOKABLE void                          initialize();

        void                                      publishDisplays(WorkerMap workers);

        Q_INVOKABLE void                          setBrightness(const QString& displayId, int percent);
        Q_INVOKABLE void                          setBrightnessGroup(const QVariantMap& targets);
        Q_INVOKABLE void                          setBrightnessAll(int percent);

        Q_INVOKABLE void                          saveProfile(const QString& name, const QVariantMap& targets);
        Q_INVOKABLE void                          applyProfile(const QString& name);
        Q_INVOKABLE void                          removeProfile(const QString& name);
        [[nodiscard]] Q_INVOKABLE QStringList     profileNames() const;

        static constexpr int                      K_MIN_PERCENT = 0;
        static constexpr int                      K_MAX_PERCENT = 100;

        [[nodiscard]] static constexpr int        clampPercent(int v) noexcept {
            return v < K_MIN_PERCENT ? K_MIN_PERCENT : (v > K_MAX_PERCENT ? K_MAX_PERCENT : v);
        }

        [[nodiscard]] static std::expected<int, BrightnessError>  readBacklightBrightness(const std::filesystem::path& root) noexcept;
        [[nodiscard]] static std::expected<void, BrightnessError> writeBacklightBrightness(const std::filesystem::path& root, int percent) noexcept;

      Q_SIGNALS:
        void brightnessChanged(const QString& displayId, int percent);
        void initializationFailed(const QString& reason);
        void displayListChanged();

      private:
        void                   dispatchWrite(const QString& id, const std::shared_ptr<DisplayWorker>& worker);

        WorkerMap              mWorkers;
        BrightnessProfileStore mProfileStore;
    };

} // namespace vast
