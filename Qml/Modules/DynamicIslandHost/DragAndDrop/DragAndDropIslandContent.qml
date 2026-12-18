pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Services.KdeConnect

Item {
    id: root

    property real islandRadius: DragAndDropService.currentState > DragAndDropService.State.Dragging ? Appearance.rounding.normal : Appearance.rounding.full

    anchors.fill: parent
    implicitHeight: {
        var child = stackLayout.children[stackLayout.currentIndex];
        return Math.max(44, (child ? child.implicitHeight : 0) + 16);
    }
    implicitWidth: {
        var child = stackLayout.children[stackLayout.currentIndex];
        return Math.max(120, (child ? child.implicitWidth : 0) + 24);
    }

    DropArea {
        id: dropArea

        anchors.fill: parent
        onDropped: drop => {
            if (DragAndDropService.currentState !== DragAndDropService.State.Dragging)
                return;
            var incoming = [];
            for (var i = 0; i < drop.urls.length; i++)
                incoming.push(String(drop.urls[i]).replace("file://", ""));
            DragAndDropService.droppedFiles = DragAndDropService.droppedFiles.concat(incoming);
            DragAndDropService.currentState = DragAndDropService.State.FilesDropped;
        }
        onEntered: drag => {
            if (drag.hasUrls && (DragAndDropService.currentState === DragAndDropService.State.Idle || DragAndDropService.currentState === DragAndDropService.State.FilesDropped))
                DragAndDropService.currentState = DragAndDropService.State.Dragging;
        }
        onExited: {
            if (DragAndDropService.currentState === DragAndDropService.State.Dragging)
                DragAndDropService.currentState = DragAndDropService.droppedFiles.length > 0 ? DragAndDropService.State.FilesDropped : DragAndDropService.State.Idle;
        }
        onPositionChanged: drag => {
            if (!drag.hasUrls && DragAndDropService.currentState === DragAndDropService.State.Dragging)
                DragAndDropService.currentState = DragAndDropService.droppedFiles.length > 0 ? DragAndDropService.State.FilesDropped : DragAndDropService.State.Idle;
        }
    }

    StackLayout {
        id: stackLayout

        anchors.fill: parent
        currentIndex: {
            switch (DragAndDropService.currentState) {
            case DragAndDropService.State.Idle:
            case DragAndDropService.State.Dragging:
                return 0;
            case DragAndDropService.State.FilesDropped:
                return 1;
            case DragAndDropService.State.SelectingDevice:
                return 2;
            case DragAndDropService.State.ConfirmDevice:
                return 3;
            case DragAndDropService.State.Transferring:
                return 4;
            case DragAndDropService.State.Completed:
                return 5;
            default:
                return 0;
            }
        }

        DraggingContent {
            active: DragAndDropService.isDragging
        }

        FilesDroppedContent {
            active: DragAndDropService.isFilesDropped
            island: DragAndDropService
        }

        DeviceListContent {
            active: DragAndDropService.isSelectingDevice
            island: DragAndDropService
        }

        ConfirmDeviceContent {
            active: DragAndDropService.isConfirmDevice
            island: DragAndDropService
        }

        ProgressContent {
            active: DragAndDropService.isTransferring
            island: DragAndDropService
        }

        DoneContent {
            active: DragAndDropService.isCompleted
            island: DragAndDropService
        }
    }
}
