pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.States

FocusScope {
    id: root

    property bool          active: false
    default property alias data: contentItem.data // qmllint disable
    property Item          defaultFocus
    property string        owner: ""

    function               restoreFocus(): void {
        if (!active || !defaultFocus)
            return;
        // Defer so async Loader completion and sibling focus teardown settle first.
        Qt.callLater(() => {
            if (root.active && root.defaultFocus && !root.activeFocus)
                root.defaultFocus.forceActiveFocus();
        });
    }

    Component.onCompleted: restoreFocus()
    onActiveChanged: restoreFocus()
    onActiveFocusChanged: {
        if (activeFocus && owner !== "")
            GlobalStates.promoteKeyboardFocus(owner);
    }
    onDefaultFocusChanged: restoreFocus()

    Item {
        id: contentItem

        anchors.fill: parent
    }
}
