pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import M3Shapes

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

RowLayout {
    id: root

    property real                  islandRadius: Appearance.rounding.full

    // "camera" | "screenshare" | "audioIn" | "audioOut"
    required property string       kind

    readonly property list<string> kindAppNames: {
        if (kind === "camera")
            return PrivacyService.cameraAppNames;
        if (kind === "audioIn")
            return PrivacyService.audioInAppNames;
        if (kind === "audioOut")
            return PrivacyService.audioOutAppNames;
        return PrivacyService.screenshareAppNames;
    }
    readonly property IconPair     kindIcon: {
        if (kind === "camera")
            return IconMap.videocam;
        if (kind === "audioIn")
            return IconMap.mic;
        if (kind === "audioOut")
            return IconMap.volumeUp;
        return IconMap.cast;
    }
    readonly property string       kindLabel: {
        if (kind === "camera")
            return qsTr("Camera is on");
        if (kind === "audioIn")
            return qsTr("Mic is on");
        if (kind === "audioOut")
            return qsTr("Speaker is on");
        return qsTr("Screen share is on");
    }

    implicitHeight: childrenRect.height + Appearance.spacing.normal
    implicitWidth: childrenRect.width + Appearance.spacing.large

    anchors {
        fill: parent
        leftMargin: Appearance.margin.normal
        rightMargin: Appearance.margin.normal
    }

    MaterialShape {
        Layout.alignment: Qt.AlignVCenter
        animationDuration: 0
        color: ColorsService.m3Colors.m3Error
        implicitHeight: 10
        implicitWidth: 10
        shape: MaterialShape.Circle
    }

    Icon {
        Layout.alignment: Qt.AlignVCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.normal
        themedIcon: root.kindIcon
        type: Icon.Material
    }

    StyledText {
        Layout.alignment: Qt.AlignVCenter
        color: ColorsService.m3Colors.m3OnSurface
        font.pixelSize: Appearance.fonts.size.normal
        text: root.kindLabel
    }

    Repeater {
        model: root.kindAppNames
        delegate: RowLayout {
            required property string modelData

            Layout.alignment: Qt.AlignVCenter
            spacing: Appearance.spacing.small

            IconImage {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 32
                Layout.preferredWidth: 32
                source: IconUtils.iconForId(parent.modelData)
                visible: Configs.privacy.enablePrivacyIcon
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: 160
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                text: parent.modelData
            }
        }
    }
}
