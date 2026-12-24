pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Column {
    id: root

    required property var    modelData

    readonly property string bodyContent: {
        const cleaned = root.modelData?.displayBody ?? "";
        if (cleaned !== "")
            return cleaned;
        return root.modelData?.body ?? "";
    }
    readonly property string headerLabel: {
        const appName    = root.modelData?.appDisplayName || root.modelData?.appName || qsTr("Notification");
        const groupTitle = root.modelData?.groupTitle ?? "";
        if (root.compactHeader) {
            if (root.modelData?.isConversation && (root.modelData?.senderName ?? "") !== "")
                return root.modelData.senderName;
            return root.modelData?.summary || appName;
        }
        if (root.modelData?.isConversation && groupTitle !== "" && groupTitle.toLowerCase() !== appName.toLowerCase())
            return appName + " · " + groupTitle;
        return appName;
    }
    readonly property bool   replyFocused: actionsBar.replyFocused
    readonly property string summaryLine: {
        if (root.compactHeader) {
            if (root.modelData?.isConversation && (root.modelData?.senderName ?? "") !== "")
                return "";
            return "";
        }
        if (root.modelData?.isConversation && (root.modelData?.senderName ?? "") !== "") {
            const sender = root.modelData.senderName;
            const group  = root.modelData.groupTitle ?? "";
            if (group !== "" && sender.toLowerCase() !== group.toLowerCase())
                return sender;
        }
        return root.modelData?.summary ?? "";
    }

    property bool            compactHeader: false
    property bool            isShowMoreBody: false
    property bool            showDismissButton: false

    signal                   dismissRequested

    spacing: 4

    RowLayout {
        spacing: Appearance.spacing.small
        width: parent.width

        StyledText {
            id: appNameText

            Layout.fillWidth: true
            color: root.compactHeader ? ColorsService.m3Colors.m3OnSurface : ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: root.compactHeader ? Appearance.fonts.size.medium : Appearance.fonts.size.small
            font.weight: root.compactHeader ? Font.DemiBold : Font.Medium
            text: root.headerLabel

            Tooltip {
                anchorItem: appNameText
                enabled: appNameText.truncated
                text: appNameText.text
            }
        }

        StyledText {
            Layout.preferredWidth: implicitWidth
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: "•"
        }

        StyledText {
            id: timeText

            Layout.preferredWidth: implicitWidth
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.small
            text: root.modelData?.time ? FormatTimeUtils.formatRelativeTime(root.modelData.time) : ""

            Timer {
                interval: 60000
                repeat: true
                running: root.visible && Boolean(root.modelData?.time)
                onTriggered: timeText.text = FormatTimeUtils.formatRelativeTime(root.modelData.time)
            }

            Tooltip {
                anchorItem: timeText
                text: root.modelData?.time ? FormatTimeUtils.formatTimestampWithTime(root.modelData.time) : ""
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
            icon.themedIcon: root.isShowMoreBody ? IconMap.expandLess : IconMap.expandMore
            size: "compact"
            tooltipText: root.isShowMoreBody ? qsTr("Show less") : qsTr("Show more")
            visible: root.bodyContent !== ""
            onClicked: root.isShowMoreBody = !root.isShowMoreBody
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
            tooltipText: qsTr("Dismiss")
            visible: root.showDismissButton
            onClicked: root.dismissRequested()
        }
    }

    StyledText {
        id: summaryText

        color: ColorsService.m3Colors.m3OnSurface
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.DemiBold
        maximumLineCount: 2
        text: root.summaryLine
        visible: text !== ""
        width: parent.width
        wrapMode: Text.Wrap

        Tooltip {
            anchorItem: summaryText
            enabled: summaryText.truncated
            text: summaryText.text
        }
    }

    StyledText {
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        maximumLineCount: root.isShowMoreBody ? 0 : 2
        text: root.bodyContent
        textFormat: Text.StyledText
        visible: text !== ""
        width: parent.width
        wrapMode: Text.Wrap
    }

    NotificationActionsBar {
        id: actionsBar

        modelData: root.modelData
        width: parent.width
    }
}
