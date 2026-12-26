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

add_executable(tst_vpn_parser
    tst_vpn_parser.cpp
)

target_link_libraries(tst_vpn_parser PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Test
    vast-network
)

vast_pch(tst_vpn_parser)
add_test(NAME tst_vpn_parser COMMAND tst_vpn_parser ${VAST_TEST_ARGS})

add_executable(tst_vpn_manager
    tst_vpn_manager.cpp
)

target_link_libraries(tst_vpn_manager PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Network
    Qt6::Qml
    Qt6::Test
    vast-network
)

vast_pch(tst_vpn_manager)
add_test(NAME tst_vpn_manager COMMAND tst_vpn_manager ${VAST_TEST_ARGS})
