pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.Services

Singleton {
    id: root

    readonly property bool mprisLyricsVisible: LyricsService.lines.length > 0
    readonly property real mprisPreferredHeight: root.mprisLyricsVisible ? 268 : 180
    readonly property real privacyPreviewEstimatedHeight: Math.min(root.privacyPreviewMaxPreferredHeight, Math.max(root.privacyPreviewMinPreferredHeight, 56 + PrivacyService.activeSections.length * 58 + PrivacyService.totalActiveStreams * 46))
    readonly property real privacyPreviewMaxPreferredHeight: 420
    readonly property real privacyPreviewMinPreferredHeight: 112
    readonly property real privacyPreviewPreferredWidth: 360
    readonly property real recordPreferredHeight: 236
    readonly property int  systemUsagePreviewColumns: {
        const count = root.systemUsagePreviewCoreCount;
        if (count <= 1)
            return 1;
        if (count <= 4)
            return 2;
        if (count <= 6)
            return 3;
        return 4;
    }
    readonly property int  systemUsagePreviewCoreCount: SystemUsageService.cpuCores?.count ?? 0
    readonly property real systemUsagePreviewGridGap: 6
    readonly property real systemUsagePreviewGridHeight: root.systemUsagePreviewCoreCount > 0 ? (root.systemUsagePreviewVisibleRows * root.systemUsagePreviewRowHeight + Math.max(0, root.systemUsagePreviewVisibleRows - 1) * root.systemUsagePreviewGridGap) : 72
    readonly property real systemUsagePreviewMaxPreferredHeight: 400
    readonly property int  systemUsagePreviewMaxVisibleRows: 4
    readonly property real systemUsagePreviewPreferredHeight: Math.min(root.systemUsagePreviewMaxPreferredHeight, 206 + root.systemUsagePreviewGridHeight)
    readonly property real systemUsagePreviewPreferredWidth: 420
    readonly property real systemUsagePreviewRowHeight: {
        const count = root.systemUsagePreviewCoreCount;
        if (count <= 2)
            return 72;
        if (count <= 4)
            return 60;
        if (count <= 8)
            return 52;
        if (count <= 12)
            return 48;
        return 44;
    }
    readonly property int  systemUsagePreviewTotalRows: root.systemUsagePreviewCoreCount > 0 ? Math.ceil(root.systemUsagePreviewCoreCount / root.systemUsagePreviewColumns) : 1
    readonly property int  systemUsagePreviewVisibleRows: Math.min(root.systemUsagePreviewMaxVisibleRows, root.systemUsagePreviewTotalRows)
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

    function               privacyPreviewHeight(contentHeight: real, maxHeight: real): real {
        const clamped  = Math.max(0, maxHeight);
        const measured = Math.ceil(contentHeight);
        const target   = measured > 0 ? Math.max(root.privacyPreviewMinPreferredHeight, measured) : root.privacyPreviewEstimatedHeight;
        return Math.round(Math.min(clamped, Math.min(root.privacyPreviewMaxPreferredHeight, target)));
    }

    function               privacyPreviewMaxHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), root.privacyPreviewMaxPreferredHeight));
    }

    function               privacyPreviewWidth(maxWidth: real): real {
        return Math.round(Math.min(Math.max(0, maxWidth), root.privacyPreviewPreferredWidth));
    }

    function               recordPreviewHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), root.recordPreferredHeight));
    }

    function               recordPreviewWidth(maxWidth: real): real {
        const clamped = Math.max(0, maxWidth);
        return Math.min(336, Math.max(Math.min(240, clamped), Math.floor(clamped)));
    }

    function               systemUsagePreviewHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), root.systemUsagePreviewPreferredHeight));
    }

    function               systemUsagePreviewMaxHeight(maxHeight: real): real {
        return Math.round(Math.min(Math.max(0, maxHeight), root.systemUsagePreviewMaxPreferredHeight));
    }

    function               systemUsagePreviewWidth(maxWidth: real): real {
        return Math.round(Math.min(Math.max(0, maxWidth), root.systemUsagePreviewPreferredWidth));
    }

    function               trayMenuHeight(contentHeight: real, maxHeight: real, minFallback: real): real {
        const clamped  = Math.max(0, maxHeight);
        const measured = Math.ceil(contentHeight);
        if (measured <= 0)
            return Math.min(clamped, minFallback);
        return Math.round(Math.min(clamped, Math.min(root.trayMenuMaxHeight, measured)));
    }
}
