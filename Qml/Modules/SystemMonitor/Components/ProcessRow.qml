pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.SystemMonitor
import qs.Services.Theme

Rectangle {
    id: root

    required property string command
    required property string cpuFormatted
    required property real   cpuPercent
    required property real   memoryBytes
    required property string memoryFormatted
    required property int    pid
    required property string programName
    required property int    rowIndex
    required property bool   selected
    required property string timePlus
    required property string user

    readonly property bool   showSeparateCommand: command !== "" && command !== programName

    signal                   killRequested(int processIdentifier, string processName, string processUser, string processCommand)
    signal                   rowSelected(int processIdentifier)
    signal                   terminateRequested(int processIdentifier, string processName, string processUser, string processCommand)

    color: {
        if (selected)
            return Qt.alpha(ColorsService.m3Colors.m3PrimaryContainer, 0.55);
        if (rowHover.hovered)
            return Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.06);
        return rowIndex % 2 === 1 ? Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.4) : "transparent";
    }
    implicitHeight: ProcessTableMetrics.rowHeight

    Rectangle {

        anchors {
            bottom: parent.bottom
            left: parent.left
            top: parent.top
        }

        color: ColorsService.m3Colors.m3Primary
        visible: root.selected
        width: 3
    }

    Item {
        anchors.fill: parent

        HoverHandler {
            id: rowHover

            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: root.rowSelected(root.pid)
        }
    }

    RowLayout {

        anchors {
            bottom: parent.bottom
            left: parent.left
            leftMargin: Appearance.margin.normal
            right: parent.right
            rightMargin: Appearance.margin.normal + 6
            top: parent.top
        }

        spacing: Appearance.spacing.normal

        StyledText {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.identifierWidth
            Layout.minimumWidth: ProcessTableMetrics.identifierWidth
            Layout.preferredWidth: ProcessTableMetrics.identifierWidth
            color: root.selected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.family: Fonts.mono
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignRight
            text: String(root.pid)
        }

        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.minimumWidth: ProcessTableMetrics.commandMinimumWidth
            Layout.preferredWidth: 0
            clip: true

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                StyledText {
                    color: root.selected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.DemiBold
                    text: root.programName
                    width: parent.width
                }

                StyledText {
                    color: root.selected ? Qt.alpha(ColorsService.m3Colors.m3OnPrimaryContainer, 0.8) : ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.family: Fonts.mono
                    font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                    text: root.command
                    visible: root.showSeparateCommand
                    width: parent.width
                }
            }
        }

        StyledText {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.userWidth
            Layout.minimumWidth: ProcessTableMetrics.userWidth
            Layout.preferredWidth: ProcessTableMetrics.userWidth
            color: root.user === "root" ? ColorsService.m3Colors.m3Tertiary : ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignLeft
            text: root.user
        }

        StyledText {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.memoryWidth
            Layout.minimumWidth: ProcessTableMetrics.memoryWidth
            Layout.preferredWidth: ProcessTableMetrics.memoryWidth
            color: ProcessTableMetrics.memoryAccentColor(root.memoryBytes)
            elide: Text.ElideRight
            font.family: Fonts.mono
            font.pixelSize: Appearance.fonts.size.small
            font.weight: root.memoryBytes >= ProcessTableMetrics.highMemoryThresholdBytes ? Font.DemiBold : Font.Normal
            horizontalAlignment: Text.AlignRight
            text: root.memoryFormatted
        }

        StyledText {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.cpuWidth
            Layout.minimumWidth: ProcessTableMetrics.cpuWidth
            Layout.preferredWidth: ProcessTableMetrics.cpuWidth
            color: ProcessTableMetrics.cpuAccentColor(root.cpuPercent)
            elide: Text.ElideRight
            font.family: Fonts.mono
            font.pixelSize: Appearance.fonts.size.small
            font.weight: root.cpuPercent >= 5.0 ? Font.DemiBold : Font.Normal
            horizontalAlignment: Text.AlignRight
            text: root.cpuFormatted
        }

        StyledText {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.timeWidth
            Layout.minimumWidth: ProcessTableMetrics.timeWidth
            Layout.preferredWidth: ProcessTableMetrics.timeWidth
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.family: Fonts.mono
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignRight
            text: root.timePlus
        }

        RowLayout {
            Layout.fillWidth: false
            Layout.maximumWidth: ProcessTableMetrics.actionsWidth
            Layout.minimumWidth: ProcessTableMetrics.actionsWidth
            Layout.preferredWidth: ProcessTableMetrics.actionsWidth
            spacing: 4

            Item {
                Layout.fillWidth: true
            }

            FloatingButton {
                color: Qt.alpha(ColorsService.m3Colors.m3SecondaryContainer, 0.8)
                elevated: false
                icon.color: ColorsService.m3Colors.m3OnSecondaryContainer
                icon.name: "stop_circle"
                size: "compact"
                tooltipText: qsTr("Terminate (SIGTERM)")
                onClicked: root.terminateRequested(root.pid, root.programName, root.user, root.command)
            }

            FloatingButton {
                color: Qt.alpha(ColorsService.m3Colors.m3ErrorContainer, 0.9)
                elevated: false
                icon.color: ColorsService.m3Colors.m3OnErrorContainer
                icon.name: "dangerous"
                size: "compact"
                tooltipText: qsTr("Force kill (SIGKILL)")
                onClicked: root.killRequested(root.pid, root.programName, root.user, root.command)
            }
        }
    }
}
