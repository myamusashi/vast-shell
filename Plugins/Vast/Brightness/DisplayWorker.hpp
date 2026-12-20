#pragma once

#include <ddcutil_types.h>
#include <qstring.h>

#include <atomic>
#include <cstdint>
#include <filesystem>
#include <string>
#include <utility>

namespace vast {

    struct BrightnessError {
        std::string message;
        int         code{0};
        bool        unavailable{false};
    };

    enum class DisplayType : uint8_t {
        Ddc,
        Backlight
    };

    struct DdcTarget {
        DDCA_IO_Mode       mode{DDCA_IO_I2C};
        int                bus{0};
        int                device{0};

        [[nodiscard]] bool operator==(const DdcTarget&) const noexcept = default;
    };

    struct DisplayMeta {
        QString               id;
        QString               name;
        DisplayType           type{DisplayType::Backlight};
        std::filesystem::path backlightPath;
        DdcTarget             ddc;
    };

    class DisplayWorker final {
      public:
        ~DisplayWorker()                          = default;
        DisplayWorker(DisplayWorker&&)            = delete;
        DisplayWorker& operator=(DisplayWorker&&) = delete;
        explicit DisplayWorker(DisplayMeta meta, int initialBrightness) : mMeta(std::move(meta)), mCurrentBrightness(initialBrightness) {}

        DisplayWorker(const DisplayWorker&)                              = delete;
        DisplayWorker&                   operator=(const DisplayWorker&) = delete;

        [[nodiscard]] const DisplayMeta& meta() const noexcept {
            return mMeta;
        }

        [[nodiscard]] int currentBrightness() const noexcept {
            return mCurrentBrightness;
        }
        void setCurrentBrightness(int v) noexcept {
            mCurrentBrightness = v;
        }

        void storePending(int percent) noexcept {
            mPendingValue.store(percent, std::memory_order_release);
        }
        [[nodiscard]] bool hasPending() const noexcept {
            return mPendingValue.load(std::memory_order_acquire) != K_EMPTY;
        }
        [[nodiscard]] int takePending() noexcept {
            return mPendingValue.exchange(K_EMPTY, std::memory_order_acq_rel);
        }

        // Serializes hardware access: at most one queued write per display.
        [[nodiscard]] bool beginWrite() noexcept {
            return !mWriteInFlight.exchange(true, std::memory_order_acq_rel);
        }
        void endWrite() noexcept {
            mWriteInFlight.store(false, std::memory_order_release);
        }

      private:
        static constexpr int K_EMPTY = -1;

        DisplayMeta          mMeta;
        std::atomic<int>     mPendingValue{K_EMPTY};
        std::atomic<bool>    mWriteInFlight{false};
        int                  mCurrentBrightness; // main-thread only
    };

} // namespace vast
