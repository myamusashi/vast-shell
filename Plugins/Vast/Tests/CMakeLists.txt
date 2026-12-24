find_package(Qt6 REQUIRED COMPONENTS Test)

option(VAST_TEST_VERBOSE "Pass -v2 to the Qt Test binaries" OFF)
if(VAST_TEST_VERBOSE)
    set(VAST_TEST_ARGS -v2)
else()
    set(VAST_TEST_ARGS "")
endif()

set(VAST_TEST_SUBDIRS
    Audio
    Brightness
    Capture
    Clipboard
    ImageCache
    Jobs
    Keylock
    Lyrics
    MaterialColor
    Network
    Notifications
    Pinentry
    Sanitizer
    Search
    SystemUsage
    Translation
    Utils
)

foreach(subdir IN LISTS VAST_TEST_SUBDIRS)
    add_subdirectory("${subdir}")
endforeach()

if(VAST_ENABLE_SANITIZERS)
    set(VAST_SANITIZER_ENV
        "QT_QPA_PLATFORM=offscreen"
        "PIPEWIRE_RUNTIME_DIR=/nonexistent"
        "ASAN_OPTIONS=detect_leaks=1:halt_on_error=1:abort_on_error=0:strict_string_checks=1:detect_stack_use_after_return=1:check_initialization_order=1:strict_init_order=1"
        "UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1"
        "LSAN_OPTIONS=suppressions=${CMAKE_CURRENT_SOURCE_DIR}/lsan.supp:print_suppressions=0"
    )
    foreach(subdir IN LISTS VAST_TEST_SUBDIRS)
        get_directory_property(subdir_tests DIRECTORY "${subdir}" TESTS)
        foreach(test_name IN LISTS subdir_tests)
            set_property(TEST "${test_name}" DIRECTORY "${subdir}" APPEND PROPERTY ENVIRONMENT ${VAST_SANITIZER_ENV})
        endforeach()
    endforeach()
endif()
