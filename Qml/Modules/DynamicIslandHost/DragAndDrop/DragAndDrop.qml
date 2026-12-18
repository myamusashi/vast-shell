pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Core.States
import qs.Modules.DynamicIslandHost
import qs.Services.KdeConnect

Scope {
    Component.onCompleted: {
        if (GlobalStates.isDragAndDropActive)
            DragAndDropService.openIsland();
    }

    Component {
        id: islandContent

        DragAndDropIslandContent {}
    }

    IslandHost {
        content: islandContent
        propertyName: "islandContent"
        service: DragAndDropService
    }

    Connections {

        function onIslandContentChanged(): void {
            if (GlobalStates.isDragAndDropActive)
                DragAndDropService.openIsland();
        }

        target: DragAndDropService
    }
}
