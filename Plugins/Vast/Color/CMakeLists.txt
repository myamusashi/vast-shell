add_library(vast-materialcolor STATIC
    MaterialRoles.hpp
    MaterialRoles.cpp
    MaterialPalette.hpp
    MaterialTemperatureCache.hpp
    MaterialTemperatureCache.cpp
    ImageQuantizer.hpp
    ImageQuantizer.cpp
    PaletteBuilder.hpp
    PaletteBuilder.cpp
    PaletteValidation.hpp
    PaletteValidation.cpp
)

set_target_properties(vast-materialcolor PROPERTIES AUTOMOC OFF)
vast_pch(vast-materialcolor)

target_include_directories(vast-materialcolor PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})

target_link_libraries(vast-materialcolor PUBLIC
    material-color-utilities
    Qt6::Core
    Qt6::Gui
)

vast_module(vast-color
    URI Vast.Color
    PCH_SET large
    SOURCES
        ColorMaterial.hpp
        ColorMaterial.cpp
        ColorPreview.hpp
        ColorPreview.cpp
        ColorUtils.hpp
        ColorUtils.cpp
        PaletteAnimator.hpp
        PaletteAnimator.cpp
    LIBRARIES
        vast-materialcolor
        vast-jobs
)
