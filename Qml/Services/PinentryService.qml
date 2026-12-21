pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Vast.Pinentry

import qs.Core.States
import qs.Core.Utils

Singleton {
    id: root

    readonly property bool   active: PinentryManager.active
    readonly property string alternateButtonText: PinentryManager.notOkLabel
    readonly property string cancelButtonText: PinentryManager.cancelLabel !== "" ? PinentryManager.cancelLabel : qsTr("Cancel")
    readonly property string confirmButtonText: PinentryManager.okLabel !== "" ? PinentryManager.okLabel : qsTr("OK")
    readonly property string descriptionText: PinentryManager.description
    readonly property string displayedErrorText: root.localErrorText !== "" ? root.localErrorText : PinentryManager.errorText
    readonly property bool   generateActionEnabled: PinentryManager.genpinLabel !== ""
    readonly property string generateButtonText: PinentryManager.genpinLabel
    readonly property string generateTooltipText: PinentryManager.genpinTooltip
    readonly property bool   hasPendingPrompt: PinentryManager.hasPendingPrompt
    readonly property var    headerIcon: {
        if (PinentryManager.source === "ssh")
            return IconMap.terminal;
        if (PinentryManager.mode === "pin")
            return IconMap.key;
        return IconMap.lock;
    }
    readonly property string headingTitle: {
        if (PinentryManager.title !== "")
            return PinentryManager.title;
        if (PinentryManager.source === "ssh")
            return qsTr("SSH Authentication");
        if (PinentryManager.mode === "confirm")
            return qsTr("Confirmation Required");
        if (PinentryManager.mode === "message")
            return qsTr("GPG Notice");
        return qsTr("GPG Passphrase Required");
    }
    readonly property string promptLabel: PinentryManager.promptLabel !== "" ? PinentryManager.promptLabel : qsTr("Passphrase")
    readonly property string promptMode: PinentryManager.mode
    readonly property string promptSource: PinentryManager.source
    readonly property bool   qualityBarEnabled: PinentryManager.qualityBarEnabled
    readonly property int    qualityScore: PinentryManager.qualityScore
    readonly property string qualityTooltipText: PinentryManager.qualityTooltip
    readonly property bool   repeatEnabled: PinentryManager.repeatPrompt !== ""
    readonly property string repeatErrorText: PinentryManager.repeatError !== "" ? PinentryManager.repeatError : qsTr("Passphrases do not match")
    readonly property string repeatPromptLabel: PinentryManager.repeatPrompt
    readonly property string requestIdentifier: PinentryManager.requestId
    readonly property bool   showAlternateButton: root.promptMode === "confirm" && !PinentryManager.oneButton && root.alternateButtonText !== ""
    readonly property bool   showCancelButton: root.promptMode === "pin" || (root.promptMode === "confirm" && !PinentryManager.oneButton)
    readonly property bool   showConfirmButton: root.promptMode !== "notice"
    readonly property string sourceBadgeText: PinentryManager.source === "ssh" ? qsTr("SSH") : qsTr("GPG")
    readonly property int    timeoutMilliseconds: PinentryManager.timeoutMs

    property int             activityRevision: 0
    property string          localErrorText: ""
    property string          pendingQualitySample: ""

    signal                   generatedPassphraseArrived(string passphrase)

    function                 cancel(): void {
        root.clearTransientState();
        PinentryManager.cancel();
    }

    function                 clearTransientState(): void {
        qualityDebounceTimer.stop();
        root.pendingQualitySample = "";
        root.localErrorText       = "";
    }

    function                 confirmAlternate(): void {
        root.clearTransientState();
        PinentryManager.confirmNotOk();
    }

    function                 confirmPrimary(): void {
        root.clearTransientState();
        PinentryManager.confirmOk();
    }

    function                 notifyActivity(): void {
        PinentryManager.touchActivity();
    }

    function                 notifyPassphraseEdited(passphrase: string): void {
        if (root.localErrorText !== "")
            root.localErrorText = "";

        PinentryManager.touchActivity();

        if (!root.qualityBarEnabled)
            return;

        root.pendingQualitySample = passphrase;
        qualityDebounceTimer.restart();
    }

    function                 requestGeneratedPassphrase(): void {
        PinentryManager.touchActivity();
        PinentryManager.requestGeneratePin();
    }

    function                 submitPassphrase(passphrase: string, repeatPassphrase: string): bool {
        if (root.repeatEnabled && passphrase !== repeatPassphrase) {
            root.localErrorText = root.repeatErrorText;
            PinentryManager.touchActivity();
            return false;
        }

        root.clearTransientState();
        PinentryManager.submitPin(passphrase, root.repeatEnabled);
        return true;
    }

    Component.onCompleted: {
        PinentryManager.setScreenLocked(GlobalStates.isLockscreenOpen);
    }

    Connections {

        function onIsLockscreenOpenChanged(): void {
            PinentryManager.setScreenLocked(GlobalStates.isLockscreenOpen);
        }

        target: GlobalStates
    }

    Connections {

        function onActivityTouched(): void {
            root.activityRevision = root.activityRevision + 1;
        }

        function onGeneratedPinReceived(pin: string): void {
            root.localErrorText = "";
            root.generatedPassphraseArrived(pin);
        }

        function onPromptClosed(): void {
            root.clearTransientState();
        }

        function onPromptOpened(): void {
            root.clearTransientState();
            root.activityRevision = root.activityRevision + 1;
        }

        target: PinentryManager
    }

    Timer {
        id: qualityDebounceTimer

        interval: 150
        repeat: false
        onTriggered: {
            const sample              = root.pendingQualitySample;
            root.pendingQualitySample = "";
            if (root.qualityBarEnabled)
                PinentryManager.requestQuality(sample);
        }
    }
}
