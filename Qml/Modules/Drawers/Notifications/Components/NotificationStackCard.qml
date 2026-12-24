pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme

Item {
    id: root

    required property string appIcon
    required property string appName
    required property bool   expanded
    required property string groupKey
    required property string groupTitle
    required property bool   isConversation
    required property var    items
    required property var    latestNotification
    required property real   latestTimestamp
    required property int    stackCount
    required property int    urgency

    readonly property bool   anyReplyFocused: singleContent.replyFocused || collapsedActions.replyFocused || expandedReplyCount > 0
    readonly property bool   critical: root.urgency === NotificationUrgency.Critical
    readonly property bool   dragging: cardInteractionArea.drag.active
    readonly property bool   isMulti: root.stackCount > 1
    readonly property bool   pressed: cardInteractionArea.pressed
    readonly property var    previewItems: {
        const list = root.items ?? [];
        return list.slice(0, 3);
    }

    property int             expandedReplyCount: 0
    property bool            showDismissButton: false
    property bool            showTimer: false
    property bool            swipeEnabled: true
    property bool            swipingOut: false
    property bool            timerPaused: false
    property real            timerProgress: 1.0

    signal                   dismissGroupRequested
    signal                   dismissItemRequested(var item)
    signal                   swipedOut
    signal                   toggleExpandRequested

    clip: false
    implicitHeight: frontSurface.height + stackDeck.deckOffset
    implicitWidth: parent ? parent.width : 0

    NAnim {
        id: swipeOutAnim

        duration: Appearance.animations.durations.small
        easing.bezierCurve: Appearance.animations.curves.standardAccel
        property: "x"
        target: swipeContainer
        onFinished: fadeOutAnim.start()
    }

    NAnim {
        id: fadeOutAnim

        duration: Appearance.animations.durations.small
        from: 1.0
        property: "opacity"
        target: swipeContainer
        to: 0.0
        onFinished: {
            root.swipingOut = false;
            root.swipedOut();
        }
    }

    SpringAnimation {
        id: springBackAnim

        damping: 0.35
        property: "x"
        spring: 2.5
        target: swipeContainer
        to: 0
    }

    Item {
        id: swipeContainer

        height: root.implicitHeight
        width: root.width

        NotificationStackDeck {
            id: stackDeck

            anchors.fill: parent
            critical: root.critical
            expanded: root.expanded
            frontCardHeight: frontSurface.height
            stackCount: root.stackCount
            z: 0
        }

        NotificationTimerSurface {
            id: frontSurface

            critical: root.critical
            height: implicitHeight
            implicitHeight: mainColumn.implicitHeight + Appearance.padding.smaller * 2 + (root.showTimer ? 2 : 0)
            paused: root.timerPaused
            progress: root.timerProgress
            showTimer: root.showTimer
            width: swipeContainer.width
            z: 1
            Behavior on height {
                NAnim {
                    duration: Appearance.animations.durations.small
                    easing.bezierCurve: Appearance.animations.curves.emphasizedDecel
                }
            }

            RippleMouseArea {
                id: cardInteractionArea

                property bool draggedBeyondTap: false

                anchors.fill: parent
                cursorShape: root.isMulti && !root.expanded ? Qt.PointingHandCursor : Qt.ArrowCursor
                enabled: !root.expanded && !root.swipingOut
                hoverEnabled: true
                onClicked: {
                    if (!draggedBeyondTap && root.isMulti && !root.expanded)
                        root.toggleExpandRequested();
                    draggedBeyondTap = false;
                }
                onPressed: draggedBeyondTap = false

                drag {
                    axis: Drag.XAxis
                    maximumX: root.swipeEnabled ? root.width : 0
                    minimumX: root.swipeEnabled ? -root.width : 0
                    target: root.swipeEnabled ? swipeContainer : null
                    onActiveChanged: {
                        if (drag.active) {
                            cardInteractionArea.draggedBeyondTap = true;
                            return;
                        }
                        if (!root.swipeEnabled)
                            return;
                        if (Math.abs(swipeContainer.x) > root.width * 0.35) {
                            root.swipingOut = true;
                            swipeOutAnim.to = swipeContainer.x > 0 ? root.width * 1.1 : -root.width * 1.1;
                            swipeOutAnim.start();
                        } else {
                            springBackAnim.start();
                        }
                    }
                }
            }

            Column {
                id: mainColumn

                spacing: Appearance.spacing.small

                anchors {
                    left: parent.left
                    leftMargin: Appearance.padding.smaller
                    right: parent.right
                    rightMargin: Appearance.padding.smaller
                    top: parent.top
                    topMargin: Appearance.padding.smaller
                }

                // Single notification view (stackCount <= 1)
                Row {
                    id: singleRow

                    spacing: Appearance.spacing.smaller
                    visible: !root.isMulti && Boolean(root.latestNotification)
                    width: parent.width

                    NotificationIcon {
                        id: singleIcon

                        modelData: root.latestNotification
                    }

                    NotificationContent {
                        id: singleContent

                        modelData: root.latestNotification
                        showDismissButton: root.showDismissButton
                        width: parent.width - singleIcon.width - parent.spacing
                        onDismissRequested: {
                            if (root.latestNotification)
                                root.dismissItemRequested(root.latestNotification);
                        }
                    }
                }

                // Multi-item stack header (both collapsed and expanded)
                NotificationStackHeader {
                    appIcon: root.appIcon
                    appName: root.appName
                    critical: root.critical
                    expanded: root.expanded
                    groupTitle: root.groupTitle
                    isConversation: root.isConversation
                    latestTimestamp: root.latestTimestamp
                    showDismissButton: root.showDismissButton || root.expanded
                    stackCount: root.stackCount
                    visible: root.isMulti
                    width: parent.width
                    onDismissGroupRequested: root.dismissGroupRequested()
                    onToggleRequested: root.toggleExpandRequested()
                }

                // Collapsed multi-item preview
                Row {
                    id: collapsedRow

                    spacing: Appearance.spacing.smaller
                    visible: root.isMulti && !root.expanded && Boolean(root.latestNotification)
                    width: parent.width

                    NotificationIcon {
                        id: collapsedIcon

                        modelData: root.latestNotification
                    }

                    Column {
                        spacing: 3
                        width: parent.width - collapsedIcon.width - parent.spacing

                        // Conversation compact preview (up to 3 latest messages)
                        Repeater {
                            model: root.isConversation ? root.previewItems : []
                            delegate: RowLayout {
                                id: msgLine

                                required property int    index
                                required property var    modelData

                                readonly property string bodyText: {
                                    const cleaned = msgLine.modelData?.displayBody ?? "";
                                    return cleaned !== "" ? cleaned : (msgLine.modelData?.body ?? "");
                                }
                                readonly property string senderText: {
                                    const sender = msgLine.modelData?.senderName ?? "";
                                    if (sender !== "" && sender.toLowerCase() !== root.groupTitle.toLowerCase())
                                        return sender;
                                    const summary = msgLine.modelData?.summary ?? "";
                                    if (summary !== "" && summary.toLowerCase() !== root.groupTitle.toLowerCase())
                                        return summary;
                                    return "";
                                }

                                spacing: 5
                                width: parent ? parent.width : 0

                                StyledText {
                                    Layout.maximumWidth: parent.width * 0.42
                                    color: ColorsService.m3Colors.m3OnSurface
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.small
                                    font.weight: Font.DemiBold
                                    text: msgLine.senderText
                                    visible: text !== ""
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    color: msgLine.index === 0 ? ColorsService.m3Colors.m3OnSurface : ColorsService.m3Colors.m3OnSurfaceVariant
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.small
                                    maximumLineCount: 1
                                    text: msgLine.bodyText || msgLine.modelData?.summary || ""
                                    textFormat: Text.StyledText
                                }
                            }
                        }

                        // Generic app stack preview (latest item + count summary)
                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.medium
                            font.weight: Font.DemiBold
                            maximumLineCount: 1
                            text: root.latestNotification?.summary ?? ""
                            visible: !root.isConversation && text !== ""
                            width: parent.width
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small
                            maximumLineCount: 1
                            text: root.latestNotification?.body ?? ""
                            textFormat: Text.StyledText
                            visible: !root.isConversation && text !== ""
                            width: parent.width
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.small - 1
                            opacity: 0.8
                            text: {
                                if (root.isConversation)
                                    return qsTr("+%n more message(s)", "", root.stackCount - 3);
                                const secondSummary = (root.items && root.items.length > 1) ? (root.items[1]?.summary ?? "") : "";
                                if (root.stackCount === 2 && secondSummary !== "")
                                    return qsTr("+1 more: %1").arg(secondSummary);
                                return qsTr("+%n more notification(s)", "", root.stackCount - 1);
                            }
                            visible: root.isConversation ? root.stackCount > 3 : root.stackCount > 1
                            width: parent.width
                        }

                        NotificationActionsBar {
                            id: collapsedActions

                            modelData: root.latestNotification
                            width: parent.width
                        }
                    }
                }

                // Expanded multi-item stack list
                Column {
                    id: expandedList

                    spacing: 6
                    visible: root.isMulti && root.expanded
                    width: parent.width

                    Repeater {
                        model: root.isMulti && root.expanded ? (root.items ?? []) : []
                        delegate: NotificationChildCard {
                            id: childCard

                            required property int index
                            required property var modelData

                            property bool         trackedReplyFocus: false

                            isConversation: root.isConversation
                            notif: childCard.modelData
                            width: expandedList.width
                            onDismissRequested: root.dismissItemRequested(childCard.modelData)
                            onReplyFocusedChanged: {
                                if (replyFocused && !trackedReplyFocus) {
                                    trackedReplyFocus = true;
                                    root.expandedReplyCount++;
                                } else if (!replyFocused && trackedReplyFocus) {
                                    trackedReplyFocus       = false;
                                    root.expandedReplyCount = Math.max(0, root.expandedReplyCount - 1);
                                }
                            }
                            Component.onDestruction: {
                                if (trackedReplyFocus) {
                                    trackedReplyFocus       = false;
                                    root.expandedReplyCount = Math.max(0, root.expandedReplyCount - 1);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
