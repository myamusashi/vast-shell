#   tst_colorutils         ColorUtils: blending, fromString, HCT
#   tst_paletteanimator    PaletteAnimator: duration, interpolation
#   tst_bluetoothagent     BluetoothAgentManager + adaptor over a private bus
#   tst_kdeconnectshare    KdeConnectShare: shareUrls handoff over a private bus
#   tst_kdeconnectreceive  KdeConnectReceive: shareReceived hooks over a private bus
#   tst_filechooser        FileChooser: XDG Desktop Portal over a private bus
#   tst_sharepicker        SharePicker: XDPH protocol parser + D-Bus picker over a private bus

add_executable(tst_colorutils
    tst_colorutils.cpp
)

target_link_libraries(tst_colorutils PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Test
    vast-color
)

add_executable(tst_paletteanimator
    tst_paletteanimator.cpp
)

target_link_libraries(tst_paletteanimator PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Test
    vast-color
)

add_executable(tst_bluetoothagent
    tst_bluetoothagent.cpp
)

target_link_libraries(tst_bluetoothagent PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-bluetooth
)

add_executable(tst_bluetoothinspector
    tst_bluetoothinspector.cpp
)

target_link_libraries(tst_bluetoothinspector PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-bluetooth
)

add_executable(tst_kdeconnectshare
    tst_kdeconnectshare.cpp
)

target_link_libraries(tst_kdeconnectshare PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-kdeconnect
)

add_executable(tst_kdeconnectreceive
    tst_kdeconnectreceive.cpp
)

target_link_libraries(tst_kdeconnectreceive PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-kdeconnect
)

add_executable(tst_filechooser
    tst_filechooser.cpp
)

target_link_libraries(tst_filechooser PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-portal
)

add_executable(tst_sharepicker
    tst_sharepicker.cpp
)

target_link_libraries(tst_sharepicker PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
    Qt6::Test
    vast-portal
    vast-portal-protocol
)

foreach(target IN ITEMS tst_colorutils tst_paletteanimator tst_bluetoothagent tst_bluetoothinspector tst_kdeconnectshare tst_kdeconnectreceive tst_filechooser tst_sharepicker)
    vast_pch(${target})
    add_test(NAME ${target} COMMAND ${target} ${VAST_TEST_ARGS})
endforeach()
