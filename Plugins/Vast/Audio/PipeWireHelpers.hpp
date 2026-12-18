#pragma once

#include <array>
#include <cstddef>
#include <cstdio>
#include <memory>
#include <mutex>
#include <stdexcept>

#include <spa/utils/dict.h>

extern "C" {
#include <pipewire/extensions/metadata.h>
#include <pipewire/pipewire.h>
}

namespace vast::audio {

    struct PwThreadLoopDeleter {
        void operator()(pw_thread_loop* p) const {
            pw_thread_loop_destroy(p);
        }
    };

    struct PwContextDeleter {
        void operator()(pw_context* p) const {
            pw_context_destroy(p);
        }
    };

    struct PwCoreDeleter {
        void operator()(pw_core* p) const {
            pw_core_disconnect(p);
        }
    };

    struct PwRegistryDeleter {
        void operator()(pw_registry* p) const {
            pw_proxy_destroy(reinterpret_cast<pw_proxy*>(p));
        }
    };

    struct PwMetadataDeleter {
        void operator()(pw_metadata* p) const {
            pw_proxy_destroy(reinterpret_cast<pw_proxy*>(p));
        }
    };

    using UniquePwThreadLoop = std::unique_ptr<pw_thread_loop, PwThreadLoopDeleter>;
    using UniquePwContext    = std::unique_ptr<pw_context, PwContextDeleter>;
    using UniquePwCore       = std::unique_ptr<pw_core, PwCoreDeleter>;
    using UniquePwRegistry   = std::unique_ptr<pw_registry, PwRegistryDeleter>;
    using UniquePwMetadata   = std::unique_ptr<pw_metadata, PwMetadataDeleter>;

    inline void ensurePipeWireInit() {
        static std::once_flag sInit;
        std::call_once(sInit, [] {
            int argc = 0;
            pw_init(&argc, nullptr);
        });
    }

    inline const char* pwSafeLookup(const spa_dict* dict, const char* key) {
        if (!dict)
            return "";
        const char* v = spa_dict_lookup(dict, key);
        return v ? v : "";
    }

    template <std::size_t N>
    inline void pwSafeCopy(std::array<char, N>& dst, const char* src) {
        if (!src) {
            dst.at(0) = '\0';
            return;
        }
        std::snprintf(dst.data(), N, "%s", src);
    }

    struct PwConnection {
        UniquePwThreadLoop loop;
        UniquePwContext    context;
        UniquePwCore       core;
        UniquePwRegistry   registry;

        explicit PwConnection(const char* loopName) {
            ensurePipeWireInit();

            loop.reset(pw_thread_loop_new(loopName, nullptr));
            if (!loop)
                throw std::runtime_error("pw_thread_loop_new failed");

            context.reset(pw_context_new(pw_thread_loop_get_loop(loop.get()), nullptr, 0));
            if (!context)
                throw std::runtime_error("pw_context_new failed");

            core.reset(pw_context_connect(context.get(), nullptr, 0));
            if (!core)
                throw std::runtime_error("pw_context_connect failed");

            registry.reset(pw_core_get_registry(core.get(), PW_VERSION_REGISTRY, 0));
            if (!registry)
                throw std::runtime_error("pw_core_get_registry failed");
        }
    };

} // namespace vast::audio
