.pragma library

let tempCaptureCounter = 0;

function pad(n) {
    return String(n).padStart(2, "0");
}

function generateTimestamp() {
    const d = new Date();
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}_${pad(d.getHours())}-${pad(d.getMinutes())}-${pad(d.getSeconds())}`;
}

function screenshotPath(screenshotDir) {
    return screenshotDir + "/" + generateTimestamp() + ".png";
}

function tempCapturePath(ext) {
    tempCaptureCounter = (tempCaptureCounter + 1) % 1000000;
    const suffix = ext || "png";
    return "/tmp/quickshell-capture-" + Date.now() + "-" + tempCaptureCounter + "-" + Math.floor(Math.random() * 100000) + "." + suffix;
}

function videoPath(videoDir) {
    return videoDir + "/" + generateTimestamp() + ".mp4";
}

function intersectRect(a, b) {
    var x = Math.max(a.x, b.x);
    var y = Math.max(a.y, b.y);
    var x2 = Math.min(a.x + a.width, b.x + b.width);
    var y2 = Math.min(a.y + a.height, b.y + b.height);
    if (x2 <= x || y2 <= y) return null;
    return { x: x, y: y, width: x2 - x, height: y2 - y };
}

function totalBounds(screens) {
    var minX = Infinity, minY = Infinity;
    var maxX = -Infinity, maxY = -Infinity;
    for (var i = 0; i < screens.length; i++) {
        var s = screens[i];
        if (s.x < minX) minX = s.x;
        if (s.y < minY) minY = s.y;
        var right = s.x + s.width;
        var bottom = s.y + s.height;
        if (right > maxX) maxX = right;
        if (bottom > maxY) maxY = bottom;
    }
    if (minX === Infinity)
        return { x: 0, y: 0, width: 0, height: 0 };
    // Origin of the virtual desktop bounding box — screens left of / above the
    // primary output produce negative coordinates that callers must normalize by.
    return { x: minX, y: minY, width: maxX - minX, height: maxY - minY };
}

function buildSelectionSlices(screens, selectionRect) {
    const slices = [];
    if (!screens || !selectionRect || selectionRect.width < 1 || selectionRect.height < 1)
        return slices;
    for (let i = 0; i < screens.length; i++) {
        const screen = screens[i];
        const hit = intersectRect(selectionRect, {
            x: screen.x,
            y: screen.y,
            width: screen.width,
            height: screen.height
        });
        if (!hit)
            continue;
        const localLeft = Math.max(0, Math.min(screen.width - 1, Math.round(hit.x - screen.x)));
        const localTop = Math.max(0, Math.min(screen.height - 1, Math.round(hit.y - screen.y)));
        const localRight = Math.max(localLeft + 1, Math.min(screen.width, Math.round(hit.x + hit.width - screen.x)));
        const localBottom = Math.max(localTop + 1, Math.min(screen.height, Math.round(hit.y + hit.height - screen.y)));
        slices.push({
            screen: screen,
            localX: localLeft,
            localY: localTop,
            localWidth: localRight - localLeft,
            localHeight: localBottom - localTop,
            outputX: Math.round(hit.x - selectionRect.x),
            outputY: Math.round(hit.y - selectionRect.y),
            outputWidth: Math.max(1, Math.round(hit.width)),
            outputHeight: Math.max(1, Math.round(hit.height))
        });
    }
    return slices;
}

function buildAllOutputSlices(screens) {
    const bounds = totalBounds(screens);
    const slices = [];
    if (!screens || bounds.width < 1 || bounds.height < 1)
        return { bounds: bounds, slices: slices };
    for (let i = 0; i < screens.length; i++) {
        const screen = screens[i];
        slices.push({
            screen: screen,
            localX: 0,
            localY: 0,
            localWidth: Math.max(1, Math.round(screen.width)),
            localHeight: Math.max(1, Math.round(screen.height)),
            outputX: Math.round(screen.x - bounds.x),
            outputY: Math.round(screen.y - bounds.y),
            outputWidth: Math.max(1, Math.round(screen.width)),
            outputHeight: Math.max(1, Math.round(screen.height))
        });
    }
    return { bounds: bounds, slices: slices };
}

function buildFfmpegCompositeFilter(slices) {
    if (!slices || slices.length === 0)
        return "";
    const parts = ["[0:v]format=rgb24[base]"];
    for (let i = 0; i < slices.length; i++) {
        const inLabel = i === 0 ? "[base]" : `[v${i - 1}]`;
        const outLabel = i === slices.length - 1 ? "[out]" : `[v${i}]`;
        const x = Math.max(0, Math.round(slices[i].x));
        const y = Math.max(0, Math.round(slices[i].y));
        parts.push(`${inLabel}[${i + 1}:v]overlay=${x}:${y}:format=rgb${outLabel}`);
    }
    return parts.join(";");
}

function buildGpuScreenRecorderArgs(cfg, geometry) {
    const args = ["gpu-screen-recorder"];
    if (geometry)
        args.push("-w", geometry);
    else
        args.push("-w", "portal");

    if (cfg.videoCodec && cfg.videoCodec !== "auto") {
        const codec = cfg.videoCodec === "avc" ? "h264" : cfg.videoCodec;
        args.push("-k", codec);
    }
    if (cfg.audioCodec && cfg.audioCodec !== "auto" && cfg.audioCodec !== "flac")
        args.push("-ac", cfg.audioCodec);

    args.push("-f", String(cfg.maxFps || 60));
    args.push("-q", cfg.quality || "very_high");
    args.push("-low-power", cfg.lowPower ? "yes" : "no");
    args.push("-cursor", cfg.showCursor ? "yes" : "no");

    if (cfg.includeAudio)
        args.push("-a", cfg.audioDevice ? cfg.audioDevice : "default_output");

    return args;
}
