pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Components.Input
import qs.Services.Theme

Item {
    id: root

    anchors.fill: parent

    FocusCage {
        active: GlobalStates.isLauncherOpen && GlobalStates.keyboardFocusOwner === "launcher"
        anchors.fill: parent
        defaultFocus: search
        owner: "launcher"

        ColumnLayout {
            id: contentLayout

            function cycleCategory(step: int): void {
                LauncherService.cycleCategory(step);
                selectionReset.restart();
            }

            anchors.fill: parent
            anchors.margins: Appearance.margin.large
            spacing: Appearance.spacing.normal

            Connections {

                function onQueryChanged() {
                    if (LauncherService.query !== search.text)
                        search.text = LauncherService.query;
                }

                target: LauncherService
            }

            Timer {
                id: selectionReset

                interval: 80
                repeat: false
                onTriggered: {
                    listView.currentIndex = listView.count > 0 ? 0 : -1;
                    listView.positionViewAtBeginning();
                }
            }

            MaterialTextField {
                id: search

                Layout.fillWidth: true
                label: LauncherService.placeholderText
                Keys.onPressed: function (event) {
                    switch (event.key) {
                    case Qt.Key_Escape:
                        GlobalStates.closePanel("launcher");
                        break;
                    case Qt.Key_Tab:
                    case Qt.Key_Right:
                        contentLayout.cycleCategory(1);
                        break;
                    case Qt.Key_Backtab:
                    case Qt.Key_Left:
                        contentLayout.cycleCategory(-1);
                        break;
                    case Qt.Key_Down:
                        listView.incrementCurrentIndex();
                        break;
                    case Qt.Key_Up:
                        listView.decrementCurrentIndex();
                        break;
                    default:
                        return;
                    }

                    event.accepted = true;
                }
                onAccepted: {
                    const row = LauncherService.filteredItems[listView.currentIndex];

                    if (row)
                        LauncherService.activateRow(row);
                }
                onTextChanged: {
                    LauncherService.query = text;
                    selectionReset.restart();
                }
            }

            RowLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                spacing: Appearance.spacing.normal

                CategoryList {
                    id: categoryList

                    Layout.fillHeight: true
                    onCategorySelected: function (categoryId) {
                        LauncherService.activeCategory = categoryId;
                        selectionReset.restart();
                    }
                }

                ColumnLayout {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.normal

                    ListView {
                        id: listView

                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        cacheBuffer: 200
                        clip: true
                        highlightFollowsCurrentItem: true
                        highlightMoveDuration: 200
                        highlightMoveVelocity: -1
                        maximumFlickVelocity: 1000
                        spacing: Appearance.spacing.normal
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
                                property: "y"
                            }

                            NAnim {
                                properties: "opacity,scale"
                                to: 1
                            }
                        }
                        delegate: LauncherRow {
                            implicitWidth: listView.width
                            onRowClicked: rowIndex => {
                                const row = LauncherService.filteredItems[rowIndex];

                                if (row)
                                    LauncherService.activateRow(row);
                            }
                            onRowHovered: rowIndex => listView.currentIndex = rowIndex
                        }
                        displaced: Transition {

                            NAnim {
                                property: "y"
                            }

                            NAnim {
                                properties: "opacity,scale"
                                to: 1
                            }
                        }
                        highlight: StyledRect {
                            color: ColorsService.m3Colors.m3SurfaceContainerHigh
                            width: listView.width
                        }
                        model: LauncherService.resultsModel
                        section.criteria: ViewSection.FullString
                        section.delegate: Item {
                            id: sectionHeader

                            required property string section

                            implicitHeight: sectionText.implicitHeight + Appearance.margin.small * 2
                            implicitWidth: listView.width

                            StyledText {
                                id: sectionText

                                anchors {
                                    left: parent.left
                                    leftMargin: Appearance.margin.normal
                                    right: parent.right
                                    rightMargin: Appearance.margin.normal
                                    verticalCenter: parent.verticalCenter
                                }

                                color: ColorsService.m3Colors.m3Primary
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: sectionHeader.section
                            }
                        }
                        section.property: "categoryLabel"
                        move: Transition {

                            NAnim {
                                property: "y"
                            }

                            NAnim {
                                properties: "opacity,scale"
                                to: 1
                            }
                        }
                        rebound: Transition {

                            NAnim {
                                property: "x,y"
                            }
                        }
                        remove: Transition {

                            NAnim {
                                from: 1
                                properties: "opacity,scale"
                                to: 0
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.large
                        horizontalAlignment: Text.AlignHCenter
                        text: LauncherService.emptyText
                        visible: listView.count === 0
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}
