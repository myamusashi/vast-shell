pragma ComponentBehavior: Bound

import QtQuick
import M3Shapes

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services.Theme
import qs.Core.Utils

Item {
    id: root

    readonly property real  contentScale: height > 0 ? Math.max(0.6, Math.min(1.6, height / 44)) : 1.0
    readonly property int   dotStep: Math.max(12, Math.round(24 * contentScale))
    readonly property bool  hasSelection: textInputField.selectionStart !== textInputField.selectionEnd
    readonly property bool  hasText: textInputField.text.length > 0
    readonly property alias isFocused: textInputField.activeFocus
    readonly property bool  isUnlocked: root.pam ? root.pam.isUnlock : false
    readonly property bool  selectedAll: textInputField.selectionStart === 0 && textInputField.selectionEnd === textInputField.text.length && textInputField.text.length > 0
    readonly property int   selectionEnd: textInputField.selectionEnd
    readonly property int   selectionStart: textInputField.selectionStart
    readonly property var   shapeList: [MaterialShape.Clover4Leaf, MaterialShape.Arrow, MaterialShape.Pill, MaterialShape.SoftBurst, MaterialShape.Diamond, MaterialShape.ClamShell, MaterialShape.Pentagon]
    readonly property bool  showFailure: root.pam ? root.pam.showFailure : false
    readonly property bool  unlockInProgress: root.pam ? root.pam.unlockInProgress : false

    property bool           autoFocus: true
    property real           failureShakeOffset: 0
    property int            fontSize: Math.max(10, Math.round(Appearance.fonts.size.large * contentScale))
    property int            horizontalMargin: Math.max(8, Math.round(Appearance.margin.large * contentScale))
    property bool           keyboardFocusable: true
    property var            pam: null
    property bool           passwordMode: false
    property string         placeholderText: ""
    property alias          text: textInputField.text
    property alias          toggleButtonVisible: visibilityToggleButton.visible
    property int            toggleIconSize: Math.max(14, Math.round(Appearance.fonts.size.large * 1.5 * contentScale))

    signal                  accepted
    signal                  editingFinished
    signal                  keyPressed(var event)

    function                forceActiveFocus() {
        textInputField.forceActiveFocus();
    }

    function                requestKeyboardFocus() {
        textInputField.forceActiveFocus();
    }

    implicitHeight: 44
    implicitWidth: 240
    onShowFailureChanged: {
        if (showFailure)
            failureShakeAnim.restart();
    }

    SequentialAnimation {
        id: failureShakeAnim

        NumberAnimation {
            duration: 45
            easing.type: Easing.OutQuad
            property: "failureShakeOffset"
            target: root
            to: -5
        }

        NumberAnimation {
            duration: 60
            easing.type: Easing.InOutQuad
            property: "failureShakeOffset"
            target: root
            to: 5
        }

        NumberAnimation {
            duration: 50
            easing.type: Easing.InOutQuad
            property: "failureShakeOffset"
            target: root
            to: -2.5
        }

        SpatialAnim {
            property: "failureShakeOffset"
            speed: SpatialAnim.Fast
            target: root
            to: 0
        }
    }

    TextInput {
        id: textInputField

        clip: true
        echoMode: TextInput.Password
        enabled: !root.unlockInProgress
        height: 0
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        passwordMaskDelay: 0
        text: (root.pam && root.pam.isUnlock) ? root.pam.currentText : ""
        width: 0
        Component.onCompleted: {
            if (root.autoFocus)
                forceActiveFocus();
        }
        Keys.onEscapePressed: event => {
            root.keyPressed(event);
            if (event.accepted)
                return;

            if (root.hasSelection) {
                textInputField.cursorPosition = textInputField.selectionEnd;
                textInputField.deselect();
                event.accepted = true;
            }
        }
        Keys.onPressed: event => {
            // Let consumers (e.g. the clipboard vim keybinds) intercept and
            // accept the key before it becomes text input.
            root.keyPressed(event);
            if (event.accepted)
                return;

            if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
                textInputField.selectAll();
                event.accepted = true;
            }
        }
        Keys.onReturnPressed: event => {
            if (root.pam && text.length > 0)
                root.pam.tryUnlock();
            root.accepted();
            event.accepted = true;
        }
        onTextChanged: {
            if (root.pam)
                root.pam.currentText = text;

            const len = text.length;
            while (dotsListModel.count < len)
                dotsListModel.append({});
            if (dotsListModel.count > len)
                dotsListModel.remove(len, dotsListModel.count - len);
        }
    }

    Connections {

        function onCurrentTextChanged() {
            if (textInputField.text !== root.pam.currentText)
                textInputField.text = root.pam.currentText;
        }

        enabled: root.pam !== null
        target: root.pam
    }

    ListModel {
        id: dotsListModel
    }

    Rectangle {
        id: background

        anchors.fill: parent
        color: ColorsService.m3Colors.m3SurfaceVariant
        opacity: 0.4
        radius: height / 2
        x: root.failureShakeOffset
    }

    FocusRing {
        active: root.isFocused || root.showFailure
        focusColor: root.showFailure ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary
        inset: true
        radius: root.height * 0.5
        thickness: 2
    }

    Loader {
        active: !root.hasText
        sourceComponent: placeHolderComponent

        anchors {
            left: parent.left
            leftMargin: root.horizontalMargin
            right: parent.right
            rightMargin: visibilityToggleButton.width + Math.max(6, Math.round(Appearance.margin.normal * root.contentScale)) + root.horizontalMargin
            verticalCenter: parent.verticalCenter
        }
    }

    Component {
        id: placeHolderComponent

        StyledText {
            color: root.showFailure ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: root.fontSize
            text: root.placeholderText !== "" ? root.placeholderText : (root.pam ? (root.showFailure ? qsTr("Password invalid") : qsTr("Enter password")) : "")
        }
    }

    Loader {
        id: passwordModeLoader

        active: root.passwordMode
        anchors.fill: parent
        sourceComponent: passwordModeComponent
    }

    Component {
        id: passwordModeComponent

        PasswordInput {
            contentScale: root.contentScale
            dotsModel: dotsListModel
            hasSelection: root.hasSelection
            horizontalMargin: root.horizontalMargin
            isFocused: root.isFocused
            isUnlocked: root.isUnlocked
            passwordInput: textInputField
            selectionEnd: root.selectionEnd
            selectionStart: root.selectionStart
            toggleButton: visibilityToggleButton
            unlockInProgress: root.unlockInProgress
        }
    }

    Loader {
        id: visibleModeLoader

        active: !root.passwordMode && (root.hasText || root.isFocused)
        anchors.fill: parent
        sourceComponent: visibleModeComponent
    }

    Component {
        id: visibleModeComponent

        VisibleInput {
            contentScale: root.contentScale
            fontSize: root.fontSize
            hasSelection: root.hasSelection
            horizontalMargin: root.horizontalMargin
            isFocused: root.isFocused
            passwordInput: textInputField
            selectionEnd: root.selectionEnd
            selectionStart: root.selectionStart
            toggleButton: visibilityToggleButton
            unlockInProgress: root.unlockInProgress
        }
    }

    Item {
        id: visibilityToggleButton

        implicitHeight: Math.max(20, Math.round(32 * root.contentScale))
        implicitWidth: Math.max(20, Math.round(32 * root.contentScale))
        z: 1

        anchors {
            right: parent.right
            rightMargin: Math.max(6, Math.round(Appearance.margin.normal * root.contentScale))
            verticalCenter: parent.verticalCenter
        }

        StateLayer {
            anchors.fill: parent
            color: root.passwordMode ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3Secondary
            layerEnabled: root.toggleButtonVisible
            layerHovered: toggleHover.hovered
            layerPressed: toggleTap.pressed
            radius: Appearance.rounding.full
        }

        RippleEffect {
            id: toggleRipple

            anchors.fill: parent
            color: root.passwordMode ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3Secondary
            radius: Appearance.rounding.full
            visible: root.toggleButtonVisible
        }

        Icon {
            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3Primary
            font.pixelSize: root.toggleIconSize
            opacity: root.passwordMode ? 1.0 : 0.0
            rotation: root.passwordMode ? 0 : -25
            scale: root.passwordMode ? 1.0 : 0.5
            themedIcon: IconMap.visibilityOff
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on rotation {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on scale {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
        }

        Icon {
            anchors.centerIn: parent
            color: ColorsService.m3Colors.m3Secondary
            font.pixelSize: root.toggleIconSize
            opacity: root.passwordMode ? 0.0 : 1.0
            rotation: root.passwordMode ? 25 : 0
            scale: root.passwordMode ? 0.5 : 1.0
            themedIcon: IconMap.visibility
            Behavior on opacity {
                EffectsAnim {
                    speed: EffectsAnim.Fast
                }
            }
            Behavior on rotation {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
            Behavior on scale {
                SpatialAnim {
                    speed: SpatialAnim.Fast
                }
            }
        }

        HoverHandler {
            id: toggleHover

            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: toggleTap

            enabled: root.toggleButtonVisible
            onCanceled: toggleRipple.cancel()
            onPressedChanged: {
                if (pressed)
                    toggleRipple.press(point.pressPosition.x, point.pressPosition.y);
                else
                    toggleRipple.release();
            }
            onTapped: {
                root.passwordMode = !root.passwordMode;
                textInputField.forceActiveFocus();
            }
        }

        Tooltip {
            anchorItem: visibilityToggleButton
            enabled: root.toggleButtonVisible
            text: root.passwordMode ? qsTr("Show password") : qsTr("Hide password")
        }
    }

    MouseArea {
        anchors.fill: parent
        propagateComposedEvents: true
        z: 0
        onClicked: textInputField.forceActiveFocus()
    }
}
