pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base.DrawerComponents
import qs.Components.Dialog
import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services

Drawer {
    id: root

    readonly property bool hasKeyboardFocus: shown && !showConfirmDialog && GlobalStates.keyboardFocusOwner === "session"
    readonly property bool shown: FocusedMonitor.isOnFocusedMonitor(panelWindow.modelData.name) && GlobalStates.isSessionOpen // qmllint disable

    property int           currentIndex: 0
    property alias         dialog: boxConfirmation
    property bool          isSessionOpen: GlobalStates.isSessionOpen
    property string        pendingAction: ""
    property string        pendingActionName: ""
    property bool          showConfirmDialog: false

    function               executeAction(action: string): void {
        const cmds = {
            "shutdown": ["shutdown", "now"],
            "reboot": ["systemctl", "reboot"],
            "suspend": ["systemctl", "suspend"],
            "logout": ["hyprctl", "dispatch", "hl.dsp.exit()"],
            "lockscreen": ["vastctl", "lock", "lock"]
        };
        const cmd  = cmds[action];
        if (cmd)
            Quickshell.execDetached({
                command: cmd
            });
    }

    animationDuration: Appearance.animations.durations.expressiveDefaultSpatial
    animationEasingCurve: Appearance.animations.curves.expressiveDefaultSpatial
    clipContent: true
    color: GlobalStates.drawerColors
    cornerRadius: Appearance.rounding.normal
    depth: 80
    edge: Qt.RightEdge
    filletRadius: 40
    length: parent.height * 0.5
    open: shown

    Loader {
        active: root.visible
        anchors.fill: parent
        asynchronous: true
        sourceComponent: FocusCage {
            active: root.hasKeyboardFocus
            anchors.fill: parent
            defaultFocus: repeater.count > root.currentIndex ? (repeater.itemAt(root.currentIndex)?.focusTarget ?? null) : null // qmllint disable missing-property
            owner: "session"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: Appearance.spacing.normal

                Repeater {
                    id: repeater

                    model: [
                        {
                            "icon": "power_settings_circle",
                            "name": qsTr("Shutdown"),
                            "action": "shutdown"
                        },
                        {
                            "icon": "restart_alt",
                            "name": qsTr("Reboot"),
                            "action": "reboot"
                        },
                        {
                            "icon": "sleep",
                            "name": qsTr("Sleep"),
                            "action": "suspend"
                        },
                        {
                            "icon": "door_open",
                            "name": qsTr("Logout"),
                            "action": "logout"
                        },
                        {
                            "icon": "lock",
                            "name": qsTr("Lockscreen"),
                            "action": "lockscreen"
                        }
                    ]
                    delegate: StyledRect {
                        id: rectDelegate

                        required property int  index
                        required property var  modelData

                        readonly property Item focusTarget: iconDelegate

                        property int           animationDelay: GlobalStates.isSessionOpen ? (4 - rectDelegate.index) * 50 : rectDelegate.index * 50
                        property real          animProgress: 0
                        property bool          isHighlighted: mouseArea.containsMouse || (iconDelegate.activeFocus && rectDelegate.index === root.currentIndex)

                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: 70
                        Layout.preferredWidth: 60
                        color: isHighlighted ? Qt.alpha(Colours.m3Colors.m3Secondary, 0.2) : "transparent"
                        Behavior on animProgress {
                            NAnim {
                                duration: Appearance.animations.durations.small
                            }
                        }
                        transform: Translate {
                            x: (1 - rectDelegate.animProgress) * 120
                        }
                        Component.onCompleted: rectDelegate.animProgress = 0

                        Timer {
                            id: animTimer

                            interval: rectDelegate.animationDelay
                            running: true
                            onTriggered: rectDelegate.animProgress = GlobalStates.isSessionOpen ? 1 : 0
                        }

                        Icon {
                            id: iconDelegate

                            function handleAction() {
                                root.pendingAction         = rectDelegate.modelData.action;
                                root.pendingActionName     = rectDelegate.modelData.name + "?";
                                root.showConfirmDialog     = true;
                                GlobalStates.isSessionOpen = false;
                            }

                            anchors.centerIn: parent
                            color: Colours.m3Colors.m3Primary
                            font.pixelSize: Appearance.fonts.size.large * 3
                            icon: rectDelegate.modelData.icon
                            scale: mouseArea.pressed ? 0.95 : 1.0
                            Behavior on scale {
                                NAnim {}
                            }
                            Keys.onDownPressed: {
                                if (root.currentIndex < 4)
                                    root.currentIndex++;
                            }
                            Keys.onEnterPressed: handleAction()
                            Keys.onEscapePressed: GlobalStates.isSessionOpen = false
                            Keys.onReturnPressed: handleAction()
                            Keys.onUpPressed: {
                                if (root.currentIndex > 0)
                                    root.currentIndex--;
                            }

                            Connections {

                                function onCurrentIndexChanged() {
                                    if (root.hasKeyboardFocus && root.currentIndex === rectDelegate.index)
                                        iconDelegate.forceActiveFocus();
                                }

                                target: root
                            }

                            MArea {
                                id: mouseArea

                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                hoverEnabled: true
                                layerColor: "transparent"
                                onClicked: {
                                    parent.focus      = true;
                                    root.currentIndex = rectDelegate.index;
                                    parent.handleAction();
                                }
                                onEntered: {
                                    if (root.hasKeyboardFocus)
                                        parent.focus = true;
                                    root.currentIndex = rectDelegate.index;
                                }
                            }

                            Tooltip {
                                anchorItem: iconDelegate
                                position: Edges.Left
                                text: rectDelegate.modelData.name
                            }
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
                root.executeAction(root.pendingAction);

            root.showConfirmDialog     = false;
            GlobalStates.isSessionOpen = false;
            root.pendingAction         = "";
            root.pendingActionName     = "";
        }
        onActiveChanged: {
            if (!active && panelWindow.needFocusKeyboard) // qmllint disable
                panelWindow.reclaimKeyboardFocus(); // qmllint disable
        }
        onRejected: {
            root.showConfirmDialog = false;
            root.pendingAction     = "";
            root.pendingActionName = "";
        }
    }
}
