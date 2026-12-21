add_executable(tst_pinentry_protocol
    tst_pinentry_protocol.cpp
)

target_link_libraries(tst_pinentry_protocol PRIVATE
    Qt6::Core
    Qt6::Test
    vast-pinentry-protocol
)

add_test(NAME tst_pinentry_protocol COMMAND tst_pinentry_protocol ${VAST_TEST_ARGS})

add_executable(tst_pinentry_manager
    tst_pinentry_manager.cpp
)

target_link_libraries(tst_pinentry_manager PRIVATE
    Qt6::Core
    Qt6::Network
    Qt6::Qml
    Qt6::Test
    vast-pinentry
    vast-pinentry-protocol
)

add_test(NAME tst_pinentry_manager COMMAND tst_pinentry_manager ${VAST_TEST_ARGS})
