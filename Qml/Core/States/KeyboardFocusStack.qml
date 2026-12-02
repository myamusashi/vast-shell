pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Scope {
    id: root

    readonly property string activeOwner: stack.length > 0 ? stack[stack.length - 1] : ""
    readonly property bool   hasOwner: stack.length > 0

    property var             stack: []

    function                 activate(owner: string): void {
        if (!owner)
            return;
        if (activeOwner === owner)
            return;
        const next = stack.filter(entry => entry !== owner);
        next.push(owner);
        stack = next;
    }

    function                 deactivate(owner: string): void {
        if (!owner || !stack.includes(owner))
            return;
        stack = stack.filter(entry => entry !== owner);
    }

    function                 promote(owner: string): void {
        if (!owner || !stack.includes(owner) || activeOwner === owner)
            return;
        const next = stack.filter(entry => entry !== owner);
        next.push(owner);
        stack = next;
    }

    function                 sync(owner: string, active: bool): void {
        if (active)
            activate(owner);
        else
            deactivate(owner);
    }
}
