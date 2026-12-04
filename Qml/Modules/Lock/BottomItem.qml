pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Core.Configs
import qs.Components.Base

Item {
    id: root

    required property bool isLockscreenOpen
    required property var  pam

    property alias         contentLayout: bar.contentLayout
    property alias         iconName: bar.lockIcon.icon
    property string        inputBuffer: ""
    property alias         lockIcon: bar.lockIcon
    property alias         mediaExpanded: mediaPlayer.expanded
    property bool          showErrorMessage: false

    signal                 interactionCompleted

    function               closePopups() {
        mediaPlayer.expanded = false;
    }

    implicitHeight: 0
    Behavior on implicitHeight {
        NAnim {}
    }

    anchors {
        bottom: parent.bottom
        bottomMargin: Appearance.margin.large
        left: parent.left
        right: parent.right
    }

    RowLayout {
        spacing: Appearance.spacing.normal

        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }

        Item {
            Layout.fillWidth: true
        }

        Bar {
            id: bar

            showErrorMessage: root.showErrorMessage
            unlockInProgress: root.pam?.unlockInProgress ?? false
        }

        MediaPlayer {
            id: mediaPlayer

            onInteractionCompleted: root.interactionCompleted()
        }

        Item {
            Layout.fillWidth: true
        }
    }
}
