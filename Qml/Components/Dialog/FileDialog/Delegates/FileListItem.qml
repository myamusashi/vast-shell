pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Rectangle {
    id: root

    property var    fileModified
    property alias  fileName: fileName.text
    property string filePath: ""
    property int    fileSize: 0
    property bool   isFolder: false
    property bool   isSelected: false
    property int    itemIndex: 0
    property bool   keyboardFocusable: true

    signal          clicked
    signal          doubleClicked

    function        getFileExtension(name, folder) {
        if (folder)
            return qsTr("Folder");
        var dot = name.lastIndexOf(".");
        return dot >= 0 ? name.substring(dot + 1).toUpperCase() + " " + qsTr("file") : qsTr("File");
    }

    function        requestKeyboardFocus() {
        root.forceActiveFocus();
    }

    clip: true
    color: rowBlend.value
    implicitHeight: 48
    Keys.onReturnPressed: event => {
        root.clicked();
        event.accepted = true;
    }
    Keys.onSpacePressed: event => {
        root.clicked();
        event.accepted = true;
    }

    ColorBlend {
        id: rowBlend

        target: root.isSelected ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.3) : "transparent"
    }

    ColorBlend {
        id: secondaryTextBlend

        target: root.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
    }

    Rectangle {
        anchors.fill: parent
        color: ColorsService.m3Colors.m3OnSurface
        opacity: !root.isSelected && (root.itemIndex % 2 !== 0) ? 0.03 : 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        border.color: ColorsService.m3Colors.m3Primary
        border.width: 2
        color: "transparent"
        visible: root.activeFocus
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.small
            }
        }
    }

    RowLayout {
        spacing: Appearance.spacing.small

        anchors {
            fill: parent
            leftMargin: Appearance.margin.small
            rightMargin: Appearance.margin.normal
        }

        Icon {
            id: iconItem

            Layout.preferredWidth: 32
            color: iconBlend.value
            font.pixelSize: Appearance.fonts.size.large
            themedIcon: root.isFolder ? IconMap.folder : IconMap.description

            ColorBlend {
                id: iconBlend

                target: root.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : (root.isFolder ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant)
            }
        }

        StyledText {
            id: fileName

            Layout.fillWidth: true
            color: nameBlend.value
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            leftPadding: 2
            text: ""

            ColorBlend {
                id: nameBlend

                target: root.isSelected ? ColorsService.m3Colors.m3OnPrimaryContainer : root.fileName.startsWith(".") ? ColorsService.m3Colors.m3OnSurfaceVariant : ColorsService.m3Colors.m3OnSurface
            }

            Tooltip {
                anchorItem: fileName
                enabled: fileName.truncated
                text: fileName.text
            }
        }

        StyledText {
            Layout.preferredWidth: 76
            color: secondaryTextBlend.value
            font.pixelSize: Appearance.fonts.size.small
            horizontalAlignment: Text.AlignRight
            text: root.isFolder ? "" : FormatTimeUtils.formatSize(root.fileSize)
        }

        StyledText {
            Layout.preferredWidth: 90
            color: secondaryTextBlend.value
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            leftPadding: 10
            text: root.getFileExtension(root.fileName, root.isFolder)
        }

        StyledText {
            Layout.preferredWidth: 110
            color: secondaryTextBlend.value
            font.pixelSize: Appearance.fonts.size.small
            leftPadding: 6
            text: FormatTimeUtils.formatFileDate(root.fileModified)
        }
    }

    RippleMouseArea {
        layerRadius: root.radius
        onClicked: root.clicked()
        onDoubleClicked: root.doubleClicked()
    }
}
