import QtQuick

Item {
    id: root

    property int count: 0

    required property var model

    signal done

    width: 100
}