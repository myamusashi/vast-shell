add_executable(tst_notification_classifier
    tst_notification_classifier.cpp
)

add_executable(tst_notification_stack_model
    tst_notification_stack_model.cpp
)

foreach(target IN ITEMS tst_notification_classifier tst_notification_stack_model)
    target_link_libraries(${target} PRIVATE
        Qt6::Core
        Qt6::Qml
        Qt6::Test
        vast-notifications
    )
    vast_pch(${target})
    add_test(NAME ${target} COMMAND ${target} ${VAST_TEST_ARGS})
endforeach()
