pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Button
import qs.Components.Base
import qs.Core.Configs
import qs.Greeter
import qs.Components.Input
import qs.Services.Theme

Item {
    id: root

    required property Auth          auth
    required property GreeterColors greeterColors
    required property bool          islandExpanded
    required property int           screenHeight
    required property int           screenWidth
    required property real          uiScale

    readonly property string        accountsAvatarSource: auth.currentUser !== "" ? `file:///var/lib/AccountsService/icons/${auth.currentUser}` : ""
    readonly property int           availableWidth: Math.max(1, screenWidth - scaled(Appearance.margin.large * 2))
    readonly property string        faceAvatarSource: auth.currentUser !== "" ? `file:///home/${auth.currentUser}/.face` : ""
    readonly property bool          hasAvatar: accountsAvatar.status === Image.Ready || faceAvatar.status === Image.Ready
    readonly property string        initials: auth.currentUser.length > 0 ? auth.currentUser.charAt(0).toUpperCase() : "?"
    readonly property int           inputHeight: Math.max(32, Math.round(implicitWidth * 0.13))
    readonly property int           loginButtonHeight: Math.max(34, Math.round(implicitWidth * 0.12))
    readonly property int           sessionButtonHeight: Math.max(30, Math.round(implicitWidth * 0.105))
    readonly property int           userButtonHeight: Math.max(28, Math.round(implicitWidth * 0.09))

    signal                          collapseIslandRequested

    function                        focusPasswordInput() {
        passwordInput.forceActiveFocus();
    }

    function                        scaled(value) {
        return Math.max(1, Math.round(value * uiScale));
    }

    implicitHeight: contentColumn.implicitHeight + scaled(Appearance.padding.large) * 2
    implicitWidth: Math.min(availableWidth, Math.round(Math.min(screenWidth, screenHeight) * 0.35))
    transformOrigin: Item.Center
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
    transform: Translate {
        id: shakeTranslate

        x: 0
    }

    Elevation {
        anchors.fill: parent
        level: 4
        radius: root.scaled(Appearance.rounding.large)
    }

    StyledRect {
        id: cardSurface

        anchors.fill: parent
        border.color: root.greeterColors.cardBorder
        border.width: 1
        color: root.greeterColors.cardBackground
        radius: root.scaled(Appearance.rounding.large)
    }

    MouseArea {
        anchors.fill: parent
        propagateComposedEvents: true
        z: -1
        onClicked: root.focusPasswordInput()
    }

    ColumnLayout {
        id: contentColumn

        anchors.margins: root.scaled(Appearance.padding.large)
        spacing: root.scaled(Appearance.spacing.normal)

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitHeight: Math.round(root.implicitWidth * 0.23)
            implicitWidth: Math.round(root.implicitWidth * 0.23)

            StyledRect {
                anchors.fill: parent
                border.color: Qt.alpha(ColorsService.m3Colors.m3Primary, 0.5)
                border.width: 2
                color: ColorsService.m3Colors.m3PrimaryContainer
                radius: Appearance.rounding.full
            }

            StyledText {
                anchors.centerIn: parent
                color: ColorsService.m3Colors.m3OnPrimaryContainer
                font.pixelSize: root.scaled(Appearance.fonts.size.extraLarge * 1.25)
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                text: root.initials
                visible: !root.hasAvatar
            }

            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: 2
                color: "transparent"
                radius: Appearance.rounding.full
                visible: root.hasAvatar

                Image {
                    id: faceAvatar

                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: root.faceAvatarSource
                    visible: status === Image.Ready && accountsAvatar.status !== Image.Ready
                }

                Image {
                    id: accountsAvatar

                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    source: root.accountsAvatarSource
                    visible: status === Image.Ready
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: root.scaled(Appearance.fonts.size.extraLarge * 0.85)
            font.weight: Font.DemiBold
            text: root.auth.currentUser
        }

        StyledRect {
            id: statusBanner

            Layout.fillWidth: true
            color: root.auth.messageIsError ? root.greeterColors.errorBackground : root.greeterColors.infoBackground
            implicitHeight: statusText.implicitHeight + root.scaled(Appearance.padding.small) * 2
            radius: root.scaled(Appearance.rounding.normal)
            visible: root.auth.statusMessage !== ""

            StyledText {
                id: statusText

                color: root.auth.messageIsError ? root.greeterColors.errorText : root.greeterColors.infoText
                font.pixelSize: root.scaled(Appearance.fonts.size.small)
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                text: root.auth.statusMessage
                wrapMode: Text.WordWrap

                anchors {
                    left: parent.left
                    leftMargin: root.scaled(Appearance.padding.normal)
                    right: parent.right
                    rightMargin: root.scaled(Appearance.padding.normal)
                    verticalCenter: parent.verticalCenter
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            Layout.preferredHeight: root.inputHeight
            border.color: passwordInput.isFocused ? ColorsService.m3Colors.m3Primary : root.greeterColors.inputBorder
            border.width: passwordInput.isFocused ? 2 : 1
            color: root.greeterColors.inputBackground
            radius: Math.round(height / 2)

            StyledTextInput {
                id: passwordInput

                anchors.fill: parent
                autoFocus: true
                pam: root.auth
                passwordMode: true
                placeholderText: root.auth.echoResponse ? qsTr("Response") : qsTr("Password")
                Component.onCompleted: passwordMode = !root.auth.echoResponse
                onKeyPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        if (root.islandExpanded) {
                            root.collapseIslandRequested();
                        } else if (root.auth.currentText.length > 0) {
                            root.auth.currentText = "";
                        } else {
                            root.auth.cancelAuth();
                        }
                        event.accepted = true;
                        return;
                    }

                    if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Left) {
                        root.auth.cycleSession(-1);
                        event.accepted = true;
                        return;
                    }

                    if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Right) {
                        root.auth.cycleSession(1);
                        event.accepted = true;
                        return;
                    }

                    if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                        root.auth.cycleUser(event.key === Qt.Key_Backtab ? -1 : 1);
                        event.accepted = true;
                    }
                }
            }
        }

        SplitButton {
            id: sessionField

            Layout.fillWidth: true
            Layout.preferredHeight: root.sessionButtonHeight
            currentIndex: root.auth.selectedSessionIndex
            fillWidth: true
            icon.name: "window"
            icon.size: Math.max(14, Math.round(root.sessionButtonHeight * 0.44))
            leadingFillsWidth: true
            menuIcon.size: Math.max(14, Math.round(root.sessionButtonHeight * 0.44))
            model: root.auth.sessions
            text: root.auth.selectedSessionIndex >= 0 ? root.auth.sessions.get(root.auth.selectedSessionIndex)?.display ?? qsTr("Session") : qsTr("Session")
            textRole: "display"
            textSize: Math.max(11, Math.round(root.sessionButtonHeight * 0.35))
            visible: !root.auth.unlockInProgress
            onMenuItemActivated: index => {
                root.auth.selectSession(index);
                passwordInput.forceActiveFocus();
            }
        }

        ExtendedFloatingButton {
            id: loginButton

            Layout.fillWidth: true
            Layout.preferredHeight: root.loginButtonHeight
            backgroundRadius: Math.round(root.loginButtonHeight * 0.36)
            color: ColorsService.m3Colors.m3Primary
            enabled: !root.auth.unlockInProgress
            icon.color: ColorsService.m3Colors.m3OnPrimary
            icon.name: root.auth.unlockInProgress ? "progress_activity" : "login"
            icon.size: Math.max(15, Math.round(root.loginButtonHeight * 0.42))
            paddingBottom: Math.round(root.loginButtonHeight * 0.18)
            paddingLeft: Math.round(root.loginButtonHeight * 0.36)
            paddingRight: Math.round(root.loginButtonHeight * 0.48)
            paddingTop: Math.round(root.loginButtonHeight * 0.18)
            rippleColor: ColorsService.m3Colors.m3OnPrimary
            spacing: Math.round(root.loginButtonHeight * 0.18)
            text: root.auth.unlockInProgress ? qsTr("Signing in…") : qsTr("Sign in")
            textColor: ColorsService.m3Colors.m3OnPrimary
            textSize: Math.max(12, Math.round(root.loginButtonHeight * 0.33))
            onClicked: root.auth.tryUnlock()
        }

        Flow {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: contentColumn.width
            Layout.topMargin: root.scaled(Appearance.margin.small)
            spacing: root.scaled(Appearance.spacing.small)
            visible: root.auth.users.length > 1

            Repeater {
                model: root.auth.users
                delegate: ExtendedFloatingButton {
                    required property string modelData

                    readonly property bool   isCurrent: modelData === root.auth.currentUser

                    backgroundRadius: Math.round(root.userButtonHeight * 0.42)
                    color: isCurrent ? ColorsService.m3Colors.m3SecondaryContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
                    icon.color: isCurrent ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
                    icon.name: "account_circle"
                    icon.size: Math.max(13, Math.round(root.userButtonHeight * 0.45))
                    implicitHeight: root.userButtonHeight
                    paddingBottom: Math.round(root.userButtonHeight * 0.16)
                    paddingLeft: Math.round(root.userButtonHeight * 0.35)
                    paddingRight: Math.round(root.userButtonHeight * 0.42)
                    paddingTop: Math.round(root.userButtonHeight * 0.16)
                    spacing: Math.round(root.userButtonHeight * 0.18)
                    text: modelData
                    textColor: isCurrent ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
                    textSize: Math.max(11, Math.round(root.userButtonHeight * 0.36))
                    onClicked: {
                        root.auth.switchUser(modelData);
                        passwordInput.forceActiveFocus();
                    }
                }
            }
        }
    }

    Connections {

        function onEchoResponseChanged() {
            passwordInput.passwordMode = !root.auth.echoResponse;
        }

        function onShowFailureChanged() {
            if (root.auth.showFailure)
                shakeAnimation.restart();
        }

        target: root.auth
    }

    SequentialAnimation {
        id: shakeAnimation

        loops: 1

        NAnim {
            duration: 60
            property: "x"
            target: shakeTranslate
            to: 12
        }

        NAnim {
            duration: 60
            property: "x"
            target: shakeTranslate
            to: -12
        }

        NAnim {
            duration: 60
            property: "x"
            target: shakeTranslate
            to: 8
        }

        NAnim {
            duration: 60
            property: "x"
            target: shakeTranslate
            to: -8
        }

        NAnim {
            duration: 60
            property: "x"
            target: shakeTranslate
            to: 4
        }

        NAnim {
            duration: 60
            property: "x"
            target: shakeTranslate
            to: 0
        }
    }
}
