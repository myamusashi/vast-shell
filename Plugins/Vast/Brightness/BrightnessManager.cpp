#include "BrightnessManager.hpp"
#include "BrightnessBackends.hpp"
#include "../Jobs/JobExecutor.hpp"

#include <qcoreapplication.h>
#include <qdebug.h>
#include <qlist.h>
#include <qlogging.h>
#include <qobject.h>
#include <qpointer.h>
#include <qstring.h>
#include <qtmetamacros.h>
#include <qtypes.h>

#include <expected>
#include <filesystem>
#include <memory>
#include <utility>

namespace vast {

    BrightnessManager::BrightnessManager(QObject* parent) : QObject(parent) {}

    std::expected<int, BrightnessError> BrightnessManager::readBacklightBrightness(const std::filesystem::path& root) noexcept {
        return brightness_backend::readBacklightBrightness(root);
    }

    std::expected<void, BrightnessError> BrightnessManager::writeBacklightBrightness(const std::filesystem::path& root, int percent) noexcept {
        return brightness_backend::writeBacklightBrightness(root, percent);
    }

    void BrightnessManager::initialize() {
        const QPointer<BrightnessManager> self(this);
        vast::JobExecutor::instance().post([self] {
            WorkerMap discovered = brightness_backend::scanDisplays();

            auto*     app = QCoreApplication::instance();
            if (!app)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, discovered = std::move(discovered)]() mutable {
                    auto* mgr = self.data();
                    if (!mgr)
                        return;

                    if (discovered.empty())
                        Q_EMIT mgr->initializationFailed(QStringLiteral("no controllable displays found (no DDC/CI monitors and no sysfs backlight device)"));

                    mgr->publishDisplays(std::move(discovered));
                },
                Qt::QueuedConnection);
        });
    }

    void BrightnessManager::publishDisplays(WorkerMap workers) {
        mWorkers = std::move(workers);
        Q_EMIT displayListChanged();
    }

    void BrightnessManager::dispatchWrite(const QString& id, const std::shared_ptr<DisplayWorker>& worker) {
        if (!worker->beginWrite())
            return;

        const QPointer<BrightnessManager> self(this);
        vast::JobExecutor::instance().post([self, id, worker]() {
            const auto& meta    = worker->meta();
            const int   percent = clampPercent(worker->takePending());
            const auto  result  = [&]() -> std::expected<void, BrightnessError> {
                switch (meta.type) {
                    case DisplayType::Ddc: return brightness_backend::writeDdcBrightness(meta.ddc, percent);
                    case DisplayType::Backlight: return brightness_backend::writeBacklightBrightness(meta.backlightPath, percent);
                }
                std::unreachable();
            }();

            auto* app = QCoreApplication::instance();
            if (!app) {
                worker->endWrite();
                return;
            }

            QMetaObject::invokeMethod(
                app,
                [self, id, worker, percent, result] {
                    worker->endWrite();

                    auto* mgr = self.data();
                    if (!mgr)
                        return;

                    const auto it = mgr->mWorkers.find(id);
                    if (it == mgr->mWorkers.end())
                        return;

                    if (result) {
                        worker->setCurrentBrightness(percent);
                        it->second->setCurrentBrightness(percent);
                        Q_EMIT mgr->brightnessChanged(id, percent);
                    } else {
                        qWarning() << "[BrightnessManager] set failed for" << id << "—" << result.error().message;
                    }

                    if (it->second == worker && worker->hasPending())
                        mgr->dispatchWrite(id, worker);
                },
                Qt::QueuedConnection);
        });
    }

    QVariantList BrightnessManager::displays() const {
        QList<QVariant> out;
        out.reserve(static_cast<qsizetype>(mWorkers.size()));

        for (const auto& [id, worker] : mWorkers) {
            const auto& meta = worker->meta();
            out.append(QVariantMap{
                {QStringLiteral("id"), id},
                {QStringLiteral("name"), meta.name},
                {QStringLiteral("brightness"), worker->currentBrightness()},
                {QStringLiteral("isInternal"), meta.type == DisplayType::Backlight},
            });
        }
        return out;
    }

    void BrightnessManager::setBrightness(const QString& displayId, int percent) {
        if (const auto it = mWorkers.find(displayId); it != mWorkers.end()) {
            it->second->storePending(clampPercent(percent));
            dispatchWrite(displayId, it->second);
        }
    }

    void BrightnessManager::setBrightnessGroup(const QVariantMap& targets) {
        for (const auto& [id, value] : targets.asKeyValueRange())
            if (const auto it = mWorkers.find(id); it != mWorkers.end())
                it->second->storePending(clampPercent(value.toInt()));

        for (const auto& [id, _] : targets.asKeyValueRange())
            if (const auto it = mWorkers.find(id); it != mWorkers.end())
                dispatchWrite(id, it->second);
    }

    void BrightnessManager::setBrightnessAll(int percent) {
        const int v = clampPercent(percent);

        for (const auto& [_, worker] : mWorkers)
            worker->storePending(v);

        for (const auto& [id, worker] : mWorkers)
            dispatchWrite(id, worker);
    }

    void BrightnessManager::saveProfile(const QString& name, const QVariantMap& targets) {
        mProfileStore.save(name, targets);
    }

    void BrightnessManager::applyProfile(const QString& name) {
        if (const auto targets = mProfileStore.find(name))
            setBrightnessGroup(*targets);
    }

    void BrightnessManager::removeProfile(const QString& name) {
        mProfileStore.remove(name);
    }

    QStringList BrightnessManager::profileNames() const {
        return mProfileStore.names();
    }

} // namespace vast
