pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Greeter
import qs.Services.Theme

Item {
    id: root

    required property GreeterColors greeterColors
    required property int           screenHeight
    required property int           screenWidth
    required property real          uiScale

    readonly property int           availableWidth: Math.max(1, screenWidth - scaled(Appearance.margin.large * 2))
    readonly property int           buttonHeight: Math.max(32, Math.round(cardWidth * 0.115))
    readonly property int           cardWidth: Math.min(availableWidth, Math.round(Math.min(screenWidth, screenHeight) * 0.34))

    property string                 actionIcon: "power_settings_new"
    property string                 bodyText: ""
    property string                 cancelText: qsTr("Cancel")
    property string                 confirmText: qsTr("Confirm")
    property bool                   destructive: false
    property bool                   open: false
    property string                 title: ""

    signal                          accepted
    signal                          rejected

    function                        scaled(value) {
        return Math.max(1, Math.round(value * uiScale));
    }

    anchors.fill: parent
    focus: open
    opacity: open ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.small
            easing.bezierCurve: Appearance.animations.curves.emphasized
        }
    }
    Keys.onEscapePressed: event => {
        if (root.open) {
            root.rejected();
            event.accepted = true;
        }
    }
    onOpenChanged: {
        if (open)
            Qt.callLater(() => confirmButton.forceActiveFocus());
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ColorsService.m3Colors.m3Scrim, 0.5)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.rejected()
    }

    Item {
        id: dialogContainer

        anchors.centerIn: parent
        implicitHeight: dialogContent.implicitHeight + root.scaled(Appearance.padding.large) * 2
        implicitWidth: root.cardWidth
        scale: root.open ? 1.0 : 0.94
        transformOrigin: Item.Center
        Behavior on scale {
            NAnim {
                duration: Appearance.animations.durations.expressiveFastSpatial
                easing.bezierCurve: Appearance.animations.curves.expressiveFastSpatial
            }
        }

        Elevation {
            anchors.fill: parent
            level: 5
            radius: root.scaled(Appearance.rounding.large)
        }

        StyledRect {
            anchors.fill: parent
            border.color: root.greeterColors.cardBorder
            border.width: 1
            color: root.greeterColors.cardBackground
            radius: root.scaled(Appearance.rounding.large)
        }

        // Absorb clicks inside the dialog card so they do not dismiss it.
        MouseArea {
            anchors.fill: parent
            z: -1
        }

        ColumnLayout {
            id: dialogContent

            anchors.margins: root.scaled(Appearance.padding.large)
            spacing: root.scaled(Appearance.spacing.normal)

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.scaled(Appearance.spacing.small)

                StyledRect {
                    color: root.destructive ? ColorsService.m3Colors.m3ErrorContainer : ColorsService.m3Colors.m3PrimaryContainer
                    implicitHeight: root.scaled(36)
                    implicitWidth: root.scaled(36)
                    radius: Appearance.rounding.full

                    Icon {
                        anchors.centerIn: parent
                        color: root.destructive ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnPrimaryContainer
                        font.pixelSize: root.scaled(Appearance.fonts.size.large * 1.15)
                        icon: root.actionIcon
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: root.scaled(Appearance.fonts.size.larger)
                    font.weight: Font.DemiBold
                    text: root.title
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.5)
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: root.scaled(Appearance.fonts.size.normal)
                text: root.bodyText
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                Layout.topMargin: root.scaled(Appearance.margin.small)
                spacing: root.scaled(Appearance.spacing.small)

                ExtendedFloatingButton {
                    id: cancelButton

                    activeFocusOnTab: true
                    backgroundRadius: Math.round(root.buttonHeight * 0.38)
                    color: ColorsService.m3Colors.m3SurfaceContainerHighest
                    implicitHeight: root.buttonHeight
                    paddingBottom: Math.round(root.buttonHeight * 0.18)
                    paddingLeft: Math.round(root.buttonHeight * 0.48)
                    paddingRight: Math.round(root.buttonHeight * 0.48)
                    paddingTop: Math.round(root.buttonHeight * 0.18)
                    text: root.cancelText
                    textColor: ColorsService.m3Colors.m3OnSurface
                    textSize: Math.max(12, Math.round(root.buttonHeight * 0.35))
                    KeyNavigation.right: confirmButton
                    KeyNavigation.tab: confirmButton
                    Keys.onEscapePressed: event => {
                        root.rejected();
                        event.accepted = true;
                    }
                    onClicked: root.rejected()
                }

                ExtendedFloatingButton {
                    id: confirmButton

                    activeFocusOnTab: true
                    backgroundRadius: Math.round(root.buttonHeight * 0.38)
                    color: root.destructive ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary
                    implicitHeight: root.buttonHeight
                    paddingBottom: Math.round(root.buttonHeight * 0.18)
                    paddingLeft: Math.round(root.buttonHeight * 0.48)
                    paddingRight: Math.round(root.buttonHeight * 0.48)
                    paddingTop: Math.round(root.buttonHeight * 0.18)
                    rippleColor: root.destructive ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnPrimary
                    text: root.confirmText
                    textColor: root.destructive ? ColorsService.m3Colors.m3OnError : ColorsService.m3Colors.m3OnPrimary
                    textSize: Math.max(12, Math.round(root.buttonHeight * 0.35))
                    KeyNavigation.backtab: cancelButton
                    KeyNavigation.left: cancelButton
                    KeyNavigation.tab: cancelButton
                    Keys.onEscapePressed: event => {
                        root.rejected();
                        event.accepted = true;
                    }
                    onClicked: root.accepted()
                }
            }
        }
    }
}
