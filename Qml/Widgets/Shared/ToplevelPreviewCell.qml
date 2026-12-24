pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Hyprland
import qs.Services.Theme

StyledRect {
    id: cell

    required property int  index
    required property var  toplevel

    readonly property bool isUrgent: HyprlandService.isToplevelUrgent(cell.toplevel)

    property bool          captureActive: false
    property real          cellSize: 150
    property bool          highlighted: false
    property bool          interactive: false
    property var           toplevelData: toplevel?.lastIpcObject
    property Toplevel      waylandHandle: toplevel?.wayland ?? null // qmllint disable

    signal                 activated(int cellIndex)
    signal                 contextMenuRequested(var targetToplevel, real windowX, real windowY)

    border.color: cell.isUrgent ? urgentPulse.color : ColorsService.m3Colors.m3OutlineVariant
    border.width: cell.isUrgent ? 2 : 1
    clip: true
    color: ColorsService.m3Colors.m3SurfaceContainerHigh
    implicitHeight: cellSize
    implicitWidth: cellSize
    radius: Appearance.rounding.small

    UrgentColorPulse {
        id: urgentPulse

        running: cell.isUrgent
    }

    ScreencopyView {
        anchors.centerIn: parent
        captureSource: cell.captureActive ? cell.waylandHandle : null
        constraintSize: Qt.size(Math.floor(cell.width - Appearance.margin.small * 2), Math.floor(cell.height - Appearance.margin.small * 2))
        height: implicitHeight
        live: false
        opacity: 0.5
        width: implicitWidth
    }

    StyledRect {
        anchors.fill: parent
        color: cell.isUrgent ? urgentPulse.color : ColorsService.m3Colors.m3Primary
        opacity: cell.highlighted ? 0.16 : (cell.isUrgent ? 0.12 : 0.0)
        radius: parent.radius
        visible: opacity > 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }

        Elevation {
            anchors.fill: parent
            level: 2
            radius: parent.radius
        }
    }

    ColumnLayout {

        anchors {
            left: parent.left
            leftMargin: Appearance.margin.small
            right: parent.right
            rightMargin: Appearance.margin.small
            verticalCenter: parent.verticalCenter
        }

        spacing: 2

        IconImage {
            Layout.alignment: Qt.AlignCenter
            asynchronous: false
            backer.cache: true
            implicitSize: Math.round(Appearance.fonts.size.large * 1.5)
            source: IconUtils.iconForToplevel(cell.toplevel)
            visible: source !== ""
        }

        StyledText {
            Layout.alignment: Qt.AlignCenter
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignHCenter
            maximumLineCount: 2
            text: cell.toplevelData?.title ?? ""
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
        }
    }

    MouseArea {
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: cell.interactive
        visible: cell.interactive
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                const point = cell.mapToItem(null, mouse.x, mouse.y);
                cell.contextMenuRequested(cell.toplevel, Math.round(point.x), Math.round(point.y));
                return;
            }
            cell.activated(cell.index);
        }
    }
}
