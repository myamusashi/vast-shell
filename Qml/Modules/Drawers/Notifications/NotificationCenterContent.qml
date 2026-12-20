pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Modules.Drawers.Notifications.Components
import qs.Services.Notifications
import qs.Services.Theme
import qs.Core.Utils

StyledRect {
    id: centerRoot

    property alias loader: loader

    color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainer, 0.4)
    radius: Appearance.rounding.normal

    Row {
        id: headerButtons

        height: 50
        spacing: Appearance.spacing.small

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 10
        }

        StyledRect {
            anchors.verticalCenter: parent.verticalCenter
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: 30
            implicitWidth: Math.ceil(clearMetrics.advanceWidth(textClear.text)) + 32

            FontMetrics {
                id: clearMetrics

                font: textClear.font
            }

            StyledText {
                id: textClear

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                text: qsTr("Clear all")
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: NotificationsService.clearAll()
            }
        }

        StyledRect {
            id: dndButton

            anchors.verticalCenter: parent.verticalCenter
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: 30
            implicitWidth: 30

            Icon {
                id: iconDnD

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurface
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: NotificationsService.dnd ? IconMap.notificationsOff : IconMap.notificationsActive
                type: Icon.Material
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: NotificationsService.dnd = !NotificationsService.dnd
            }

            Tooltip {
                anchorItem: dndButton
                text: NotificationsService.dnd ? qsTr("Disable Do Not Disturb") : qsTr("Enable Do Not Disturb")
            }
        }
    }

    Loader {
        id: loader

        active: true
        asynchronous: true
        sourceComponent: StyledRect {
            anchors.fill: parent
            clip: true
            color: "transparent"

            ListView {
                id: notifListView

                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: 200
                spacing: Appearance.spacing.small
                delegate: WrapperItem {
                    id: root

                    required property var modelData

                    clip: true
                    implicitHeight: Math.max(iconLayout.implicitHeight, contentLayout.implicitHeight) + 20
                    implicitWidth: notifListView.width
                    leftMargin: 10

                    NAnim {
                        id: swipeOutAnim

                        duration: Appearance.animations.durations.small
                        property: "x"
                        target: root
                        onFinished: {
                            fadeOutAnim.start();
                        }
                    }

                    NAnim {
                        id: fadeOutAnim

                        duration: Appearance.animations.durations.small
                        from: 1.0
                        property: "opacity"
                        target: root
                        to: 0.0
                    }

                    SpringAnimation {
                        id: springBackAnim

                        damping: 0.3
                        property: "x"
                        spring: 2
                        target: root
                        to: 0
                    }

                    Timer {
                        id: closeTimer

                        interval: swipeOutAnim.duration + fadeOutAnim.duration
                        onTriggered: root.modelData.close()
                    }

                    WrapperRectangle {
                        clip: true
                        color: root.modelData.urgency === NotificationUrgency.Critical ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3SurfaceContainer
                        margin: Appearance.margin.small
                        radius: Appearance.rounding.normal

                        border {
                            color: root.modelData.urgency === NotificationUrgency.Critical ? ColorsService.m3Colors.m3Error : "transparent"
                            width: root.modelData.urgency === NotificationUrgency.Critical ? 1 : 0
                        }

                        Item {

                            RippleMouseArea {
                                id: delegateMouseNotif

                                anchors.fill: parent
                                hoverEnabled: true

                                drag {
                                    axis: Drag.XAxis
                                    maximumX: root.width
                                    minimumX: -root.width
                                    target: root
                                    onActiveChanged: {
                                        if (drag.active)
                                            return;
                                        const swipeThreshold = root.width * 0.35;

                                        if (Math.abs(root.x) > swipeThreshold) {
                                            swipeOutAnim.to = root.x > 0 ? root.width * 1.2 : -root.width * 1.2;
                                            swipeOutAnim.start();
                                            closeTimer.start();
                                        } else {
                                            springBackAnim.start();
                                        }
                                    }
                                }
                            }

                            Row {
                                spacing: Appearance.spacing.smaller

                                anchors {
                                    fill: parent
                                    leftMargin: Appearance.margin.small
                                    rightMargin: Appearance.margin.small
                                    topMargin: Appearance.margin.small
                                }

                                NotificationIcon {
                                    id: iconLayout

                                    modelData: root.modelData
                                }

                                NotificationContent {
                                    id: contentLayout

                                    modelData: root.modelData
                                    width: parent.width - iconLayout.width - parent.spacing
                                }
                            }
                        }
                    }
                }
                model: ScriptModel {
                    values: [...NotificationsService.notClosed]
                }

                anchors {
                    fill: parent
                    rightMargin: 10
                }
            }

            StyledText {
                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.medium
                opacity: 0.6
                text: qsTr("No notifications")
                visible: NotificationsService.notClosed.length === 0
            }
        }

        anchors {
            bottom: parent.bottom
            bottomMargin: 10
            left: parent.left
            right: parent.right
            top: headerButtons.bottom
            topMargin: Appearance.margin.normal
        }
    }
}
