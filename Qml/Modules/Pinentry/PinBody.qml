pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Input
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Services
import qs.Services.Theme

ColumnLayout {
    id: root

    readonly property real  qualityFillFraction: Math.max(0.0, Math.min(1.0, Math.abs(PinentryService.qualityScore) / 100.0))
    readonly property color qualityIndicatorColor: {
        if (PinentryService.qualityScore < 0)
            return ColorsService.m3Colors.m3Error;
        if (PinentryService.qualityScore < 50)
            return ColorsService.m3Colors.m3Tertiary;
        return ColorsService.m3Colors.m3Primary;
    }

    signal                  cancelRequested

    function                clearFields(): void {
        primaryPassphraseField.text         = "";
        repeatPassphraseField.text          = "";
        primaryPassphraseField.passwordMode = true;
        repeatPassphraseField.passwordMode  = true;
    }

    function                focusPrimaryInput(): void {
        primaryPassphraseField.forceActiveFocus();
    }

    function                submit(): void {
        const primaryValue = primaryPassphraseField.text;
        const repeatValue  = repeatPassphraseField.text;

        if (PinentryService.submitPassphrase(primaryValue, repeatValue)) {
            root.clearFields();
            return;
        }

        repeatPassphraseField.text = "";
        repeatPassphraseField.forceActiveFocus();
    }

    spacing: Appearance.spacing.small

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.medium
            font.weight: Font.Medium
            text: PinentryService.promptLabel
            textFormat: Text.PlainText
        }

        ExtendedFloatingButton {
            id: generateButton

            color: "transparent"
            compact: true
            outlined: true
            paddingLeft: 10
            paddingRight: 10
            text: PinentryService.generateButtonText
            textColor: ColorsService.m3Colors.m3Primary
            visible: PinentryService.generateActionEnabled
            onClicked: PinentryService.requestGeneratedPassphrase()

            Tooltip {
                anchorItem: generateButton
                enabled: PinentryService.generateTooltipText !== ""
                text: PinentryService.generateTooltipText
            }
        }
    }

    StyledTextInput {
        id: primaryPassphraseField

        Layout.fillWidth: true
        Layout.preferredHeight: 40
        autoFocus: false
        passwordMode: true
        placeholderText: qsTr("Enter passphrase")
        onAccepted: {
            if (PinentryService.repeatEnabled)
                repeatPassphraseField.forceActiveFocus();
            else
                root.submit();
        }
        onKeyPressed: event => {
            if (event.key === Qt.Key_Escape && !event.accepted) {
                event.accepted = true;
                root.cancelRequested();
            }
        }
        onTextChanged: PinentryService.notifyPassphraseEdited(text)
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small / 2
        visible: PinentryService.qualityBarEnabled

        RowLayout {
            Layout.fillWidth: true

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Passphrase quality")
                textFormat: Text.PlainText
            }

            StyledText {
                color: root.qualityIndicatorColor
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                text: `${Math.abs(PinentryService.qualityScore)}%`
                textFormat: Text.PlainText
            }
        }

        StyledRect {
            id: qualityBarTrack

            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3SurfaceContainerHighest
            implicitHeight: 6
            radius: Appearance.rounding.full

            StyledRect {

                anchors {
                    bottom: parent.bottom
                    left: parent.left
                    top: parent.top
                }

                color: root.qualityIndicatorColor
                radius: Appearance.rounding.full
                width: Math.max(0, Math.round(parent.width * root.qualityFillFraction))
                Behavior on width {
                    NAnim {
                        duration: Appearance.animations.durations.small
                    }
                }
            }

            Tooltip {
                anchorItem: qualityBarTrack
                enabled: PinentryService.qualityTooltipText !== ""
                text: PinentryService.qualityTooltipText
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.Medium
        text: PinentryService.repeatPromptLabel
        textFormat: Text.PlainText
        visible: PinentryService.repeatEnabled
    }

    StyledTextInput {
        id: repeatPassphraseField

        Layout.fillWidth: true
        Layout.preferredHeight: 40
        autoFocus: false
        passwordMode: true
        placeholderText: qsTr("Repeat passphrase")
        visible: PinentryService.repeatEnabled
        onAccepted: root.submit()
        onKeyPressed: event => {
            if (event.key === Qt.Key_Escape && !event.accepted) {
                event.accepted = true;
                root.cancelRequested();
            }
        }
        onTextChanged: PinentryService.notifyActivity()
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3Error
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.Medium
        maximumLineCount: 4
        text: PinentryService.displayedErrorText
        textFormat: Text.PlainText
        visible: PinentryService.displayedErrorText !== ""
        wrapMode: Text.Wrap
    }

    Connections {

        function onGeneratedPassphraseArrived(passphrase: string): void {
            primaryPassphraseField.text         = passphrase;
            primaryPassphraseField.passwordMode = false;
            if (PinentryService.repeatEnabled) {
                repeatPassphraseField.text         = passphrase;
                repeatPassphraseField.passwordMode = false;
            }
            primaryPassphraseField.forceActiveFocus();
        }

        target: PinentryService
    }
}
