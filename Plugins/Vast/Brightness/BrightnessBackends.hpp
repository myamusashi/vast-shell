#pragma once

#include "DisplayWorker.hpp"

#include <expected>
#include <filesystem>
#include <map>
#include <memory>

namespace vast {

    using BrightnessWorkerMap = std::map<QString, std::shared_ptr<DisplayWorker>>;

    namespace brightness_backend {

        constexpr int                                      K_MAX_PERCENT = 100;

        [[nodiscard]] std::expected<int, BrightnessError>  readDdcBrightness(DdcTarget target) noexcept;
        [[nodiscard]] std::expected<void, BrightnessError> writeDdcBrightness(DdcTarget target, int percent) noexcept;
        [[nodiscard]] std::expected<int, BrightnessError>  readBacklightBrightness(const std::filesystem::path& root) noexcept;
        [[nodiscard]] std::expected<void, BrightnessError> writeBacklightBrightness(const std::filesystem::path& root, int percent) noexcept;
        [[nodiscard]] BrightnessWorkerMap                  scanDisplays() noexcept;

    } // namespace brightness_backend

} // namespace vast
