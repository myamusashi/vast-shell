pkg_check_modules(TESSERACT REQUIRED IMPORTED_TARGET tesseract)

vast_module(vast-capture
    URI Vast.Capture
    SOURCES
        CaptureTypes.hpp
        ColorMagnifierView.hpp
        ColorMagnifierView.cpp
        ColorPickerController.hpp
        ColorPickerController.cpp
        ColorPickerFormatter.hpp
        ColorPickerFormatter.cpp
        ColorPickerStore.hpp
        ColorPickerStore.cpp
        OcrEngine.hpp
        OcrEngine.cpp
        OcrLanguageManager.hpp
        OcrLanguageManager.cpp
        OcrTextSelectionController.hpp
        OcrTextSelectionController.cpp
        RegionSelectionStore.hpp
        RegionSelectionStore.cpp
        RegionSelectionController.hpp
        RegionSelectionController.cpp
        RegionCaptureExporter.hpp
        RegionCaptureExporter.cpp
    LIBRARIES
        Qt6::Network
        PkgConfig::TESSERACT
)

target_include_directories(vast-capture PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
)
