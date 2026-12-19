vast_module(vast-capture
    URI Vast.Capture
    SOURCES
        CaptureTypes.hpp
        RegionSelectionStore.hpp
        RegionSelectionStore.cpp
        RegionSelectionController.hpp
        RegionSelectionController.cpp
        RegionCaptureExporter.hpp
        RegionCaptureExporter.cpp
)

target_include_directories(vast-capture PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}
)
