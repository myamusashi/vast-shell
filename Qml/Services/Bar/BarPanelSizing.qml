pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.Services

Singleton {
    id: root

    readonly property bool mprisLyricsVisible: LyricsService.lines.length > 0
    readonly property real mprisPreferredHeight: root.mprisLyricsVisible ? 268 : 180
    readonly property real recordPreferredHeight: 236
    readonly property real trayMenuMaxHeight: 500
    readonly property real trayMenuWidth: 280

    function               audioPreviewHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), 360));
    }

    function               audioPreviewWidth(maxWidth: real): real {
        return Math.round(Math.min(Math.max(0, maxWidth), 360));
    }

    function               dashboardHeight(maxHeight: real): real {
        const clamped = Math.max(0, maxHeight);
        return Math.round(Math.min(500, Math.max(Math.min(360, clamped), clamped)));
    }

    function               dashboardWidth(holeWidth: real, maxWidth: real): real {
        const clamped = Math.max(0, maxWidth);
        return Math.round(Math.min(clamped, Math.max(Math.min(620, clamped), Math.min(820, holeWidth * 0.45))));
    }

    function               mprisPreviewHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), root.mprisPreferredHeight));
    }

    function               mprisPreviewWidth(maxWidth: real): real {
        const clamped = Math.max(0, maxWidth);
        return Math.min(336, Math.max(Math.min(240, clamped), Math.floor(clamped)));
    }

    function               notificationCenterHeight(maxHeight: real, heightRatio: real): real {
        const clamped = Math.max(0, maxHeight);
        return Math.round(Math.min(540, Math.max(Math.min(360, clamped), clamped * heightRatio)));
    }

    function               notificationCenterWidth(holeWidth: real, maxWidth: real): real {
        const clamped = Math.max(0, maxWidth);
        return Math.round(Math.min(420, Math.min(clamped, Math.max(Math.min(340, clamped), holeWidth * 0.28))));
    }

    function               notificationPopupHeight(contentHeight: real, maxHeight: real, padding: real, minHeight: real): real {
        const clamped = Math.max(0, maxHeight);
        return Math.round(Math.min(clamped, Math.min(520, Math.max(minHeight, Math.ceil(contentHeight + padding)))));
    }

    function               notificationPopupWidth(holeWidth: real, maxWidth: real): real {
        const clamped = Math.max(0, maxWidth);
        return Math.round(Math.min(380, Math.min(clamped, Math.max(Math.min(300, clamped), holeWidth * 0.24))));
    }

    function               recordPreviewHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), root.recordPreferredHeight));
    }

    function               recordPreviewWidth(maxWidth: real): real {
        const clamped = Math.max(0, maxWidth);
        return Math.min(336, Math.max(Math.min(240, clamped), Math.floor(clamped)));
    }

    function               systemUsagePreviewHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), 160));
    }

    function               systemUsagePreviewWidth(maxWidth: real): real {
        return Math.round(Math.min(Math.max(0, maxWidth), 280));
    }

    function               trayMenuHeight(contentHeight: real, maxHeight: real, minFallback: real): real {
        const clamped  = Math.max(0, maxHeight);
        const measured = Math.ceil(contentHeight);
        if (measured <= 0)
            return Math.min(clamped, minFallback);
        return Math.round(Math.min(clamped, Math.min(root.trayMenuMaxHeight, measured)));
    }
}
