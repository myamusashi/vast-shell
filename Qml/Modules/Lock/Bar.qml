pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Services
import qs.Core.Utils
import qs.Services.Theme

StyledRect {
    id: bottomWrapperRect

    required property bool showErrorMessage
    required property bool unlockInProgress

    property alias         contentLayout: rowLayout
    property alias         lockIcon: lockIcon

    Layout.alignment: Qt.AlignVCenter
    border.color: showErrorMessage ? ColorsService.m3Colors.m3Error : Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.55)
    border.width: 1
    color: GlobalStates.drawerColors
    implicitHeight: Math.max(76, rowLayout.implicitHeight + Appearance.padding.normal * 2)
    implicitWidth: rowLayout.implicitWidth + Appearance.padding.large * 2
    radius: Appearance.rounding.large

    Elevation {
        anchors.fill: parent
        level: 2
        radius: parent.radius
    }

    RowLayout {
        id: rowLayout

        anchors.centerIn: parent
        opacity: 0
        spacing: Appearance.spacing.normal

        ClippingWrapperRectangle {
            color: ColorsService.m3Colors.m3PrimaryContainer
            implicitHeight: 44
            implicitWidth: 44
            radius: Appearance.rounding.full

            Item {
                implicitHeight: 44
                implicitWidth: 44

                Icon {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnPrimaryContainer
                    font.pixelSize: Appearance.fonts.size.extraLarge
                    themedIcon: IconMap.person
                    visible: avatar.status !== Image.Ready
                }

                Image {
                    id: avatar

                    anchors.fill: parent
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    source: Qt.resolvedUrl(`${Paths.home}/.face`)
                    visible: status === Image.Ready
                }
            }
        }

        Icon {
            id: lockIcon

            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large * 1.4
            themedIcon: IconMap.lock
            transformOrigin: Item.Bottom

            SequentialAnimation {
                id: shakeAnim

                running: bottomWrapperRect.showErrorMessage

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: 18
                }

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: -18
                }

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: 12
                }

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: -12
                }

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: 6
                }

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: -6
                }

                NAnim {
                    duration: 100
                    easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
                    property: "rotation"
                    target: lockIcon
                    to: 0
                }

                ScriptAction {
                    script: lockIcon.color = ColorsService.m3Colors.m3Red
                }
            }
        }

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3ErrorContainer
            implicitHeight: errorLabel.implicitHeight + 6
            implicitWidth: errorLabel.implicitWidth + Appearance.padding.normal * 2
            radius: Appearance.rounding.full
            visible: bottomWrapperRect.showErrorMessage

            StyledText {
                id: errorLabel

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnErrorContainer
                font.bold: true
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Incorrect password")
            }
        }

        StyledRect {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3TertiaryContainer
            implicitHeight: capsLabel.implicitHeight + 6
            implicitWidth: capsLabel.implicitWidth + Appearance.padding.normal * 2
            radius: Appearance.rounding.full
            visible: KeylockService.capsLock && !bottomWrapperRect.showErrorMessage

            StyledText {
                id: capsLabel

                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnTertiaryContainer
                font.bold: true
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("CAPS")
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            font.weight: Font.Medium
            text: bottomWrapperRect.unlockInProgress ? qsTr("Unlocking…") : qsTr("Type password to unlock")
            visible: !bottomWrapperRect.showErrorMessage && !KeylockService.capsLock
        }
    }
}
