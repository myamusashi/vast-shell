pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Services.Theme

Item {
    id: root

    required property string activeFocusZone
    required property bool   allowHover
    required property bool   allowTileDrag
    required property bool   captureEnabled
    required property point  dragScenePoint
    required property string dragTargetWorkspaceAddress
    required property string draggedWindowAddress
    required property int    focusedCardIndex
    required property string hoveredWorkspaceAddress
    required property bool   isDragging
    required property string lockedSourceWorkspaceAddress
    required property string monitorActiveWorkspaceAddress
    required property real   monitorHeight
    required property real   monitorWidth
    required property real   monitorX
    required property real   monitorY
    required property var    monitorWorkspaces
    required property string nextWorkspaceAddress
    required property string selectedWorkspaceAddress
    required property var    toplevelsByWorkspace

    readonly property int    cardOverflowPadding: 6
    readonly property real   maxStripWidth: Math.max(240, parent ? parent.width - Appearance.margin.large * 2 : 900)
    readonly property int    stripPadding: Appearance.padding.large

    property color           urgentColor: ColorsService.m3Colors.m3Red

    signal                   newWorkspaceClicked
    signal                   toplevelDragEnded(real sceneX, real sceneY)
    signal                   toplevelDragMoved(real sceneX, real sceneY)
    signal                   toplevelDragStarted(var toplevel, real sceneX, real sceneY)
    signal                   workspaceClicked(string workspaceAddress, int cardIndex)
    signal                   workspaceDoubleClicked(string workspaceAddress)
    signal                   workspaceHoverEntered(string workspaceAddress)
    signal                   workspaceHoverExited(string workspaceAddress)

    function                 workspaceAddressAtScenePoint(sceneX: real, sceneY: real): string {
        return OverviewService.workspaceAddressAtScenePoint(workspaceRepeater, newWorkspaceCard, root.nextWorkspaceAddress, sceneX, sceneY);
    }

    implicitHeight: stripSurface.implicitHeight
    implicitWidth: Math.min(root.maxStripWidth, cardsFlickable.contentWidth + root.stripPadding * 2)
    onFocusedCardIndexChanged: OverviewService.ensureCardVisible(cardsFlickable, workspaceRepeater, newWorkspaceCard, focusedCardIndex)

    Elevation {
        level: 3
        radius: stripSurface.radius
    }

    StyledRect {
        id: stripSurface

        anchors.fill: parent
        border.color: ColorsService.m3Colors.m3OutlineVariant
        border.width: 1
        color: OverviewService.color
        implicitHeight: cardsFlickable.implicitHeight + root.stripPadding * 2
        radius: Appearance.rounding.large

        MouseArea {
            acceptedButtons: Qt.AllButtons
            anchors.fill: parent
        }

        Flickable {
            id: cardsFlickable

            anchors {
                fill: parent
                margins: root.stripPadding
            }

            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: cardsRow.implicitHeight + root.cardOverflowPadding * 2
            contentWidth: cardsRow.implicitWidth + root.cardOverflowPadding * 2
            flickableDirection: Flickable.HorizontalFlick
            implicitHeight: cardsRow.implicitHeight + root.cardOverflowPadding * 2
            interactive: contentWidth > width && !root.isDragging
            pressDelay: 0
            onContentWidthChanged: OverviewService.ensureCardVisible(cardsFlickable, workspaceRepeater, newWorkspaceCard, root.focusedCardIndex)
            onWidthChanged: OverviewService.ensureCardVisible(cardsFlickable, workspaceRepeater, newWorkspaceCard, root.focusedCardIndex)

            RowLayout {
                id: cardsRow

                spacing: Appearance.spacing.large
                x: root.cardOverflowPadding
                y: root.cardOverflowPadding

                Repeater {
                    id: workspaceRepeater

                    model: ScriptModel {
                        objectProp: "address"
                        values: root.monitorWorkspaces
                    }
                    delegate: WorkspaceCard {
                        required property int index
                        required property var modelData

                        allowHover: root.allowHover
                        allowTileDrag: root.allowTileDrag
                        captureEnabled: root.captureEnabled
                        draggedWindowAddress: root.draggedWindowAddress
                        isDragOver: root.dragTargetWorkspaceAddress === modelData.address
                        isHovered: root.hoveredWorkspaceAddress === modelData.address
                        isKeyboardFocused: root.activeFocusZone === "cards" && root.focusedCardIndex === index
                        isLockedSource: root.lockedSourceWorkspaceAddress !== "" && root.lockedSourceWorkspaceAddress === modelData.address
                        isMonitorActive: modelData.address === root.monitorActiveWorkspaceAddress
                        isNewWorkspaceCard: false
                        isSelected: root.selectedWorkspaceAddress === modelData.address
                        monitorHeight: root.monitorHeight
                        monitorWidth: root.monitorWidth
                        monitorX: root.monitorX
                        monitorY: root.monitorY
                        urgentColor: root.urgentColor
                        wallpaperSource: ColorsService.wallpaperSource
                        workspaceAddress: modelData.address
                        workspaceName: modelData.name
                        workspaceToplevels: root.toplevelsByWorkspace[modelData.address] ?? []
                        onClicked: workspaceAddress => root.workspaceClicked(workspaceAddress, index)
                        onDoubleClicked: workspaceAddress => root.workspaceDoubleClicked(workspaceAddress)
                        onHoverEntered: workspaceAddress => root.workspaceHoverEntered(workspaceAddress)
                        onHoverExited: workspaceAddress => root.workspaceHoverExited(workspaceAddress)
                        onToplevelDragEnded: (sceneX, sceneY) => root.toplevelDragEnded(sceneX, sceneY)
                        onToplevelDragMoved: (sceneX, sceneY) => root.toplevelDragMoved(sceneX, sceneY)
                        onToplevelDragStarted: (toplevel, sceneX, sceneY) => root.toplevelDragStarted(toplevel, sceneX, sceneY)
                    }
                }

                WorkspaceCard {
                    id: newWorkspaceCard

                    readonly property int cardSlotIndex: root.monitorWorkspaces.length

                    allowHover: root.allowHover
                    allowTileDrag: false
                    captureEnabled: false
                    draggedWindowAddress: root.draggedWindowAddress
                    isDragOver: root.dragTargetWorkspaceAddress === root.nextWorkspaceAddress
                    isHovered: root.hoveredWorkspaceAddress === root.nextWorkspaceAddress
                    isKeyboardFocused: root.activeFocusZone === "cards" && root.focusedCardIndex === cardSlotIndex
                    isLockedSource: false
                    isMonitorActive: false
                    isNewWorkspaceCard: true
                    isSelected: root.selectedWorkspaceAddress === root.nextWorkspaceAddress
                    monitorHeight: root.monitorHeight
                    monitorWidth: root.monitorWidth
                    monitorX: root.monitorX
                    monitorY: root.monitorY
                    urgentColor: root.urgentColor
                    wallpaperSource: ""
                    workspaceAddress: root.nextWorkspaceAddress
                    workspaceName: ""
                    workspaceToplevels: []
                    onClicked: root.newWorkspaceClicked()
                    onHoverEntered: workspaceAddress => root.workspaceHoverEntered(workspaceAddress)
                    onHoverExited: workspaceAddress => root.workspaceHoverExited(workspaceAddress)
                }
            }
        }
    }

    Timer {
        id: dragAutoScrollTimer

        readonly property real edgeZone: 64
        readonly property real maxStepPerTick: 16
        readonly property real verticalTolerance: 24

        interval: 16
        repeat: true
        running: root.isDragging && cardsFlickable.contentWidth > cardsFlickable.width
        onTriggered: {
            const localPoint = cardsFlickable.mapFromItem(null, root.dragScenePoint.x, root.dragScenePoint.y);
            if (localPoint.y < -verticalTolerance || localPoint.y > cardsFlickable.height + verticalTolerance)
                return;
            let step = 0;
            if (localPoint.x >= 0 && localPoint.x < edgeZone) {
                const ratio = (edgeZone - localPoint.x) / edgeZone;
                step        = -Math.max(4, Math.round(maxStepPerTick * ratio));
            } else if (localPoint.x <= cardsFlickable.width && localPoint.x > cardsFlickable.width - edgeZone) {
                const ratio = (localPoint.x - (cardsFlickable.width - edgeZone)) / edgeZone;
                step        = Math.max(4, Math.round(maxStepPerTick * ratio));
            }
            if (step === 0)
                return;
            const maxContentX = Math.max(0, cardsFlickable.contentWidth - cardsFlickable.width);
            const nextX       = Math.max(0, Math.min(maxContentX, cardsFlickable.contentX + step));
            if (nextX !== cardsFlickable.contentX) {
                cardsFlickable.contentX = nextX;
                root.toplevelDragMoved(root.dragScenePoint.x, root.dragScenePoint.y);
            }
        }
    }
}
