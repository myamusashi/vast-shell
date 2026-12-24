vast_module(vast-bluetooth
    URI Vast.Bluetooth
    SOURCES
        BluetoothAgentAdaptor.hpp
        BluetoothAgentAdaptor.cpp
        BluetoothAgentManager.hpp
        BluetoothAgentManager.cpp
        BluetoothInspector.hpp
        BluetoothInspector.cpp
    LIBRARIES
        Qt::DBus
)
