pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    readonly property bool       onFocusedMonitor: FocusedMonitorState.isOnFocusedMonitor(panelWindow.modelData.name) // qmllint disable
    readonly property real       parentBottomInset: parent?.bottomInset ?? 0 // qmllint disable missing-property
    readonly property real       parentHoleWidth: parent?.holeWidth ?? (parent ? parent.width : 0) // qmllint disable missing-property
    readonly property real       parentLeftInset: parent?.leftInset ?? 0 // qmllint disable missing-property
    readonly property int        pillHeight: 104
    readonly property int        pillWidth: Math.min(260, Math.max(180, Math.floor(parentHoleWidth - Appearance.margin.large * 2)))
    readonly property bool       shouldShow: BrightnessService.available && GlobalStates.isOSDVisible("brightness")
    readonly property list<Item> visibleMaskItems: [root, elevation.shadowItem]

    property bool                primed: false

    implicitHeight: pillHeight
    implicitWidth: shouldShow && onFocusedMonitor ? pillWidth : 0
    visible: implicitWidth > 0
    x: Math.round(parentLeftInset + (parentHoleWidth - width) / 2)
    y: Math.round((parent ? parent.height : 0) - parentBottomInset - GlobalStates.reservedBottomSpace - Appearance.spacing.large - height)
    Behavior on implicitWidth {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Connections {

        function onValueChanged() {
            if (!BrightnessService.available)
                return;
            if (!root.primed) {
                root.primed = true;
                return;
            }
            GlobalStates.showOSD("brightness");
        }

        target: BrightnessService
    }

    Elevation {
        id: elevation

        level: 3
        radius: Appearance.rounding.small
    }

    Loader {
        active: root.shouldShow && root.onFocusedMonitor
        anchors.fill: parent
        asynchronous: true
        sourceComponent: StyledRect {
            id: pill

            readonly property real levelRatio: BrightnessService.value / (BrightnessService.maxValue || 1)

            property bool          showLevel: false

            anchors.fill: parent
            clip: true
            color: GlobalStates.drawerColors
            radius: Appearance.rounding.small

            Timer {
                id: levelHideTimer

                interval: 500
                onTriggered: pill.showLevel = false
            }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered)
                        GlobalStates.pauseOSD("brightness");
                    else
                        GlobalStates.resumeOSD("brightness");
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: Appearance.spacing.small

                Item {
                    id: levelDisplay

                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitHeight: 48
                    implicitWidth: 48

                    Item {
                        id: iconSwap

                        anchors.fill: parent
                        opacity: pill.showLevel ? 0 : 1
                        scale: pill.showLevel ? 0.5 : 1
                        Behavior on opacity {
                            NAnim {
                                duration: Appearance.animations.durations.expressiveDefaultSpatial
                                easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                            }
                        }
                        Behavior on scale {
                            NAnim {
                                duration: Appearance.animations.durations.expressiveDefaultSpatial
                                easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
                            }
                        }

                        Icon {
                            id: brightnessIcon

                            anchors.centerIn: parent
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Math.round(Appearance.fonts.size.extraLarge * 1.4)
                            themedIcon: IconMap.brightness5

                            // Lower brightness -> darker icon
                            opacity: 0.25 + 0.75 * pill.levelRatio
                            type: Icon.Material
                            Behavior on opacity {
                                NAnim {
                                    duration: Appearance.animations.durations.normal
                                }
                            }
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Math.round(Appearance.fonts.size.extraLarge * 0.8)
                        font.weight: Font.DemiBold
                        opacity: pill.showLevel ? 1 : 0
                        scale: pill.showLevel ? 1 : 0.5
                        text: BrightnessService.value.toFixed(0)
                        Behavior on opacity {
                            NAnim {
                                duration: Appearance.animations.durations.small
                            }
                        }
                        Behavior on scale {
                            NAnim {
                                duration: Appearance.animations.durations.small
                            }
                        }
                    }
                }

                BrightnessSegmentBar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    onInteractEnded: {
                        GlobalStates.resumeOSD("brightness");
                        levelHideTimer.restart();
                    }
                    onInteractStarted: {
                        GlobalStates.pauseOSD("brightness");
                        levelHideTimer.stop();
                        pill.showLevel = true;
                    }
                }
            }
        }
    }
}
