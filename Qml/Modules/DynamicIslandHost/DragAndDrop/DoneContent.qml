pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Button
import qs.Components.Base
import qs.Core.Configs
import qs.Services.KdeConnect
import qs.Services.Theme

Item {
    id: root

    required property bool   active
    required property var    island

    readonly property real   contentHeight: 44
    readonly property string detailText: {
        switch (outcome) {
        case DragAndDropService.Outcome.Sent:
            return "";
        case DragAndDropService.Outcome.Partial:
            return qsTr("%1 not sent").arg(root.islandService.notSentCount);
        case DragAndDropService.Outcome.Cancelled:
            return qsTr("nothing was sent");
        case DragAndDropService.Outcome.Interrupted:
            return qsTr("the device stopped responding");
        default:
            switch (failure) {
            case DragAndDropService.Failure.Unreachable:
                return qsTr("%1 is unreachable").arg(root.deviceName);
            case DragAndDropService.Failure.Missing:
                return qsTr("some files are no longer available");
            case DragAndDropService.Failure.Unreadable:
                return qsTr("some files could not be read");
            default:
                return qsTr("transfer failed");
            }
        }
    }
    readonly property string deviceName: root.islandService.selectedDevice?.name ?? ""
    readonly property int    failure: root.islandService.failure
    readonly property string headlineText: {
        switch (outcome) {
        case DragAndDropService.Outcome.Sent:
            return qsTr("Handed to %1").arg(root.deviceName);
        case DragAndDropService.Outcome.Partial:
            return qsTr("Handed %1 of %2 to %3").arg(root.islandService.sentCount).arg(root.islandService.totalCount).arg(root.deviceName);
        case DragAndDropService.Outcome.Cancelled:
            return qsTr("Stopped");
        case DragAndDropService.Outcome.Interrupted:
            return qsTr("Transfer ended at %1%").arg(root.islandService.maxPercent);
        default:
            return qsTr("Couldn't send to %1").arg(root.deviceName);
        }
    }
    readonly property var    islandService: root.island
    readonly property int    outcome: root.islandService.outcome
    readonly property color  outcomeColor: {
        switch (outcome) {
        case DragAndDropService.Outcome.Sent:
            return ColorsService.m3Colors.m3Green;
        case DragAndDropService.Outcome.Partial:
            return ColorsService.m3Colors.m3Tertiary;
        case DragAndDropService.Outcome.Interrupted:
            return ColorsService.m3Colors.m3Tertiary;
        default:
            return ColorsService.m3Colors.m3Error;
        }
    }
    readonly property string outcomeIcon: {
        switch (outcome) {
        case DragAndDropService.Outcome.Sent:
            return "check_circle";
        case DragAndDropService.Outcome.Partial:
            return "warning";
        case DragAndDropService.Outcome.Cancelled:
            return "cancel";
        case DragAndDropService.Outcome.Interrupted:
            return "warning";
        default:
            return "error";
        }
    }

    implicitHeight: contentHeight
    implicitWidth: doneRowLayout.implicitWidth

    RowLayout {
        id: doneRowLayout

        anchors.centerIn: parent
        spacing: Appearance.spacing.normal
        visible: root.active

        ExtendedFloatingButton {
            color: "transparent"
            icon.color: root.outcomeColor
            icon.name: root.outcomeIcon
            icon.size: Appearance.fonts.size.extraLarge
            text: root.headlineText
            textColor: ColorsService.m3Colors.m3OnSurface
            onClicked: {}
        }

        StyledText {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: root.detailText
            visible: root.detailText !== ""
        }
    }
}
