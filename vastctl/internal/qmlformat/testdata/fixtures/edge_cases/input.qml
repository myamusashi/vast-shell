import QtQuick

Item {
    id: root

    property int count: 0
    required property list<SomeVeryLongTypeName> longList
    property string signalName: "signal"
    property string functionName: "function"
    property string propertyName: "property"
    property string text: "he said property, signal and function"
    property string unicode: "λ 日本語 ✨"
    property int semi: 1;
    property int semiTwo: 2;
    signal finished;
    property int     extraSpaces: 3
    property string   misaligned: "yes"

    Rectangle {
        property int only: 1
    }
}