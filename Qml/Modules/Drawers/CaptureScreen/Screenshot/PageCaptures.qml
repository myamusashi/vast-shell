pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Capture
import qs.Services.Theme
import qs.Core.Utils

WrapperItem {
    id: root

    signal goBack
    signal openFile(string path)

    clip: true

    ColumnLayout {
        spacing: Appearance.spacing.small

        StyledRect {
            Layout.fillWidth: true
            Layout.preferredHeight: Appearance.margin.normal + Appearance.fonts.size.normal
            color: "transparent"
            radius: Appearance.rounding.small

            RowLayout {
                spacing: Appearance.spacing.small

                anchors {
                    fill: parent
                    leftMargin: Appearance.spacing.small
                }

                Icon {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.arrowBack
                    type: Icon.Material
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.DemiBold
                    text: qsTr("Captures")
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: root.goBack()
            }
        }

        GridView {
            id: gridView

            readonly property int  columnCount: Math.max(2, Math.floor(width / 110))
            readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1.0

            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredHeight: Math.ceil(count / columnCount) * cellHeight
            boundsBehavior: Flickable.StopAtBounds
            cellHeight: Math.max(88, Math.round(cellWidth * 0.92))
            cellWidth: Math.max(80, Math.floor(width / columnCount))
            clip: true
            focus: true
            keyNavigationEnabled: true
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }
            delegate: StyledRect {
                id: delegateRoot

                required property int index
                required property var modelData

                color: gridView.currentIndex === index ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.15) : (delegateMouse.containsMouse ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.08) : "transparent")
                height: Math.max(40, gridView.cellHeight - Appearance.spacing.small)
                radius: Appearance.rounding.small
                width: Math.max(40, gridView.cellWidth - Appearance.spacing.small)

                Image {
                    id: thumbnail

                    anchors.centerIn: parent
                    asynchronous: true
                    cache: true
                    clip: true
                    fillMode: Image.PreserveAspectCrop
                    height: Math.max(32, parent.height - Appearance.margin.larger)
                    source: delegateRoot.modelData.path ? "file://" + delegateRoot.modelData.path : ""
                    sourceSize: Qt.size(Math.ceil(140 * gridView.dpr), Math.ceil(128 * gridView.dpr))
                    width: Math.max(32, parent.width - Appearance.margin.larger)
                }

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.large
                    themedIcon: IconMap.image
                    type: Icon.Material
                    visible: thumbnail.status !== Image.Ready && thumbnail.status !== Image.Loading
                }

                RippleMouseArea {
                    id: delegateMouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        gridView.currentIndex = delegateRoot.index;
                        root.openFile(delegateRoot.modelData.path);
                    }
                }

                Tooltip {
                    anchorItem: delegateRoot
                    text: delegateRoot.modelData?.name ?? ""
                }
            }
            model: ScriptModel {
                values: [...CaptureHistoryService.screenshotFiles]
            }
            Keys.onDownPressed: {
                if (gridView.currentIndex < gridView.count - 1)
                    gridView.currentIndex++;
            }
            Keys.onLeftPressed: {
                if (gridView.currentIndex > 0)
                    gridView.currentIndex--;
            }
            Keys.onRightPressed: {
                if (gridView.currentIndex < gridView.count - 1)
                    gridView.currentIndex++;
            }
            Keys.onUpPressed: {
                if (gridView.currentIndex > 0)
                    gridView.currentIndex--;
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("No captures yet")
            visible: gridView.count === 0
        }
    }
}
