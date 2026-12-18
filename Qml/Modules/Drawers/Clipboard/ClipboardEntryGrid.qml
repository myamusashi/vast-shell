pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Vast.Clipboard

import qs.Core.States
import qs.Core.Configs
import qs.Components.Base
import qs.Services.Theme

Item {
    id: root

    required property string searchText
    required property var    uiState

    property alias           entryList: gridEntryList
    property alias           verticalFlick: verticalFlick

    function                 resetToBeginning(): void {
        gridEntryList.contentX = 0;
        verticalFlick.contentY = 0;
        if (gridEntryList.count > 0) {
            gridEntryList.currentIndex = 0;
            gridEntryList.positionViewAtIndex(0, GridView.Beginning);
        }
        gridEntryList.ensureCurrentVisible();
    }

    implicitHeight: gridEntryList.height

    Flickable {
        id: verticalFlick

        anchors.bottom: pageIndicatorContainer.top
        anchors.bottomMargin: Appearance.margin.small
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Appearance.margin.small
        clip: true
        contentHeight: gridEntryList.height
        contentWidth: width
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }
        onHeightChanged: gridEntryList.ensureCurrentVisible()

        GridView {
            id: gridEntryList

            readonly property int currentPage: Math.max(0, Math.min(totalPages - 1, Math.round(contentX / width)))
            readonly property int itemsPerPage: Math.max(1, Configs.clipboard.listEntries)
            readonly property int maxVisibleCount: Math.min(count, Configs.clipboard.maxEntries)
            readonly property int totalPages: Math.max(1, Math.ceil(maxVisibleCount / itemsPerPage))
            readonly property int visualEnd: root.uiState.visualActive ? Math.max(root.uiState.visualAnchor, currentIndex) : -1
            readonly property int visualSelectableCount: {
                let n = 0;
                for (let i = visualStart; i <= visualEnd; ++i) {
                    const t = ClipboardManager.model.typeAtRow(i);
                    if (t === "text" || t === "html")
                        ++n;
                }
                return n;
            }
            readonly property int visualStart: root.uiState.visualActive ? Math.min(root.uiState.visualAnchor, currentIndex) : -1

            function              clampCurrentIndex() {
                currentIndex = maxVisibleCount > 0 ? Math.max(0, Math.min(currentIndex, maxVisibleCount - 1)) : -1;
            }

            function              ensureCurrentVisible() {
                if (currentIndex < 0)
                    return;

                const viewport = verticalFlick.height;
                if (viewport <= cellHeight || currentIndex % itemsPerPage === 0) {
                    verticalFlick.contentY = 0;
                    return;
                }

                const itemY    = (currentIndex % itemsPerPage) * cellHeight;
                const currentY = verticalFlick.contentY;
                let targetY    = -1;
                if (itemY < currentY)
                    targetY = itemY;
                else if (itemY + cellHeight > currentY + viewport)
                    targetY = itemY + cellHeight - viewport;
                if (targetY < 0)
                    return;
                targetY                = Math.max(0, Math.min(targetY, verticalFlick.contentHeight - viewport));
                verticalFlick.contentY = targetY;
            }

            function              moveCurrentIndexByPage(delta) {
                const page    = currentPage;
                const newPage = page + delta;
                if (newPage < 0 || newPage >= totalPages)
                    return;

                const row       = currentIndex % itemsPerPage;
                const pageStart = newPage * itemsPerPage;
                const pageEnd   = Math.min(pageStart + itemsPerPage, maxVisibleCount) - 1;

                currentIndex    = Math.min(Math.max(pageStart + row, pageStart), pageEnd);
                contentX        = newPage * width;
            }

            function              moveCurrentIndexDown() {
                if (currentIndex < maxVisibleCount - 1)
                    currentIndex++;
            }

            function              moveCurrentIndexLeft() {
                moveCurrentIndexByPage(-1);
            }

            function              moveCurrentIndexRight() {
                moveCurrentIndexByPage(1);
            }

            function              moveCurrentIndexUp() {
                if (currentIndex > 0)
                    currentIndex--;
            }

            function              visualSelectedIds(): var {
                const ids   = [];
                const start = Math.min(root.uiState.visualAnchor, currentIndex);
                const end   = Math.max(root.uiState.visualAnchor, currentIndex);
                for (let i = start; i <= end; ++i)
                    ids.push(ClipboardManager.model.idAtRow(i));
                return ids;
            }

            ScrollBar.horizontal: horizontalScrollBar
            boundsBehavior: Flickable.StopAtBounds
            cellHeight: 64 + Appearance.spacing.small
            cellWidth: width
            clip: false
            currentIndex: 0
            flow: GridView.FlowTopToBottom
            height: Math.max(1, Configs.clipboard.listEntries) * (64 + Appearance.spacing.small)
            highlightFollowsCurrentItem: true
            highlightMoveDuration: 0
            highlightRangeMode: GridView.ApplyRange
            maximumFlickVelocity: 1000
            model: ClipboardManager.model
            snapMode: GridView.SnapOneRow
            width: verticalFlick.width
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AlwaysOff
            }
            add: Transition {

                NAnim {
                    from: 0
                    properties: "opacity,scale"
                    to: 1
                }
            }
            addDisplaced: Transition {

                NAnim {
                    duration: Appearance.animations.durations.small
                    properties: "opacity,scale"
                    to: 1
                }
            }
            delegate: ClipboardEntryDelegate {
                required property var modelData

                entryId: modelData.entryId
                fileName: modelData.fileName
                height: 64
                inVisual: root.uiState.visualActive && index >= gridEntryList.visualStart && index <= gridEntryList.visualEnd
                isSelected: GridView.isCurrentItem // qmllint disable
                pinned: modelData.pinned
                preview: modelData.preview
                sourceApp: modelData.sourceApp
                timestamp: modelData.timestamp
                type: modelData.type
                visible: index < Configs.clipboard.maxEntries
                width: GridView.view.cellWidth // qmllint disable
                onActivated: {
                    gridEntryList.currentIndex = index;
                    ClipboardManager.copyToClipboard(entryId);
                    if (!Configs.clipboard.keepOpenAfterCopy)
                        GlobalStates.isClipboardOpen = false;
                }
                onPinToggled: (id, s) => ClipboardManager.pin(id, s)
                onRemoveRequested: id => ClipboardManager.remove(id)
            }
            displaced: Transition {

                NAnim {
                    duration: Appearance.animations.durations.small
                    properties: "opacity,scale"
                    to: 1
                }
            }
            highlight: StyledRect {
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                height: 64
                radius: Appearance.rounding.small
                width: gridEntryList.cellWidth
            }
            move: Transition {

                NAnim {
                    duration: Appearance.animations.durations.small
                    properties: "x,y"
                }

                NAnim {
                    duration: Appearance.animations.durations.small
                    properties: "opacity,scale"
                    to: 1
                }
            }
            rebound: Transition {

                NAnim {
                    properties: "x,y"
                }
            }
            remove: Transition {

                NAnim {
                    from: 1
                    properties: "opacity,scale"
                    to: 0
                }
            }
            onContentXChanged: {
                var maxContentX = Math.max(0, (totalPages - 1) * width);
                if (contentX > maxContentX) {
                    contentX = maxContentX;
                }
            }
            onCurrentIndexChanged: ensureCurrentVisible()
            onCountChanged: clampCurrentIndex()
            onMaxVisibleCountChanged: clampCurrentIndex()
        }
    }

    StyledText {
        anchors.centerIn: verticalFlick
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.medium
        text: {
            if (root.searchText.length > 0)
                return qsTr("No results for ") + root.searchText;
            if (ClipboardManager.model.typeFilter !== ClipboardModel.All)
                return qsTr("No matching entries");
            return qsTr("Clipboard is empty");
        }
        visible: gridEntryList.count === 0
    }

    Item {
        id: pageIndicatorContainer

        anchors.bottom: horizontalScrollBar.top
        anchors.bottomMargin: Appearance.margin.small
        anchors.left: parent.left
        anchors.leftMargin: Appearance.margin.normal
        anchors.right: parent.right
        anchors.rightMargin: Appearance.margin.normal
        clip: true
        height: 6
        visible: gridEntryList.totalPages > 1

        Row {
            id: pageIndicatorRow

            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Repeater {
                model: gridEntryList.totalPages
                delegate: Rectangle {
                    required property int index

                    color: gridEntryList.currentPage === index ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OutlineVariant
                    implicitHeight: 6
                    implicitWidth: gridEntryList.currentPage === index ? 16 : 6
                    opacity: gridEntryList.currentPage === index ? 1.0 : 0.5
                    radius: 3
                    Behavior on implicitWidth {
                        NAnim {}
                    }
                    Behavior on opacity {
                        NAnim {}
                    }
                }
            }
        }
    }

    ScrollBar {
        id: horizontalScrollBar

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        orientation: Qt.Horizontal
        policy: ScrollBar.AsNeeded
    }
}
