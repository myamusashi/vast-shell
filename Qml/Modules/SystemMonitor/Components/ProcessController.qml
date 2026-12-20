pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Vast.SystemUsage

import qs.Services.SystemMonitor

Scope {
    id: root

    readonly property int                  currentScopeIndex: ProcessTableMetrics.scopeIndex(processModel.searchScope)
    readonly property string               emptyStateText: processModel.searchQuery.trim() !== "" ? qsTr("No processes match \"%1\"").arg(processModel.searchQuery.trim()) : qsTr("Loading processes...")
    readonly property FeedbackState        feedback: FeedbackState {}
    readonly property ProcessModel         model: processModel
    readonly property PendingActionState   pending: PendingActionState {}
    readonly property string               searchPlaceholder: ProcessTableMetrics.searchPlaceholder(processModel.searchScope)
    readonly property SelectedProcessState selected: SelectedProcessState {}
    readonly property string               summarySubtitle: qsTr("%1 shown · %2 total · %3 running · %4 threads").arg(processModel.count).arg(processModel.totalProcessCount).arg(processModel.runningProcessCount).arg(processModel.totalThreadCount)

    function                               cancelAction(): void {
        root.pending.open = false;
    }

    function                               clearSelection(): void {
        processModel.clearSelection();
    }

    function                               confirmAction(): void {
        root.pending.open = false;
        if (root.pending.forceKill)
            processModel.killProcess(root.pending.processIdentifier);
        else
            processModel.terminateProcess(root.pending.processIdentifier);
    }

    function                               dismissFeedback(): void {
        feedbackDismissTimer.stop();
        root.feedback.message = "";
    }

    function                               refresh(): void {
        processModel.refresh();
    }

    function                               requestAction(processIdentifier: int, processName: string, processUser: string, processCommand: string, forceKill: bool): void {
        root.pending.processIdentifier = processIdentifier;
        root.pending.processName       = processName;
        root.pending.processUser       = processUser;
        root.pending.processCommand    = processCommand;
        root.pending.forceKill         = forceKill;
        root.pending.open              = true;
    }

    function                               selectScopeIndex(index: int): void {
        if (index >= 0 && index < ProcessTableMetrics.searchScopes.length)
            processModel.searchScope = ProcessTableMetrics.searchScopes[index].scope;
    }

    function                               togglePaused(): void {
        processModel.paused = !processModel.paused;
    }

    function                               toggleSelection(processIdentifier: int): void {
        processModel.selectedPid = processModel.selectedPid === processIdentifier ? 0 : processIdentifier;
    }

    ProcessModel {
        id: processModel

        running: true
        onProcessActionFinished: (pid, action, success, errorMessage) => {
            root.feedback.isError = !success;
            root.feedback.message = ProcessTableMetrics.actionFeedbackText(pid, action, root.pending.processName, success, errorMessage);
            feedbackDismissTimer.restart();
        }
    }

    Timer {
        id: feedbackDismissTimer

        interval: 5000
        onTriggered: root.feedback.message = ""
    }

    component FeedbackState: QtObject {
        readonly property bool visible: message !== ""

        property bool          isError: false
        property string        message: ""
    }
    component PendingActionState: QtObject {
        readonly property string body: ProcessTableMetrics.confirmationBody(processName, processIdentifier, processUser, processCommand, forceKill)
        readonly property string confirmText: ProcessTableMetrics.confirmationConfirmText(forceKill)
        readonly property string title: ProcessTableMetrics.confirmationTitle(forceKill)

        property bool            forceKill: false
        property bool            open: false
        property string          processCommand: ""
        property int             processIdentifier: 0
        property string          processName: ""
        property string          processUser: ""
    }
    component SelectedProcessState: QtObject {
        readonly property bool   active: processModel.hasSelectedProcess
        readonly property string command: String(processModel.selectedProcess.command ?? "")
        readonly property string cpu: String(processModel.selectedProcess.cpuFormatted ?? "0.0%")
        readonly property string memory: String(processModel.selectedProcess.memoryFormatted ?? "0.0 MB")
        readonly property string name: String(processModel.selectedProcess.programName ?? "")
        readonly property int    processIdentifier: processModel.selectedPid
        readonly property string state: String(processModel.selectedProcess.processState ?? "")
        readonly property string summaryLine: qsTr("PID %1 · %2 · %3 · %4 thr · CPU %5 · Mem %6 · Time+ %7").arg(processIdentifier).arg(user).arg(state).arg(threads).arg(cpu).arg(memory).arg(timePlus)
        readonly property int    threads: Number(processModel.selectedProcess.threads ?? 0)
        readonly property string timePlus: String(processModel.selectedProcess.timePlus ?? "00:00.00")
        readonly property string user: String(processModel.selectedProcess.user ?? "")
    }
}
