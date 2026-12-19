include(GNUInstallDirs)

add_library(vast-portal-protocol STATIC
    SharePickerProtocol.hpp
    SharePickerProtocol.cpp
)

set_target_properties(vast-portal-protocol PROPERTIES
    AUTOMOC OFF
    AUTOUIC OFF
    AUTORCC OFF
)

target_include_directories(vast-portal-protocol
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}
)

target_link_libraries(vast-portal-protocol
    PUBLIC
        Qt::Core
)

vast_module(vast-portal
    URI Vast.Portal
    SOURCES
        FileChooser.hpp
        FileChooser.cpp
        SharePickerAdaptor.hpp
        SharePickerAdaptor.cpp
        SharePickerManager.hpp
        SharePickerManager.cpp
    LIBRARIES
        Qt::DBus
        vast-portal-protocol
)

add_executable(vast-share-picker
    SharePickerCli.cpp
)

set_target_properties(vast-share-picker PROPERTIES
    AUTOMOC OFF
    AUTOUIC OFF
    AUTORCC OFF
)

target_link_libraries(vast-share-picker PRIVATE
    Qt::Core
    Qt::DBus
    vast-portal-protocol
)

install(TARGETS vast-share-picker
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
