import QtQuick

Item {
    id: root

    signal plain
    signal typed(value: int)
    signal multiple(first: int, second: string, third: bool)
    signal renamed(oldName: string, newName: string)

    property var handler: function(value) {
        return value + 1;
    }

    property var expression: function(value) { return value * 2; }

    function noArguments() {
        console.log("no arguments");
    }

    function withArguments(first, second) {
        console.log(first, second);
    }

    function typedReturn(first: int, second: string): bool {
        return first > 0 && second.length > 0;
    }

    function oneLiner(): void { console.log("one liner"); }

    function multiLine(value): string {
        if (value === undefined) {
            return "missing";
        }
        return "present";
    }

    width: 10
}