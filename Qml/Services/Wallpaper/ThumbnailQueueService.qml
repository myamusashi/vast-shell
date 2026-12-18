pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property bool busy: currentJob !== null

    property var           currentJob: null
    property var           queue: []

    signal                 thumbnailReady(string videoPath, string thumbnailPath)

    function               finish(videoPath, thumbnailPath, callbacks) {
        thumbnailReady(videoPath, thumbnailPath);
        if (callbacks) {
            for (let i = 0; i < callbacks.length; i++) {
                if (callbacks[i])
                    callbacks[i](videoPath, thumbnailPath);
            }
        }
        currentJob = null;
        startNext();
    }

    function               generate(videoPath, thumbnailPath, callback) {
        if (!videoPath || !thumbnailPath)
            return;
        if (currentJob && currentJob.videoPath === videoPath && currentJob.thumbnailPath === thumbnailPath) {
            if (callback)
                currentJob.callbacks.push(callback);
            return;
        }
        const existing = queue.find(job => job.videoPath === videoPath && job.thumbnailPath === thumbnailPath);
        if (existing) {
            if (callback)
                existing.callbacks.push(callback);
            return;
        }
        queue.push({
            videoPath: videoPath,
            thumbnailPath: thumbnailPath,
            callbacks: callback ? [callback] : []
        });
        startNext();
    }

    function               pathFor(videoPath, outputDirectory) {
        const fileName = String(videoPath).split("/").pop();
        const dot      = fileName.lastIndexOf(".");
        return `${outputDirectory}/${dot > 0 ? fileName.substring(0, dot) : fileName}.png`;
    }

    function               startNext() {
        if (currentJob || queue.length === 0)
            return;
        if (probeProcess.running || extractProcess.running) {
            // Wait a tick for the previous QProcess handle to finish reaping.
            Qt.callLater(root.startNext);
            return;
        }
        currentJob                  = queue.shift();
        probeProcess.videoPath      = currentJob.videoPath;
        probeProcess.thumbnailPath  = currentJob.thumbnailPath;
        probeProcess.callbacks      = currentJob.callbacks;
        probeProcess.exitCode       = -1;
        probeProcess.exited         = false;
        probeProcess.probeOutput    = "";
        probeProcess.streamFinished = false;
        probeProcess.running        = true;
    }

    Process {
        id: probeProcess

        property var    callbacks: []
        property int    exitCode: -1
        property bool   exited: false
        property string probeOutput: ""
        property bool   streamFinished: false
        property string thumbnailPath: ""
        property string videoPath: ""

        function        maybeAdvance() {
            if (!exited || !streamFinished)
                return;
            if (exitCode !== 0) {
                root.finish(probeProcess.videoPath, "", probeProcess.callbacks);
                return;
            }
            const duration                 = parseFloat(probeOutput.trim());
            const timestamp                = isNaN(duration) ? 0 : duration / 2.0;
            const hours                    = Math.floor(timestamp / 3600);
            const minutes                  = Math.floor((timestamp % 3600) / 60);
            const seconds                  = Math.floor(timestamp % 60);
            const seek                     = String(hours).padStart(2, "0") + ":" + String(minutes).padStart(2, "0") + ":" + String(seconds).padStart(2, "0");
            const outputDirectory          = probeProcess.thumbnailPath.substring(0, probeProcess.thumbnailPath.lastIndexOf("/"));
            extractProcess.seek            = seek;
            extractProcess.videoPath       = probeProcess.videoPath;
            extractProcess.thumbnailPath   = probeProcess.thumbnailPath;
            extractProcess.outputDirectory = outputDirectory;
            extractProcess.callbacks       = probeProcess.callbacks;
            extractProcess.running         = true;
        }

        command: ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=noprint_wrappers=1:nokey=1", videoPath]
        stdout: StdioCollector {
            onStreamFinished: {
                probeProcess.probeOutput    = text;
                probeProcess.streamFinished = true;
                probeProcess.maybeAdvance();
            }
        }
        onExited: function (exitCode) { // qmllint disable signal-handler-parameters
            probeProcess.exitCode = exitCode;
            probeProcess.exited   = true;
            probeProcess.maybeAdvance();
        }
    }

    Process {
        id: extractProcess

        property var    callbacks: []
        property string outputDirectory: ""
        property string seek: ""
        property string thumbnailPath: ""
        property string videoPath: ""

        command: ["sh", "-c", "mkdir -p \"$1\" && exec ffmpeg -ss \"$2\" -i \"$3\" -vframes 1 -q:v 2 -vf scale=1024:-1 \"$4\" -y -v error", "sh", outputDirectory, seek, videoPath, thumbnailPath]
        onExited: function (exitCode) { // qmllint disable signal-handler-parameters
            root.finish(extractProcess.videoPath, exitCode === 0 ? extractProcess.thumbnailPath : "", extractProcess.callbacks);
        }
    }
}
