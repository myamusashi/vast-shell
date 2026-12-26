add_executable(tst_regionselection
    tst_regionselection.cpp
)
target_link_libraries(tst_regionselection PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Test
    vast-capture
)
add_test(NAME tst_regionselection COMMAND tst_regionselection ${VAST_TEST_ARGS})

add_executable(tst_regionexporter
    tst_regionexporter.cpp
)
target_link_libraries(tst_regionexporter PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Test
    vast-capture
)
add_test(NAME tst_regionexporter COMMAND tst_regionexporter ${VAST_TEST_ARGS})

add_executable(tst_ocr
    tst_ocr.cpp
)
target_link_libraries(tst_ocr PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Test
    vast-capture
)
add_test(NAME tst_ocr COMMAND tst_ocr ${VAST_TEST_ARGS})
set_tests_properties(tst_ocr PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

add_executable(tst_colorpicker
    tst_colorpicker.cpp
)
target_link_libraries(tst_colorpicker PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::Test
    vast-capture
)
add_test(NAME tst_colorpicker COMMAND tst_colorpicker ${VAST_TEST_ARGS})

vast_pch(tst_colorpicker)
