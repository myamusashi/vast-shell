pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

RowLayout {
    id: root

    readonly property string primaryTitle: {
        if (root.groupTitle !== "")
            return root.groupTitle;
        if (root.appName !== "")
            return root.appName;
        return qsTr("Notification");
    }
    readonly property bool   showSecondaryApp: root.isConversation && root.groupTitle !== "" && root.appName !== "" && root.groupTitle.toLowerCase() !== root.appName.toLowerCase()

    property string          appIcon: ""
    property string          appName: ""
    property bool            critical: false
    property bool            expanded: false
    property string          groupTitle: ""
    property bool            isConversation: false
    property real            latestTimestamp: 0
    property bool            showDismissButton: false
    property int             stackCount: 1

    signal                   dismissGroupRequested
    signal                   toggleRequested

    spacing: 6

    ClippingRectangle {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: 18
        Layout.preferredWidth: 18
        color: ColorsService.m3Colors.m3SurfaceContainerHigh
        radius: Appearance.rounding.full
        visible: root.appIcon !== ""

        IconImage {
            anchors.centerIn: parent
            backer.cache: true
            implicitSize: 16
            source: root.appIcon !== "" ? Quickshell.iconPath(root.appIcon) : IconUtils.fallbackSource
        }
    }

    StyledText {
        id: titleText

        Layout.fillWidth: !root.showSecondaryApp
        Layout.maximumWidth: root.showSecondaryApp ? Math.max(90, root.width * 0.45) : -1
        color: root.critical ? ColorsService.m3Colors.m3OnErrorContainer : ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.DemiBold
        text: root.primaryTitle

        Tooltip {
            anchorItem: titleText
            enabled: titleText.truncated
            text: titleText.text
        }
    }

    StyledText {
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        text: "·"
        visible: root.showSecondaryApp
    }

    StyledText {
        id: appSubtitleText

        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        text: root.appName
        visible: root.showSecondaryApp

        Tooltip {
            anchorItem: appSubtitleText
            enabled: appSubtitleText.truncated
            text: appSubtitleText.text
        }
    }

    StyledText {
        id: timeText

        Layout.preferredWidth: implicitWidth
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        text: root.latestTimestamp > 0 ? FormatTimeUtils.formatRelativeTime(new Date(root.latestTimestamp)) : ""

        Timer {
            interval: 60000
            repeat: true
            running: root.visible && root.latestTimestamp > 0
            onTriggered: timeText.text = FormatTimeUtils.formatRelativeTime(new Date(root.latestTimestamp))
        }

        Tooltip {
            anchorItem: timeText
            text: root.latestTimestamp > 0 ? FormatTimeUtils.formatTimestampWithTime(new Date(root.latestTimestamp)) : ""
        }
    }

    StyledRect {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: 18
        Layout.preferredWidth: Math.max(20, countText.implicitWidth + 10)
        color: {
            if (root.critical)
                return ColorsService.m3Colors.m3Error;
            if (root.isConversation)
                return ColorsService.m3Colors.m3SecondaryContainer;
            return ColorsService.m3Colors.m3SurfaceContainerHighest;
        }
        radius: Appearance.rounding.full
        visible: root.stackCount > 1

        StyledText {
            id: countText

            anchors.centerIn: parent
            color: {
                if (root.critical)
                    return ColorsService.m3Colors.m3OnError;
                if (root.isConversation)
                    return ColorsService.m3Colors.m3OnSecondaryContainer;
                return ColorsService.m3Colors.m3OnSurface;
            }
            font.pixelSize: Appearance.fonts.size.small - 1
            font.weight: Font.DemiBold
            text: String(root.stackCount)
        }
    }

    FloatingButton {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: 24
        Layout.preferredWidth: 24
        backgroundRadius: 6
        color: "transparent"
        elevated: false
        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
        icon.size: Appearance.fonts.size.large
        icon.themedIcon: root.expanded ? IconMap.expandLess : IconMap.expandMore
        size: "compact"
        tooltipText: root.expanded ? qsTr("Collapse stack") : qsTr("Expand stack")
        visible: root.stackCount > 1
        onClicked: root.toggleRequested()
    }

    FloatingButton {
        Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: 24
        Layout.preferredWidth: 24
        backgroundRadius: 6
        color: "transparent"
        elevated: false
        icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
        icon.size: Appearance.fonts.size.normal
        icon.themedIcon: IconMap.close
        size: "compact"
        tooltipText: qsTr("Dismiss group")
        visible: root.showDismissButton
        onClicked: root.dismissGroupRequested()
    }
}
