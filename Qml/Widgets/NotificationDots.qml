import QtQuick

import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

Item {
    id: dots

    property var notchController: null

    function     syncAnchor(): void {
        if (dots.notchController)
            dots.notchController.setPanelAnchorX("notificationCenter", dots.notchController.centerXOf(dots));
    }

    implicitHeight: parent ? parent.height : 22
    implicitWidth: 22
    Component.onCompleted: Qt.callLater(dots.syncAnchor)

    Connections {

        function onIsNotificationCenterOpenChanged(): void {
            if (GlobalStates.isNotificationCenterOpen)
                dots.syncAnchor();
        }

        target: GlobalStates
    }

    Dots {
        id: root

        property bool isDndEnable: Notifs.dnd
        property int  notificationCount: Notifs.notClosed.length

        height: parent.height
        width: 22

        Icon {
            color: {
                if (GlobalStates.isNotificationCenterOpen || (root.notificationCount > 0 && root.notificationCount !== null && root.isDndEnable !== true))
                    Colours.m3Colors.m3Primary;
                else if (root.isDndEnable)
                    Colours.m3Colors.m3OnSurface;
                else
                    Colours.m3Colors.m3OnSurface;
            }
            font.pixelSize: Appearance.fonts.size.normal
            icon: {
                if (root.notificationCount > 0 && root.notificationCount !== null && root.isDndEnable !== true)
                    "notifications_unread";
                else if (root.isDndEnable)
                    "notifications_off";
                else
                    "notifications";
            }
            type: Icon.Material
        }
    }

    HoverHandler {
        enabled: dots.notchController !== null
        onHoveredChanged: {
            if (!dots.notchController)
                return;
            if (hovered)
                dots.notchController.enterNotificationCenter(dots.notchController.centerXOf(dots));
            else
                dots.notchController.leaveTrigger("notificationCenter");
        }
    }

    MArea {
        id: mouseArea

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        layerColor: "transparent"
        onClicked: {
            dots.syncAnchor();
            GlobalStates.isNotificationCenterOpen = !GlobalStates.isNotificationCenterOpen;
        }
    }

    Tooltip {
        anchorItem: dots
        enabled: dots.notchController === null
        text: {
            if (root.isDndEnable)
                return root.notificationCount > 0 ? qsTr("Do Not Disturb · %n notification(s)", "", root.notificationCount) : qsTr("Do Not Disturb");
            if (root.notificationCount > 0)
                return qsTr("%n notification(s)", "", root.notificationCount);
            return qsTr("No notifications");
        }
    }
}
