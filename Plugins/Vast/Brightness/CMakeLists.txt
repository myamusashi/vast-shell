pkg_check_modules(DDCUTIL REQUIRED IMPORTED_TARGET ddcutil)

vast_module(vast-brightness
    URI Vast.Brightness
    SOURCES
        BrightnessBackends.hpp
        BrightnessBackends.cpp
        BrightnessManager.hpp
        BrightnessManager.cpp
        BrightnessProfileStore.hpp
        BrightnessProfileStore.cpp
        DisplayWorker.hpp
    LIBRARIES
        PkgConfig::DDCUTIL
        vast-jobs
)
