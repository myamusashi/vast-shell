pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Vast.Color

import qs.Core.Configs
import qs.Core.Utils
import qs.Greeter
import qs.Services.Theme
import qs.Services.Wallpaper

Singleton {
    id: root

    property int    colorGenerationSequence: 0
    property alias  greeterConfig: adapter
    property string lastRegenTarget: ""
    property var    pendingOperation: null
    property bool   skipNextEtcSync: false
    property int    thumbnailVersion: 0

    function        beginOperation(operation) {
        pendingOperation = operation;
        if (operation.colorSourcePath && operation.colorSourcePath !== "") {
            colorGenerationSequence++;
            colorGenerator.source = "file://" + operation.colorSourcePath + "?v=" + colorGenerationSequence;
            return;
        }
        runInstallProcess(operation, "");
    }

    function        cleanLocalPath(path) {
        if (!path || typeof path !== "string")
            return "";
        return path.startsWith("file://") ? decodeURIComponent(path.slice(7)) : path;
    }

    function        extensionOf(path) {
        const clean = cleanLocalPath(path);
        if (clean === "")
            return "";
        const basename = clean.split("/").pop();
        if (!basename)
            return "";
        const parts = basename.split(".");
        return parts.length > 1 ? parts.pop().toLowerCase() : "";
    }

    function        regenerateVideoThumbnail() {
        const videoPath = greeterConfig.videoWallpaper;
        if (!greeterConfig.useVideoWallpaper || videoPath === "" || lastRegenTarget === videoPath)
            return;
        lastRegenTarget = videoPath;
        ThumbnailQueueService.generate(videoPath, thumbnailCachePathFor(videoPath), (path, thumbnailPath) => {
            if (thumbnailPath === "")
                root.lastRegenTarget = "";
            root.thumbnailVersion++;
        });
    }

    function        runInstallProcess(operation, colorsJson) {
        const command = [Paths.projectRoot + "/Assets/shell/pkexec.sh", Paths.projectRoot + "/Assets/shell/greeter-sync.sh"];
        if (operation.sourcePath && operation.targetPath)
            command.push("--wallpaper", operation.sourcePath, operation.targetPath);
        command.push("--config-json", JSON.stringify(operation.nextConfig, null, 2));
        if (colorsJson && colorsJson !== "")
            command.push("--colors-json", colorsJson);

        installProcess.command = command;
        installProcess.running = true;
    }

    function        setUseVideoWallpaper(useVideo) {
        const nextUseVideo = Boolean(useVideo);
        if (greeterConfig.useVideoWallpaper === nextUseVideo)
            return;

        const nextConfig = {
            staticWallpaper: greeterConfig.staticWallpaper,
            useVideoWallpaper: nextUseVideo,
            videoWallpaper: greeterConfig.videoWallpaper
        };

        if (nextUseVideo) {
            const videoPath     = greeterConfig.videoWallpaper;
            const thumbnailPath = thumbnailCachePathFor(videoPath);
            ThumbnailQueueService.generate(videoPath, thumbnailPath, (sourceVideo, generatedThumbnail) => {
                if (generatedThumbnail !== "")
                    root.thumbnailVersion++;
                root.beginOperation({
                    type: "mode",
                    sourcePath: "",
                    targetPath: "",
                    colorSourcePath: generatedThumbnail,
                    nextConfig: nextConfig
                });
            });
            return;
        }

        beginOperation({
            type: "mode",
            sourcePath: "",
            targetPath: "",
            colorSourcePath: greeterConfig.staticWallpaper,
            nextConfig: nextConfig
        });
    }

    function        thumbnailCachePathFor(path) {
        return GreeterWallpaper.thumbnailFor(path);
    }

    function        uploadStatic(path) {
        const cleanPath = cleanLocalPath(path);
        const extension = extensionOf(cleanPath);
        if (extension === "") {
            console.warn("[GreeterConfig] upload static: invalid path", path);
            return;
        }
        const targetPath = "/etc/vast-shell/wallpaper." + extension;
        beginOperation({
            type: "static",
            sourcePath: cleanPath,
            targetPath: targetPath,
            colorSourcePath: !greeterConfig.useVideoWallpaper ? cleanPath : "",
            nextConfig: {
                staticWallpaper: targetPath,
                useVideoWallpaper: greeterConfig.useVideoWallpaper,
                videoWallpaper: greeterConfig.videoWallpaper
            }
        });
    }

    function        uploadVideo(path) {
        const cleanPath = cleanLocalPath(path);
        const extension = extensionOf(cleanPath);
        if (extension === "") {
            console.warn("[GreeterConfig] upload video: invalid path", path);
            return;
        }
        const targetPath    = "/etc/vast-shell/wallpaper." + extension;
        const thumbnailPath = thumbnailCachePathFor(targetPath);
        const nextConfig    = {
            staticWallpaper: greeterConfig.staticWallpaper,
            useVideoWallpaper: greeterConfig.useVideoWallpaper,
            videoWallpaper: targetPath
        };

        ThumbnailQueueService.generate(cleanPath, thumbnailPath, (sourceVideo, generatedThumbnail) => {
            if (generatedThumbnail !== "")
                root.thumbnailVersion++;
            root.beginOperation({
                type: "video",
                sourcePath: cleanPath,
                targetPath: targetPath,
                colorSourcePath: root.greeterConfig.useVideoWallpaper ? generatedThumbnail : "",
                nextConfig: nextConfig
            });
        });
    }

    Component.onCompleted: {
        regenerateVideoThumbnail();
    }

    ColorMaterial {
        id: colorGenerator

        colorMode: ColorsService.modeEnum(ColorsService.configuredMode)
        scheme: ColorsService.schemeEnum(Configs.colors.scheme)
        source: ""
        tintedSurfaces: Configs.colors.tintedSurfaces
        onErrorChanged: {
            if (error === "" || !root.pendingOperation)
                return;
            console.warn("[GreeterConfig] color generation failed:", error);
            source = "";
            root.runInstallProcess(root.pendingOperation, "");
        }
        onReadyChanged: {
            if (!ready || !root.pendingOperation)
                return;
            const paletteJson = JSON.stringify(colors, null, 2);
            source            = "";
            root.runInstallProcess(root.pendingOperation, paletteJson);
        }
    }

    FileView {
        id: greeterFile

        path: Paths.shellDir + "/greeter.json"
        watchChanges: true
        onAdapterUpdated: writeAdapter()
        onFileChanged: reload()
        onLoaded: root.regenerateVideoThumbnail()
        onSaved: {
            if (root.skipNextEtcSync) {
                root.skipNextEtcSync = false;
                return;
            }
            etcSync.running = true;
        }

        JsonAdapter { // qmllint disable
            id: adapter

            property string staticWallpaper: "/etc/vast-shell/wallpaper.png"
            property bool   useVideoWallpaper: false
            property string videoWallpaper: "/etc/vast-shell/wallpaper.mp4"
        }
    }

    Process {
        id: installProcess

        stderr: SplitParser {
            onRead: data => console.log("[GreeterConfig] install stderr:", data)
        }
        onExited: function (exitCode, exitStatus) { // qmllint disable signal-handler-parameters
            const operation       = root.pendingOperation;
            root.pendingOperation = null;
            console.log("[GreeterConfig] install exited:", exitCode, operation ? operation.type : "");
            if (exitCode !== 0 || !operation)
                return;

            const changed = root.greeterConfig.staticWallpaper !== operation.nextConfig.staticWallpaper || root.greeterConfig.videoWallpaper !== operation.nextConfig.videoWallpaper || root.greeterConfig.useVideoWallpaper !== operation.nextConfig.useVideoWallpaper;
            if (changed) {
                root.skipNextEtcSync                 = true;
                root.greeterConfig.staticWallpaper   = operation.nextConfig.staticWallpaper;
                root.greeterConfig.videoWallpaper    = operation.nextConfig.videoWallpaper;
                root.greeterConfig.useVideoWallpaper = operation.nextConfig.useVideoWallpaper;
            }
            if (operation.type === "video")
                root.lastRegenTarget = "";
            root.thumbnailVersion++;
        }
    }

    Process {
        id: etcSync

        command: [Paths.projectRoot + "/Assets/shell/pkexec.sh", Paths.projectRoot + "/Assets/shell/greeter-sync.sh", "--config-file", Paths.shellDir + "/greeter.json"]
        stderr: SplitParser {
            onRead: data => console.log("[GreeterConfig] pkexec stderr:", data)
        }
    }
}
