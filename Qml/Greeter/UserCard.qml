pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Components.Button
import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services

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

    signal                          collapseIslandRequested

    function                        focusPasswordInput() {
        passwordInput.forceActiveFocus();
    }

    function                        scaled(value) {
        return Math.max(1, Math.round(value * uiScale));
    }

    implicitHeight: contentColumn.implicitHeight + scaled(Appearance.padding.large) * 2
    implicitWidth: Math.min(availableWidth, Math.round(Math.min(screenWidth, screenHeight) * 0.36))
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
                border.color: Qt.alpha(Colours.m3Colors.m3Primary, 0.5)
                border.width: 2
                color: Colours.m3Colors.m3PrimaryContainer
                radius: Appearance.rounding.full
            }

            StyledText {
                anchors.centerIn: parent
                color: Colours.m3Colors.m3OnPrimaryContainer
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
            color: Colours.m3Colors.m3OnSurface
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
            Layout.preferredHeight: Math.max(38, root.scaled(50))
            border.color: passwordInput.isFocused ? Colours.m3Colors.m3Primary : root.greeterColors.inputBorder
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

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: root.scaled(Appearance.spacing.small)
            visible: KeylockState.capsLock || KeylockState.numLock

            StyledRect {
                color: root.greeterColors.warningBackground
                implicitHeight: capsWarningRow.implicitHeight + root.scaled(6)
                implicitWidth: capsWarningRow.implicitWidth + root.scaled(Appearance.padding.normal) * 2
                radius: Appearance.rounding.full
                visible: KeylockState.capsLock

                RowLayout {
                    id: capsWarningRow

                    anchors.centerIn: parent
                    spacing: root.scaled(Appearance.spacing.smaller * 0.6)

                    Icon {
                        color: root.greeterColors.warningText
                        font.pixelSize: root.scaled(Appearance.fonts.size.small)
                        icon: "keyboard_capslock"
                    }

                    StyledText {
                        color: root.greeterColors.warningText
                        font.pixelSize: root.scaled(Appearance.fonts.size.small)
                        font.weight: Font.Medium
                        text: qsTr("Caps Lock is on")
                    }
                }
            }

            StyledRect {
                color: Colours.m3Colors.m3SecondaryContainer
                implicitHeight: numLockText.implicitHeight + root.scaled(6)
                implicitWidth: numLockText.implicitWidth + root.scaled(Appearance.padding.normal) * 2
                radius: Appearance.rounding.full
                visible: KeylockState.numLock

                StyledText {
                    id: numLockText

                    anchors.centerIn: parent
                    color: Colours.m3Colors.m3OnSecondaryContainer
                    font.pixelSize: root.scaled(Appearance.fonts.size.small)
                    font.weight: Font.Medium
                    text: qsTr("Num Lock")
                }
            }
        }

        SplitButton {
            id: sessionField

            Layout.fillWidth: true
            Layout.preferredHeight: root.scaled(40)
            currentIndex: root.auth.selectedSessionIndex
            fillWidth: true
            icon.name: "window"
            icon.size: root.scaled(Appearance.fonts.size.large)
            leadingFillsWidth: true
            model: root.auth.sessions
            text: root.auth.selectedSessionIndex >= 0 ? root.auth.sessions.get(root.auth.selectedSessionIndex)?.display ?? qsTr("Session") : qsTr("Session")
            textRole: "display"
            textSize: root.scaled(Appearance.fonts.size.normal)
            visible: !root.auth.unlockInProgress
            onMenuItemActivated: index => {
                root.auth.selectSession(index);
                passwordInput.forceActiveFocus();
            }
        }

        ExtendedFloatingButton {
            id: loginButton

            Layout.fillWidth: true
            Layout.preferredHeight: root.scaled(46)
            color: Colours.m3Colors.m3Primary
            enabled: !root.auth.unlockInProgress
            icon.color: Colours.m3Colors.m3OnPrimary
            icon.name: root.auth.unlockInProgress ? "progress_activity" : "login"
            icon.size: root.scaled(Appearance.fonts.size.large * 1.1)
            paddingBottom: root.scaled(8)
            paddingTop: root.scaled(8)
            rippleColor: Colours.m3Colors.m3OnPrimary
            text: root.auth.unlockInProgress ? qsTr("Signing in…") : qsTr("Sign in")
            textColor: Colours.m3Colors.m3OnPrimary
            textSize: root.scaled(Appearance.fonts.size.normal)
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

                    color: isCurrent ? Colours.m3Colors.m3SecondaryContainer : Colours.m3Colors.m3SurfaceContainerHighest
                    icon.color: isCurrent ? Colours.m3Colors.m3OnSecondaryContainer : Colours.m3Colors.m3OnSurfaceVariant
                    icon.name: "account_circle"
                    icon.size: root.scaled(Appearance.fonts.size.normal)
                    implicitHeight: root.scaled(34)
                    paddingBottom: root.scaled(6)
                    paddingLeft: root.scaled(12)
                    paddingRight: root.scaled(14)
                    paddingTop: root.scaled(6)
                    spacing: root.scaled(6)
                    text: modelData
                    textColor: isCurrent ? Colours.m3Colors.m3OnSecondaryContainer : Colours.m3Colors.m3OnSurfaceVariant
                    textSize: root.scaled(Appearance.fonts.size.small)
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
