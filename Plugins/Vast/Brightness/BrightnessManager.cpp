#include "BrightnessManager.hpp"
#include "../Jobs/JobExecutor.hpp"

#include <cstdint>
#include <expected>
#include <ddcutil_types.h>
#include <ddcutil_c_api.h>
#include <filesystem>
#include <memory>
#include <qcontainerfwd.h>
#include <qcoreapplication.h>
#include <qdebug.h>

#include <fstream>
#include <qlist.h>
#include <qobject.h>
#include <qpointer.h>
#include <qlogging.h>
#include <qstring.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <string>
#include <utility>
#include <string_view>
#include <vector>

namespace vast {

    namespace {
        constexpr uint8_t K_VCP_BRIGHTNESS = 0x10;

        class DdcHandle final {
          public:
            DdcHandle() noexcept = default;
            explicit DdcHandle(DDCA_Display_Handle handle) noexcept : mHandle(handle) {}
            ~DdcHandle() noexcept {
                reset();
            }

            DdcHandle(const DdcHandle&)            = delete;
            DdcHandle& operator=(const DdcHandle&) = delete;
            DdcHandle(DdcHandle&& o) noexcept : mHandle(std::exchange(o.mHandle, nullptr)) {}

            DdcHandle& operator=(DdcHandle&& o) noexcept {
                if (this != &o) {
                    reset();
                    mHandle = std::exchange(o.mHandle, nullptr);
                }
                return *this;
            }

            [[nodiscard]] DDCA_Display_Handle get() const noexcept {
                return mHandle;
            }

            void reset() noexcept {
                if (mHandle) {
                    ddca_close_display(mHandle);
                    mHandle = nullptr;
                }
            }

          private:
            DDCA_Display_Handle mHandle{nullptr};
        };

        // The display the target points at, in the list ddcutil knows about.
        [[nodiscard]] const DDCA_Display_Info* findDisplay(std::span<const DDCA_Display_Info> displays, DdcTarget target) noexcept {
            for (const auto& info : displays) {
                if (info.path.io_mode != target.mode)
                    continue;
                if (target.mode == DDCA_IO_I2C) {
                    if (info.path.path.i2c_busno == target.bus)
                        return &info;
                } else if (info.usb_bus == target.bus && info.usb_device == target.device) {
                    return &info;
                }
            }
            return nullptr;
        }

        template <typename Action>
        [[nodiscard]] std::expected<void, BrightnessError> withDdcDisplay(DdcTarget target, Action action) noexcept {
            DDCA_Display_Info_List* list{};
            ddca_get_display_info_list2(/*include_invalid_displays=*/false, &list);
            if (!list)
                return std::unexpected(BrightnessError{.message = "ddcutil returned no display list", .unavailable = true});

            auto                     displays = std::span<const DDCA_Display_Info>(list->info, static_cast<std::size_t>(list->ct));
            const DDCA_Display_Info* info     = findDisplay(displays, target);
            if (!info) {
                ddca_free_display_info_list(list);
                return std::unexpected(BrightnessError{.message = "display is not connected any more", .unavailable = true});
            }

            DDCA_Display_Handle handle{};
            const DDCA_Status   rc = ddca_open_display2(info->dref, /*wait=*/false, &handle);
            ddca_free_display_info_list(list);
            if (rc != 0) {
                return std::unexpected(BrightnessError{
                    .message     = ddca_rc_desc(rc),
                    .code        = static_cast<int>(rc),
                    .unavailable = true,
                });
            }

            const DdcHandle owned{handle};
            return action(owned.get());
        }
    } // namespace

    BrightnessManager::BrightnessManager(QObject* parent) : QObject(parent) {}

    /* NOTE: no explicit destructor body needed.
     * Write jobs capture shared_ptr<DisplayWorker>, so a write still queued or
     * running at shutdown keeps its state alive. Completion callbacks are
     * queued with `this` as context, so once the manager is gone they are
     * dropped, never dereferenced.
     * A queued write may still be dropped at exit.
     */

    std::expected<int, BrightnessError> BrightnessManager::readDdcBrightness(DdcTarget target) noexcept {
        int        value{0};
        const auto result = withDdcDisplay(target, [&value](DDCA_Display_Handle handle) -> std::expected<void, BrightnessError> {
            DDCA_Non_Table_Vcp_Value val{};
            const DDCA_Status        rc = ddca_get_non_table_vcp_value(handle, K_VCP_BRIGHTNESS, &val);
            if (rc != 0) {
                return std::unexpected(BrightnessError{
                    .message = ddca_rc_desc(rc),
                    .code    = static_cast<int>(rc),
                });
            }
            const int current = (val.sh << 8) | val.sl;
            const int max     = (val.mh << 8) | val.ml;
            if (max == 0) {
                return std::unexpected(BrightnessError{.message = "monitor reported max brightness of 0"});
            }
            value = (current * K_MAX_PERCENT) / max;
            return {};
        });

        if (!result)
            return std::unexpected(result.error());
        return value;
    }

    std::expected<void, BrightnessError> BrightnessManager::writeDdcBrightness(DdcTarget target, int percent) noexcept {
        return withDdcDisplay(target, [percent](DDCA_Display_Handle handle) -> std::expected<void, BrightnessError> {
            // most modern monitors use a 0–100 native range for VCP 0x10
            // hi_byte = 0, lo_byte = percent
            const DDCA_Status rc = ddca_set_non_table_vcp_value(handle, K_VCP_BRIGHTNESS,
                                                                /*hi_byte=*/static_cast<uint8_t>(percent >> 8),
                                                                /*lo_byte=*/static_cast<uint8_t>(percent & 0xFF));
            if (rc != 0) {
                return std::unexpected(BrightnessError{
                    .message = ddca_rc_desc(rc),
                    .code    = static_cast<int>(rc),
                });
            }
            return {};
        });
    }

