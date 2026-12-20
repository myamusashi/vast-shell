#   tst_sanitizer         Sanitizer runtime self-check + ASan/UBSan/LSan stress
#                         tests across Plugins/Vast modules
#   tst_sanitizer_probe   Standalone fault-injection binary (built only when
#                         VAST_ENABLE_SANITIZERS=ON) proving ASan, UBSan, and
#                         LSan actively catch heap OOB, UB, and memory leaks.

pkg_check_modules(DDCUTIL REQUIRED IMPORTED_TARGET ddcutil)

add_executable(tst_sanitizer
    tst_sanitizer.cpp
)

target_link_libraries(tst_sanitizer PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Sql
    Qt6::Test
    PkgConfig::DDCUTIL
    vast-core
    vast-audio
    vast-brightness
    vast-capture
    vast-clipboard
    vast-imagecache
    vast-jobs
    vast-keylock
    vast-lyrics
    vast-materialcolor
    vast-search
    vast-systemusage
    vast-bluetooth
    vast-color
    vast-kdeconnect
    vast-portal
)

if(VAST_ENABLE_SANITIZERS)
    add_executable(tst_sanitizer_probe
        tst_sanitizer_probe.cpp
    )
    set_target_properties(tst_sanitizer_probe PROPERTIES AUTOMOC OFF)

    add_dependencies(tst_sanitizer tst_sanitizer_probe)
    target_compile_definitions(tst_sanitizer PRIVATE
        VAST_SANITIZERS_ENABLED=1
        VAST_SANITIZER_PROBE_PATH="$<TARGET_FILE:tst_sanitizer_probe>"
    )
endif()

vast_pch(tst_sanitizer)
add_test(NAME tst_sanitizer COMMAND tst_sanitizer ${VAST_TEST_ARGS})
set_tests_properties(tst_sanitizer PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
