pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Components.Dialog
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

Item {
    id: root

    required property bool opened

    readonly property var  actions: [
        {
            "themedIcon": IconMap.powerSettingsCircle,
            "name": qsTr("Shutdown"),
            "action": "shutdown"
        },
        {
            "themedIcon": IconMap.restartAlt,
            "name": qsTr("Reboot"),
            "action": "reboot"
        },
        {
            "themedIcon": IconMap.sleep,
            "name": qsTr("Sleep"),
            "action": "suspend"
        },
        {
            "themedIcon": IconMap.doorOpen,
            "name": qsTr("Logout"),
            "action": "logout"
        },
        {
            "themedIcon": IconMap.lock,
            "name": qsTr("Lockscreen"),
            "action": "lockscreen"
        }
    ]
    readonly property int  buttonSize: 60
    readonly property int  contentPadding: Appearance.padding.normal
    readonly property bool hasKeyboardFocus: opened && !showConfirmDialog && GlobalStates.keyboardFocusOwner === "session"
    readonly property int  itemSpacing: Appearance.spacing.normal
    readonly property int  preferredHeight: actions.length * buttonSize + Math.max(0, actions.length - 1) * itemSpacing + contentPadding * 2
    readonly property int  preferredWidth: buttonSize + contentPadding * 2
    readonly property real staggerSpan: Math.max(0.01, 1 - Math.max(0, actions.length - 1) * staggerStep)
    readonly property real staggerStep: actions.length > 1 ? Math.min(0.1, 0.5 / (actions.length - 1)) : 0

    property int           currentIndex: 0
    property real          openProgress: opened ? 1 : 0
    property string        pendingAction: ""
    property string        pendingActionName: ""
    property bool          showConfirmDialog: false

    signal                 keyboardFocusReclaimRequested

    function               requestAction(actionData): void {
        if (!actionData)
            return;
        root.pendingAction         = actionData.action;
        root.pendingActionName     = actionData.name;
        root.showConfirmDialog     = true;
        GlobalStates.isSessionOpen = false;
    }

    clip: true
    onOpenedChanged: {
        if (opened)
            root.currentIndex = 0;
    }

    Loader {
        active: root.opened || root.visible
        anchors.fill: parent
        enabled: root.opened
        sourceComponent: FocusCage {
            id: focusCage

            active: root.hasKeyboardFocus
            anchors.fill: parent
            defaultFocus: contentColumn
            owner: "session"

            ColumnLayout {
                id: contentColumn

                spacing: root.itemSpacing
                width: root.buttonSize
                Keys.onDownPressed: {
                    if (root.currentIndex < root.actions.length - 1)
                        root.currentIndex++;
                }
                Keys.onEnterPressed: root.requestAction(root.actions[root.currentIndex])
                Keys.onEscapePressed: GlobalStates.isSessionOpen = false
                Keys.onReturnPressed: root.requestAction(root.actions[root.currentIndex])
                Keys.onUpPressed: {
                    if (root.currentIndex > 0)
                        root.currentIndex--;
                }

                anchors {
                    bottom: parent.bottom
                    bottomMargin: root.contentPadding
                    left: parent.left
                    leftMargin: root.contentPadding
                    top: parent.top
                    topMargin: root.contentPadding
                }

                Repeater {
                    id: repeater

                    model: root.actions
                    delegate: StyledRect {
                        id: rectDelegate

                        required property int  index
                        required property var  modelData

                        readonly property real animProgress: 1 - Math.pow(1 - rawProgress, 2)
                        readonly property bool isHighlighted: mouseArea.isHovered || (contentColumn.activeFocus && rectDelegate.index === root.currentIndex)
                        readonly property real rawProgress: Math.max(0, Math.min(1, (root.openProgress - staggerStart) / root.staggerSpan))
                        readonly property real staggerStart: (root.actions.length - 1 - rectDelegate.index) * root.staggerStep

                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: true
                        Layout.maximumHeight: root.buttonSize
                        Layout.minimumHeight: 36
                        Layout.preferredHeight: root.buttonSize
                        Layout.preferredWidth: root.buttonSize
                        color: isHighlighted ? Qt.alpha(ColorsService.m3Colors.m3Secondary, 0.2) : "transparent"
                        radius: Appearance.rounding.small
                        Behavior on color {
                            CAnim {
                                duration: Appearance.animations.durations.small
                            }
                        }
                        transform: Translate {
                            x: Math.round((1 - rectDelegate.animProgress) * root.preferredWidth)
                        }

                        Icon {
                            id: iconDelegate

                            anchors.centerIn: parent
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: Math.min(Math.round(Appearance.fonts.size.larger * 2.2), Math.max(24, Math.round(rectDelegate.height * 0.66)))
                            scale: mouseArea.isPressed ? 0.92 : 1.0
                            themedIcon: rectDelegate.modelData.themedIcon ?? null
                            Behavior on scale {
                                NAnim {
                                    duration: Appearance.animations.durations.small
                                }
                            }
                        }

                        RippleMouseArea {
                            id: mouseArea

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            layerColor: "transparent"
                            layerRadius: rectDelegate.radius
                            onClicked: {
                                root.currentIndex = rectDelegate.index;
                                root.requestAction(rectDelegate.modelData);
                            }
                            onEntered: {
                                if (root.hasKeyboardFocus && !contentColumn.activeFocus)
                                    contentColumn.forceActiveFocus();
                                root.currentIndex = rectDelegate.index;
                            }
                        }

                        Tooltip {
                            anchorItem: rectDelegate
                            enabled: root.opened
                            position: Edges.Left
                            text: rectDelegate.modelData.name
                        }
                    }
                }
            }
        }
    }

    ConfirmDialog {
        id: boxConfirmation

        active: root.showConfirmDialog
        bodyText: qsTr("Do you want to %1?").arg(root.pendingActionName.toLowerCase())
        title: qsTr("Session")
        onAccepted: {
            if (root.pendingAction)
                SessionActionsService.executeAction(root.pendingAction);

            root.showConfirmDialog     = false;
            GlobalStates.isSessionOpen = false;
            root.pendingAction         = "";
            root.pendingActionName     = "";
        }
        onActiveChanged: {
            if (!active)
                root.keyboardFocusReclaimRequested();
        }
        onRejected: {
            root.showConfirmDialog = false;
            root.pendingAction     = "";
            root.pendingActionName = "";
        }
    }
}