    std::expected<int, BrightnessError> BrightnessManager::readBacklightBrightness(const std::filesystem::path& root) noexcept {
        std::ifstream bStream(root / "brightness");
        std::ifstream mStream(root / "max_brightness");

        if (!bStream || !mStream) {
            return std::unexpected(BrightnessError{
                .message = std::string("cannot read sysfs backlight at ") + root.string(),
            });
        }

        int current{0};
        int max{0};
        bStream >> current;
        mStream >> max;

        if (max == 0) {
            return std::unexpected(BrightnessError{.message = "max_brightness is 0"});
        }
        return (current * K_MAX_PERCENT) / max;
    }

    std::expected<void, BrightnessError> BrightnessManager::writeBacklightBrightness(const std::filesystem::path& root, int percent) noexcept {
        std::ifstream mStream(root / "max_brightness");
        if (!mStream) {
            return std::unexpected(BrightnessError{
                .message = std::string("cannot write ") + root.string() + "/brightness — add user to 'video' group or check udev rules",
            });
        }
        int max{0};
        mStream >> max;

        std::ofstream bStream(root / "brightness");
        if (!bStream) {
            return std::unexpected(BrightnessError{
                .message = "cannot write brightness — missing i2c group membership?",
            });
        }
        bStream << (percent * max / K_MAX_PERCENT);
        return {};
    }

    void BrightnessManager::initialize() {
        const QPointer<BrightnessManager> self(this);
        vast::JobExecutor::instance().post([self] {
            WorkerMap discovered = scanDisplays();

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

    BrightnessManager::WorkerMap BrightnessManager::scanDisplays() noexcept {
        WorkerMap         discovered;

        const DDCA_Status redetect = ddca_redetect_displays();
        if (redetect != 0)
            qWarning() << "[BrightnessManager] display redetection failed:" << ddca_rc_desc(redetect);

        DDCA_Display_Info_List* infoList{};
        ddca_get_display_info_list2(/*include_invalid_displays=*/false, &infoList);

        if (infoList) {
            for (int i = 0; i < infoList->ct; ++i) {
                const auto&     info = infoList->info[i];

                const DdcTarget target{
                    .mode   = info.path.io_mode,
                    .bus    = info.path.io_mode == DDCA_IO_I2C ? info.path.path.i2c_busno : info.usb_bus,
                    .device = info.path.io_mode == DDCA_IO_I2C ? 0 : info.usb_device,
                };

                // that number is reassigned on every detection run,
                // so it would let one monitor take over the identity
                // of another one when the topology changes.
                const QString id   = target.mode == DDCA_IO_I2C ? QStringLiteral("ddc-%1").arg(target.bus) : QStringLiteral("ddc-usb-%1-%2").arg(target.bus).arg(target.device);
                const QString name = QStringLiteral("%1 %2").arg(QString::fromUtf8(info.mfg_id), QString::fromUtf8(info.model_name));

                const auto    read = readDdcBrightness(target);
                if (!read && read.error().unavailable) {
                    qWarning() << "[BrightnessManager] dropping display" << id << "—" << read.error().message;
                    continue;
                }

                const int initial = read.value_or(50);

                auto      meta = DisplayMeta{
                         .id            = id,
                         .name          = name,
                         .type          = DisplayType::Ddc,
                         .backlightPath = {},
                         .ddc           = target,
                };

                discovered.emplace(id, std::make_shared<DisplayWorker>(std::move(meta), initial));
            }
            ddca_free_display_info_list(infoList);
        }

        constexpr std::string_view kBacklightRoot = "/sys/class/backlight";

        if (std::filesystem::exists(kBacklightRoot)) {
            // prefer intel_backlight / amdgpu_bl* over acpi_video* which is a
            // virtual ACPI interface requiring root to write
            std::vector<std::filesystem::path> entries;
            for (const auto& e : std::filesystem::directory_iterator(kBacklightRoot)) {
                const auto name = e.path().filename().string();
                // acpi_video* requires root, skip entirely
                if (name.starts_with("acpi_video"))
                    continue;
                entries.push_back(e.path());
            }

            for (const auto& path : entries) {
                const int     initial = readBacklightBrightness(path).value_or(50);
                const QString id      = QString::fromStdString(path.filename().string());
                auto          meta    = DisplayMeta{
                                .id            = id,
                                .name          = QStringLiteral("Internal: %1").arg(id),
                                .type          = DisplayType::Backlight,
                                .backlightPath = path,
                                .ddc           = {},
                };
                discovered.emplace(id, std::make_shared<DisplayWorker>(std::move(meta), initial));
            }
        }

        return discovered;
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
                    case DisplayType::Ddc: return writeDdcBrightness(meta.ddc, percent);
                    case DisplayType::Backlight: return writeBacklightBrightness(meta.backlightPath, percent);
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

        for (const auto& [id, value] : targets.asKeyValueRange())
            if (const auto it = mWorkers.find(id); it != mWorkers.end())
                dispatchWrite(id, it->second);
    }

    void BrightnessManager::setBrightnessAll(int percent) {
        const int v = clampPercent(percent);

        for (const auto& [id, worker] : mWorkers)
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
