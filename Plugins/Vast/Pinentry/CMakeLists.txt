include(GNUInstallDirs)

add_library(vast-pinentry-protocol STATIC
    SecureWipe.hpp
    PinentryProtocol.hpp
    PinentryProtocol.cpp
    AssuanSession.hpp
    AssuanSession.cpp
    AskpassAdapter.hpp
    AskpassAdapter.cpp
)

set_target_properties(vast-pinentry-protocol PROPERTIES
    AUTOMOC OFF
    AUTOUIC OFF
    AUTORCC OFF
)

target_include_directories(vast-pinentry-protocol
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}
)

target_link_libraries(vast-pinentry-protocol
    PUBLIC
        Qt::Core
)

vast_module(vast-pinentry
    URI Vast.Pinentry
    SOURCES
        PinentryManager.hpp
        PinentryManager.cpp
    LIBRARIES
        Qt::Network
        vast-pinentry-protocol
)

add_executable(pinentry-vast
    PinentryCli.cpp
)

set_target_properties(pinentry-vast PROPERTIES
    AUTOMOC OFF
    AUTOUIC OFF
    AUTORCC OFF
)

target_link_libraries(pinentry-vast PRIVATE
    Qt::Core
    Qt::Network
    vast-pinentry-protocol
)

install(TARGETS pinentry-vast
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
