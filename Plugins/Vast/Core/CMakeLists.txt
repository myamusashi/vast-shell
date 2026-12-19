qt_add_library(vast-core SHARED
    EditDistance.hpp
    EditDistance.cpp
    FuzzyCore.hpp
    FuzzyCore.cpp
    FuzzyMatcher.hpp
    FuzzyMatcher.cpp
)

set_target_properties(vast-core PROPERTIES AUTOMOC OFF)
vast_pch(vast-core)

target_include_directories(vast-core PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(vast-core
    PUBLIC
        Qt::Core
        Qt::Gui
    PRIVATE
        fzy_core
)

set_property(TARGET vast-core APPEND PROPERTY INSTALL_RPATH "$ORIGIN")
install(TARGETS vast-core
    LIBRARY DESTINATION "${INSTALL_QMLDIR}/Vast/lib"
    RUNTIME DESTINATION "${INSTALL_QMLDIR}/Vast/lib"
)
