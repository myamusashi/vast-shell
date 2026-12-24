pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

import qs.Core.Configs
import qs.Services

Singleton {
    id: root

    readonly property list<string> activeAppNames: root.uniqueNames(root.privacyNodes, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          activeSections: {
        const sections = [];
        if (root.cameraEntries.length > 0)
            sections.push({
                key: "camera",
                kind: "camera",
                entries: root.cameraEntries
            });
        if (root.screenshareEntries.length > 0)
            sections.push({
                key: "screenshare",
                kind: "screenshare",
                entries: root.screenshareEntries
            });
        if (root.audioInEntries.length > 0)
            sections.push({
                key: "audioIn",
                kind: "audioIn",
                entries: root.audioInEntries
            });
        if (root.audioOutEntries.length > 0)
            sections.push({
                key: "audioOut",
                kind: "audioOut",
                entries: root.audioOutEntries
            });
        return sections;
    }
    readonly property list<PwNode> audioIn: root.audioInLinkGroups.map(pwlg => pwlg.target)
    readonly property list<string> audioInAppNames: root.uniqueNames(root.audioIn, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          audioInEntries: root.entriesForLinkGroups("audioIn", root.audioInLinkGroups, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          audioInLinkGroups: Pipewire.linkGroups.values.filter(pwlg => pwlg && pwlg.source && pwlg.target && (pwlg.source.type & PwNodeType.AudioSource) === PwNodeType.AudioSource && (pwlg.target.type & PwNodeType.AudioInStream) === PwNodeType.AudioInStream)
    readonly property list<PwNode> audioOut: root.audioOutLinkGroups.map(pwlg => pwlg.source)
    readonly property list<string> audioOutAppNames: root.uniqueNames(root.audioOut, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          audioOutEntries: root.entriesForLinkGroups("audioOut", root.audioOutLinkGroups, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          audioOutLinkGroups: Pipewire.linkGroups.values.filter(pwlg => pwlg && pwlg.source && pwlg.target && (pwlg.source.type & PwNodeType.AudioOutStream) === PwNodeType.AudioOutStream && (pwlg.target.type & PwNodeType.AudioSink) === PwNodeType.AudioSink)
    readonly property int          autoDismissMs: 3000
    readonly property list<PwNode> camera: root.cameraLinkGroups.map(pwlg => pwlg.target)
    readonly property list<string> cameraAppNames: root.uniqueNames(root.camera, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          cameraEntries: root.entriesForLinkGroups("camera", root.cameraLinkGroups, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          cameraLinkGroups: root.videoLinkGroups.filter(pwlg => root.isCameraSource(pwlg.source))
    readonly property list<string> kindOrder: ["camera", "screenshare", "audioIn", "audioOut"]
    readonly property int          notifyDelayMs: 400
    readonly property bool         privacyActive: root.privacyNodes.length > 0
    readonly property list<PwNode> privacyNodes: root.camera.concat(root.screenshare, root.audioIn, root.audioOut)
    readonly property list<PwNode> screenshare: root.screenshareLinkGroups.map(pwlg => pwlg.target)
    readonly property list<string> screenshareAppNames: root.uniqueNames(root.screenshare, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          screenshareEntries: root.entriesForLinkGroups("screenshare", root.screenshareLinkGroups, Configs.privacy.blockPrivacyListNodesName)
    readonly property var          screenshareLinkGroups: root.videoLinkGroups.filter(pwlg => !root.isCameraSource(pwlg.source))
    readonly property int          totalActiveStreams: root.cameraEntries.length + root.screenshareEntries.length + root.audioInEntries.length + root.audioOutEntries.length
    readonly property list<PwNode> trackedNodes: {
        const seen   = [];
        const groups = root.videoLinkGroups.concat(root.audioInLinkGroups, root.audioOutLinkGroups);
        for (let i = 0; i < groups.length; i++) {
            const group = groups[i];
            if (group.source && !seen.includes(group.source))
                seen.push(group.source);
            if (group.target && !seen.includes(group.target))
                seen.push(group.target);
        }
        return seen;
    }
    readonly property var          videoLinkGroups: Pipewire.linkGroups.values.filter(pwlg => pwlg && pwlg.source && pwlg.target && (pwlg.source.type & PwNodeType.VideoSource) === PwNodeType.VideoSource)

    property Component             audioInContent: null
    property string                audioInKey: ""
    property int                   audioInRequestId: -1
    property Component             audioOutContent: null
    property string                audioOutKey: ""
    property int                   audioOutRequestId: -1
    property Component             cameraContent: null
    property string                cameraKey: ""
    property int                   cameraRequestId: -1
    property var                   pendingKinds: []
    property Component             screenshareContent: null
    property string                screenshareKey: ""
    property int                   screenshareRequestId: -1

    function                       blockedNameList(blocked) {
        return Object.values(blocked ?? {});
    }

    function                       contentFor(kind) {
        return root[kind + "Content"];
    }

    function                       deviceDisplayName(node: PwNode): string {
        if (!node)
            return "";
        const props = node.properties ?? {};
        const raw   = node.description || node.nickname || props["node.description"] || props["device.description"] || node.name || "";
        return String(raw).trim();
    }

    function                       discardAll() {
        notifyTimer.stop();
        root.pendingKinds = [];
        for (const kind of root.kindOrder) {
            const id = root.requestIdFor(kind);
            if (id >= 0) {
                DynamicIslandService.dismiss(id);
                root.setRequestId(kind, -1);
            }
        }
    }

    function                       discardKind(kind) {
        const id          = root.requestIdFor(kind);
        root.pendingKinds = root.pendingKinds.filter(k => k !== kind);
        if (id < 0)
            return;
        DynamicIslandService.dismiss(id);
        root.setRequestId(kind, -1);
    }

    function                       entriesForLinkGroups(kind: string, linkGroups: var, blocked: var): var {
        const blockedNames = root.blockedNameList(blocked);
        const byNodeId     = {};
        const entries      = [];
        const groups       = linkGroups ?? [];

        for (let i = 0; i < groups.length; i++) {
            const group = groups[i];
            if (!group)
                continue;

            const appNode    = kind === "audioOut" ? group.source : group.target;
            const deviceNode = kind === "audioOut" ? group.target : group.source;
            if (root.isNodeBlocked(appNode, blockedNames))
                continue;

            const appName    = root.resolveAppName(appNode);
            const deviceName = root.deviceDisplayName(deviceNode);
            const nodeKey    = `${kind}:${appNode.id}`;

            if (byNodeId[nodeKey]) {
                if (deviceName !== "" && !byNodeId[nodeKey].deviceNames.includes(deviceName))
                    byNodeId[nodeKey].deviceNames.push(deviceName);
                continue;
            }

            const props       = appNode.properties ?? {};
            const rawMedia    = String(props["media.name"] ?? "").trim();
            const mediaName   = rawMedia !== "" && rawMedia.toLowerCase() !== appName.toLowerCase() ? rawMedia : "";
            const record      = {
                key: nodeKey,
                kind: kind,
                node: appNode,
                appName: appName,
                mediaName: mediaName,
                deviceNames: deviceName !== "" ? [deviceName] : []
            };
            byNodeId[nodeKey] = record;
            entries.push(record);
        }

        return entries.map(record => ({
                    key: record.key,
                    kind: record.kind,
                    node: record.node,
                    appName: record.appName,
                    mediaName: record.mediaName,
                    deviceName: record.deviceNames.join(", ")
                }));
    }

    function                       fingerprint(nodes) {
        return nodes.map(pw => (pw ? pw.id + ":" + pw.name : "?")).sort().join("|");
    }

    // One show() per pending kind in fixed order. DynamicIslandService queues
    // finite requests behind a finite current, so simultaneous fires queue.

    function                       flushPending() {
        const pending     = root.pendingKinds;
        root.pendingKinds = [];

        for (const kind of root.kindOrder)
            if (pending.includes(kind))
                root.showKindNow(kind);
    }

    // Only fires when the effective node set for the kind really changed.
    // A cleared kind dismisses its own request instead of notifying.

    function                       handleKindChanged(kind) {
        const key = root.fingerprint(root.nodesFor(kind));
        if (key === root.lastKeyFor(kind))
            return;
        root.setLastKey(kind, key);
        if (root.nodesFor(kind).length === 0) {
            root.discardKind(kind);
            return;
        }
        root.scheduleNotification(kind);
    }

    function                       isCameraSource(node: PwNode): bool {
        if (!node)
            return false;
        const props = node.properties ?? {};
        const role  = String(props["media.role"] ?? "").toLowerCase();
        if (role === "camera")
            return true;
        if (role === "screen")
            return false;
        const api = String(props["device.api"] ?? "").toLowerCase();
        if (api === "v4l2" || api === "libcamera")
            return true;
        if (props["api.v4l2.path"] || props["api.libcamera.location"])
            return true;
        const name = String(node.name ?? "").toLowerCase();
        if (name.startsWith("v4l2_input.") || name.startsWith("libcamera_input."))
            return true;
        if (name.includes("xdg-desktop-portal") || name.includes("xdph"))
            return false;
        const desc = String(node.description ?? "").toLowerCase();
        return (desc.includes("camera") || desc.includes("webcam")) && !desc.includes("screen");
    }

    function                       isNodeBlocked(node: PwNode, blockedNames: var): bool {
        if (!node)
            return true;
        if (blockedNames.includes(node.name))
            return true;
        const appName = root.resolveAppName(node);
        return appName === "" || blockedNames.includes(appName);
    }

    function                       isRequestLive(id) {
        return id >= 0 && (root.isRequestVisible(id) || root.isRequestQueued(id));
    }

    function                       isRequestQueued(id) {
        id = Number(id);
        return DynamicIslandService.queue.some(entry => entry.id === id);
    }

    function                       isRequestVisible(id) {
        id = Number(id);
        if (DynamicIslandService.current !== null && DynamicIslandService.current.id === id)
            return true;
        return DynamicIslandService.overlay !== null && DynamicIslandService.overlay.id === id;
    }

    function                       lastKeyFor(kind) {
        return root[kind + "Key"];
    }

    // "kind" is one of kindOrder ("screenshare" / "audioIn" / "audioOut"),
    // which is also the prefix used by each kind's Content/RequestId/Key
    // properties above.

    function                       nodesFor(kind) {
        return root[kind];
    }

    function                       refreshKeys() {
        for (const kind of root.kindOrder)
            root.setLastKey(kind, root.fingerprint(root.nodesFor(kind)));
    }

    function                       requestIdFor(kind) {
        return root[kind + "RequestId"];
    }

    function                       resolveAppName(node: PwNode): string {
        if (!node)
            return "";
        const props = node.properties ?? {};
        const raw   = props["application.name"] || props["application.id"] || node.name || "";
        return String(raw).trim();
    }

    function                       scheduleActiveKinds() {
        for (const kind of root.kindOrder)
            root.scheduleNotification(kind);
    }

    function                       scheduleNotification(kind) {
        if (root.contentFor(kind) === null || !root.privacyActive)
            return;
        if (root.nodesFor(kind).length === 0)
            return;
        if (!root.pendingKinds.includes(kind))
            root.pendingKinds = root.pendingKinds.concat([kind]);
        notifyTimer.restart();
    }

    function                       setLastKey(kind, key) {
        root[kind + "Key"] = key;
    }

    function                       setRequestId(kind, id) {
        root[kind + "RequestId"] = id;
    }

    function                       showKindNow(kind) {
        const content = root.contentFor(kind);
        if (content === null || root.nodesFor(kind).length === 0)
            return;

        const id = root.requestIdFor(kind);
        if (id >= 0) {
            if (root.isRequestQueued(id))
                return;
            if (root.isRequestVisible(id)) {
                DynamicIslandService.dismiss(id);
                root.setRequestId(kind, -1);
            } else {
                root.syncRequest(kind);
                if (root.requestIdFor(kind) >= 0)
                    return;
            }
        }
        root.setRequestId(kind, DynamicIslandService.show(content, root.autoDismissMs));
    }

    function                       syncAllRequests() {
        for (const kind of root.kindOrder)
            root.syncRequest(kind);
    }

    function                       syncRequest(kind) {
        const id = root.requestIdFor(kind);
        if (id >= 0 && !root.isRequestLive(id))
            root.setRequestId(kind, -1);
    }

    function                       uniqueNames(nodes, blocked) {
        const blockedNames = root.blockedNameList(blocked);
        const names        = nodes.filter(pw => !root.isNodeBlocked(pw, blockedNames)).map(pw => root.resolveAppName(pw));
        return [...new Set(names)].filter(name => name !== "" && !blockedNames.includes(name));
    }

    Component.onCompleted: {
        root.refreshKeys();
        root.scheduleActiveKinds();
    }
    onAudioInChanged: root.handleKindChanged("audioIn")
    onAudioInContentChanged: root.scheduleActiveKinds()
    onAudioOutChanged: root.handleKindChanged("audioOut")
    onAudioOutContentChanged: root.scheduleActiveKinds()
    onCameraChanged: root.handleKindChanged("camera")
    onCameraContentChanged: root.scheduleActiveKinds()

    // NOTE: no onXxxAppNamesChanged handlers on purpose. Any unrelated link
    // change re-evaluates every derived list, so those signals fire with
    // identical contents. handleKindChanged() above is the single guarded
    // entry point: fingerprint() already includes node names.
    onPrivacyActiveChanged: {
        if (!root.privacyActive)
            root.discardAll();
    }
    onScreenshareChanged: root.handleKindChanged("screenshare")
    onScreenshareContentChanged: root.scheduleActiveKinds()

    Timer {
        id: notifyTimer

        interval: root.notifyDelayMs
        repeat: false
        onTriggered: root.flushPending()
    }

    Connections {

        function onCurrentChanged() {
            root.syncAllRequests();
        }

        function onOverlayChanged() {
            root.syncAllRequests();
        }

        function onQueueChanged() {
            root.syncAllRequests();
        }

        target: DynamicIslandService
    }

    PwObjectTracker {
        objects: root.trackedNodes
    }
}
