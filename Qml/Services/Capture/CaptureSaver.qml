import QtQuick
import Quickshell
import Quickshell.Io

import "captureUtils.js" as Utils

Scope {
    id: root

    property string activeCopyPath: ""
    property string activeCopyText: ""
    property var    activeEncodeJob: null
    property var    copyQueue: []
    property var    copyTextQueue: []
    property var    encodeQueue: []
    property bool   hasFfmpeg: true
    property string screenshotDir

    signal          copied
    signal          failed(string reason)
    signal          saved(string path)

    function        compositeAndSave(slices, canvasWidth, canvasHeight, action, customOutputPath, onCompletedCallback) {
        if (!slices || slices.length === 0 || canvasWidth <= 0 || canvasHeight <= 0) {
            if (onCompletedCallback)
                onCompletedCallback("");
            else
                failed(qsTr("No screens captured."));
            return;
        }

        const outputPath      = customOutputPath || Utils.screenshotPath(screenshotDir);
        const outputDirectory = parentDirectory(outputPath);
        const slicePaths      = slices.map(entry => entry.path);
        const filterGraph     = Utils.buildFfmpegCompositeFilter(slices);
        const canvasSource    = `color=c=black:s=${Math.max(1, Math.round(canvasWidth))}x${Math.max(1, Math.round(canvasHeight))}:r=1:d=1`;
        const inputArgs       = slicePaths.map((_, index) => `-i "\${${index + 5}}"`).join(" ");
        const cleanupArgs     = slicePaths.map((_, index) => `"\${${index + 5}}"`).join(" ");
        const script          = `mkdir -p "$1" && ffmpeg -loglevel error -y -f lavfi -i "$3" ${inputArgs} -filter_complex "$4" -map "[out]" -frames:v 1 -compression_level 3 "$2"; status=$?; rm -f ${cleanupArgs}; exit $status`;

        enqueueEncodeJob({
            action: action || "save+copy",
            callback: onCompletedCallback || null,
            command: ["sh", "-c", script, "sh", outputDirectory, outputPath, canvasSource, filterGraph].concat(slicePaths),
            outputPath: outputPath
        });
    }

    function        copyFile(path, removeAfter) {
        if (!path)
            return;
        copyQueue.push({
            path: path,
            removeAfter: Boolean(removeAfter)
        });
        startNextCopy();
    }

    function        copyText(text) {
        if (!text || text.length === 0)
            return;
        copyTextQueue.push(text);
        startNextCopyText();
    }

    function        enqueueEncodeJob(job) {
        encodeQueue.push(job);
        startNextEncode();
    }

    function        parentDirectory(filePath) {
        const slash = filePath.lastIndexOf("/");
        return slash > 0 ? filePath.substring(0, slash) : "/";
    }

    function        saveResult(result, action) {
        if (!result || !result.saveToFile) {
            failed(qsTr("Invalid grab result"));
            return;
        }

        const resolvedAction = action || "save+copy";
        const outputPath     = Utils.screenshotPath(screenshotDir);

        if (hasFfmpeg) {
            // Uncompressed BMP writes to /tmp in ~1-3ms so the GUI thread never stalls
            // on synchronous zlib PNG compression; ffmpeg encodes PNG off-thread.
            const temporaryBmpPath = Utils.tempCapturePath("bmp");
            if (result.saveToFile(temporaryBmpPath)) {
                const outputDirectory = parentDirectory(outputPath);
                const script          = 'mkdir -p "$1" && ffmpeg -loglevel error -y -i "$2" -compression_level 3 "$3"; status=$?; rm -f "$2"; exit $status';
                enqueueEncodeJob({
                    action: resolvedAction,
                    callback: null,
                    command: ["sh", "-c", script, "sh", outputDirectory, temporaryBmpPath, outputPath],
                    outputPath: outputPath
                });
                return;
            }
        }

        if (!result.saveToFile(outputPath)) {
            failed(qsTr("Failed to save screenshot to %1").arg(outputPath));
            return;
        }

        if (resolvedAction === "save" || resolvedAction === "save+copy")
            saved(outputPath);

        if (resolvedAction === "copy" || resolvedAction === "save+copy")
            copyFile(outputPath);
    }

    function        startNextCopy() {
        if (wlCopy.running || copyQueue.length === 0)
            return;
        const entry    = copyQueue.shift();
        activeCopyPath = entry.path;
        const script   = entry.removeAfter ? 'wl-copy --type image/png < "$1"; status=$?; rm -f "$1"; exit $status' : 'wl-copy --type image/png < "$1"';
        wlCopy.command = ["sh", "-c", script, "sh", activeCopyPath];
        wlCopy.running = true;
    }

    function        startNextCopyText() {
        if (wlCopyText.running || copyTextQueue.length === 0)
            return;
        activeCopyText          = copyTextQueue.shift();
        wlCopyText.stdinEnabled = true;
        wlCopyText.running      = true;
    }

    function        startNextEncode() {
        if (encodeProcess.running || encodeQueue.length === 0)
            return;
        activeEncodeJob       = encodeQueue.shift();
        encodeProcess.command = activeEncodeJob.command;
        encodeProcess.running = true;
    }

    Component.onCompleted: {
        if (root.screenshotDir)
            Quickshell.execDetached({
                command: ["mkdir", "-p", root.screenshotDir]
            });
        ffmpegProbe.running = true;
    }

    Process {
        id: ffmpegProbe

        command: ["sh", "-c", "command -v ffmpeg >/dev/null 2>&1"]
        running: false

        // qmllint disable
        onExited: (code, status) => {
            // qmllint enable
            root.hasFfmpeg = code === 0;
        }
    }

    Process {
        id: encodeProcess

        running: false

        // qmllint disable
        onExited: (code, status) => {
            // qmllint enable
            const job            = root.activeEncodeJob;
            root.activeEncodeJob = null;
            if (job) {
                if (code === 0) {
                    if (job.callback) {
                        job.callback("file://" + job.outputPath);
                    } else {
                        if (job.action === "save" || job.action === "save+copy")
                            root.saved(job.outputPath);
                        if (job.action === "copy" || job.action === "save+copy")
                            root.copyFile(job.outputPath);
                    }
                } else {
                    if (job.callback)
                        job.callback("");
                    else
                        root.failed(qsTr("Failed to encode screenshot to %1").arg(job.outputPath));
                }
            }
            root.startNextEncode();
        }
    }

    Process {
        id: wlCopy

        running: false

        // qmllint disable
        onExited: (code, status) => {
            // qmllint enable
            root.activeCopyPath = "";
            if (code === 0)
                root.copied();
            else
                root.failed(qsTr("wl-copy exited with code %1").arg(code));
            root.startNextCopy();
        }
    }

    Process {
        id: wlCopyText

        command: ["wl-copy", "--type", "text/plain;charset=utf-8"]
        running: false
        stdinEnabled: false
        onStarted: {
            write(root.activeCopyText);
            stdinEnabled = false;
        }

        // qmllint disable
        onExited: (code, status) => {
            // qmllint enable
            root.activeCopyText = "";
            if (code === 0)
                root.copied();
            else
                root.failed(qsTr("wl-copy exited with code %1").arg(code));
            root.startNextCopyText();
        }
    }
}
