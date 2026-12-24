pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Input
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services.Theme

Column {
    id: root

    required property var  modelData

    readonly property bool hasActions: (root.modelData?.actions?.length ?? 0) > 0
    readonly property bool hasInlineReply: root.modelData?.hasInlineReply ?? false

    property bool          isReplying: false
    property bool          replyFocused: false

    function               syncInlineReplyFocus(): void {
        const hasReply = root.hasInlineReply;
        if (root.replyFocused && hasReply)
            GlobalStates.inlineReplyOwner = root;
        else if (GlobalStates.inlineReplyOwner === root)
            GlobalStates.inlineReplyOwner = null;
    }

    topPadding: 4
    visible: root.hasActions || root.hasInlineReply
    Component.onDestruction: {
        if (GlobalStates.inlineReplyOwner === root)
            GlobalStates.inlineReplyOwner = null;
    }
    onHasInlineReplyChanged: {
        if (!hasInlineReply)
            isReplying = false;
        syncInlineReplyFocus();
    }
    onModelDataChanged: {
        isReplying = false;
        syncInlineReplyFocus();
    }
    onReplyFocusedChanged: syncInlineReplyFocus()

    RowLayout {
        id: actionsRow

        spacing: 6
        visible: !root.isReplying
        width: parent.width

        Repeater {
            model: root.modelData?.actions ?? []
            delegate: StyledRect {
                id: actionButton

                required property int index
                required property var modelData

                Layout.fillWidth: true
                Layout.preferredHeight: 28
                Layout.preferredWidth: 0
                color: actionMouse.containsMouse ? ColorsService.m3Colors.m3SurfaceContainerHighest : ColorsService.m3Colors.m3SurfaceContainerHigh
                radius: 8

                RippleMouseArea {
                    id: actionMouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: actionButton.modelData.invoke()
                }

                StyledText {
                    id: actionLabel

                    color: ColorsService.m3Colors.m3OnBackground
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignHCenter
                    text: actionButton.modelData.text

                    anchors {
                        left: parent.left
                        leftMargin: Appearance.padding.small
                        right: parent.right
                        rightMargin: Appearance.padding.small
                        verticalCenter: parent.verticalCenter
                    }
                }

                Tooltip {
                    anchorItem: actionButton
                    enabled: actionLabel.truncated
                    text: actionButton.modelData.text ?? ""
                }
            }
        }

        StyledRect {
            id: replyButton

            Layout.fillWidth: true
            Layout.preferredHeight: 28
            Layout.preferredWidth: 0
            color: replyMouse.containsMouse ? ColorsService.m3Colors.m3SurfaceContainerHighest : ColorsService.m3Colors.m3SurfaceContainerHigh
            radius: 8
            visible: root.hasInlineReply

            RippleMouseArea {
                id: replyMouse

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: root.isReplying = true
            }

            StyledText {
                color: ColorsService.m3Colors.m3OnBackground
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.small
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Reply")

                anchors {
                    left: parent.left
                    leftMargin: Appearance.padding.small
                    right: parent.right
                    rightMargin: Appearance.padding.small
                    verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    Loader {
        id: replyLoader

        active: root.isReplying && root.hasInlineReply
        visible: active
        width: parent.width
        onActiveChanged: {
            if (!active)
                root.replyFocused = false;
        }
        sourceComponent: RowLayout {
            id: replyRow

            function sendReply(): void {
                const text = replyField.text.trim();
                if (text === "")
                    return;
                root.modelData.sendInlineReply(text);
                replyField.text = "";
                root.isReplying = false;
            }

            spacing: 6
            Component.onCompleted: replyField.forceActiveFocus()

            FloatingButton {
                id: backButton

                Layout.preferredHeight: 28
                Layout.preferredWidth: 28
                backgroundRadius: 8
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                elevated: false
                icon.color: ColorsService.m3Colors.m3OnBackground
                icon.size: Appearance.fonts.size.large
                icon.themedIcon: IconMap.arrowBack
                size: "compact"
                tooltipText: qsTr("Cancel reply")
                onClicked: root.isReplying = false
            }

            MaterialTextField {
                id: replyField

                Layout.fillWidth: true
                Layout.preferredWidth: 0
                compact: true
                outlined: true
                placeholderText: root.modelData.inlineReplyPlaceholder !== "" ? root.modelData.inlineReplyPlaceholder : qsTr("Reply…")
                onAccepted: replyRow.sendReply()
                onActiveFocusChanged: root.replyFocused = activeFocus
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        event.accepted  = true;
                        root.isReplying = false;
                    }
                }
            }

            FloatingButton {
                id: sendButton

                Layout.preferredHeight: 28
                Layout.preferredWidth: 28
                backgroundRadius: 8
                buttonEnabled: replyField.text.trim().length > 0
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                disabledTooltipText: qsTr("Type a message to reply")
                elevated: false
                icon.color: Qt.alpha(ColorsService.m3Colors.m3OnBackground, replyField.text.trim().length > 0 ? 1 : 0.4)
                icon.size: Appearance.fonts.size.large
                icon.themedIcon: IconMap.send
                size: "compact"
                tooltipText: qsTr("Send reply")
                onClicked: {
                    if (replyField.text.trim().length > 0)
                        replyRow.sendReply();
                }
            }
        }
    }
}
