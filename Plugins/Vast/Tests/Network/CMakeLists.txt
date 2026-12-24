add_executable(tst_network_settings
    tst_network_settings.cpp
)

target_link_libraries(tst_network_settings PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-network
)

vast_pch(tst_network_settings)
add_test(NAME tst_network_settings COMMAND tst_network_settings ${VAST_TEST_ARGS})
