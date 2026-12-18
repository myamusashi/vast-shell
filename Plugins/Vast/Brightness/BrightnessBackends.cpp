#include "BrightnessBackends.hpp"

#include <ddcutil_c_api.h>
#include <qdebug.h>
#include <qlogging.h>
#include <qstring.h>

#include <cstdint>
#include <fstream>
#include <functional>
#include <span>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace vast::brightness_backend {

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

    std::expected<int, BrightnessError> readDdcBrightness(DdcTarget target) noexcept {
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
            if (max == 0)
                return std::unexpected(BrightnessError{.message = "monitor reported max brightness of 0"});
            value = (current * K_MAX_PERCENT) / max;
            return {};
        });

        if (!result)
            return std::unexpected(result.error());
        return value;
    }

    std::expected<void, BrightnessError> writeDdcBrightness(DdcTarget target, int percent) noexcept {
        return withDdcDisplay(target, [percent](DDCA_Display_Handle handle) -> std::expected<void, BrightnessError> {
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

    std::expected<int, BrightnessError> readBacklightBrightness(const std::filesystem::path& root) noexcept {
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

        if (max == 0)
            return std::unexpected(BrightnessError{.message = "max_brightness is 0"});
        return (current * K_MAX_PERCENT) / max;
    }

    std::expected<void, BrightnessError> writeBacklightBrightness(const std::filesystem::path& root, int percent) noexcept {
        std::ifstream mStream(root / "max_brightness");
        if (!mStream) {
            return std::unexpected(BrightnessError{
                .message = std::string("cannot write brightness at ") + root.string() + "/brightness — add user to 'video' group or check udev rules",
            });
        }
        int max{0};
        mStream >> max;

        std::ofstream bStream(root / "brightness");
        if (!bStream) {
            return std::unexpected(BrightnessError{
                .message = std::string("cannot write brightness at ") + root.string() + "/brightness — add user to 'video' group or check udev rules",
            });
        }
        bStream << (percent * max / K_MAX_PERCENT);
        return {};
    }

    BrightnessWorkerMap scanDisplays() noexcept {
        BrightnessWorkerMap discovered;

        const DDCA_Status   redetect = ddca_redetect_displays();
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
            std::vector<std::filesystem::path> entries;
            for (const auto& e : std::filesystem::directory_iterator(kBacklightRoot)) {
                const auto name = e.path().filename().string();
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

} // namespace vast::brightness_backend
