import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Theme

StyledRect {
    id: clock

    property bool compactMode: false
    property var  notchController: null

    function      syncAnchor(): void {
        if (clock.notchController)
            clock.notchController.setPanelAnchorX("dashboard", clock.notchController.centerXOf(clock));
    }

    color: "transparent"
    implicitHeight: parent ? parent.height : 22
    implicitWidth: timeContainer.width + Appearance.padding.small
    radius: 6
    Component.onCompleted: Qt.callLater(clock.syncAnchor)

    Connections {

        function onIsDashboardOpenChanged(): void {
            if (GlobalStates.isDashboardOpen)
                clock.syncAnchor();
        }

        target: GlobalStates
    }

    TextMetrics {
        id: maxTimeMetrics

        font: timeLabel.font
        text: "12:59 PM"
    }

    InlineRow {
        id: timeContainer

        spacing: 4

        Icon {
            color: ColorsService.m3Colors.m3OnBackground
            font.bold: true
            font.pixelSize: Appearance.fonts.size.normal
            themedIcon: IconMap.schedule
        }

        StyledText {
            id: timeLabel

            Layout.minimumWidth: clock.compactMode ? Math.ceil(maxTimeMetrics.advanceWidth) : 0
            color: ColorsService.m3Colors.m3OnBackground
            font.bold: true
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: clock.compactMode ? Text.AlignHCenter : Text.AlignLeft
            text: Qt.formatDateTime(Time?.date, "h:mm AP")
        }
    }

    HoverHandler {
        enabled: clock.notchController !== null
        onHoveredChanged: {
            if (!clock.notchController)
                return;
            if (hovered)
                clock.notchController.enterDashboard(clock.notchController.centerXOf(clock));
            else
                clock.notchController.leaveTrigger("dashboard");
        }
    }

    RippleMouseArea {
        anchors.fill: clock
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: {
            clock.syncAnchor();
            GlobalStates.isDashboardOpen = !GlobalStates.isDashboardOpen;
        }
    }

    Tooltip {
        anchorItem: clock
        enabled: clock.notchController === null
        text: Time?.date ? Qt.formatDateTime(Time.date, "dddd, MMMM d, yyyy") : ""
    }
}
