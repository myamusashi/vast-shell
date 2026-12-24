pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import M3Shapes

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

Item {
    id: root

    readonly property int  activeAppCount: PrivacyService.activeAppNames.length
    readonly property real contentHeight: headerRow.implicitHeight + Appearance.spacing.small + sectionsColumn.implicitHeight + Appearance.padding.normal * 2
    readonly property bool hasActiveSections: PrivacyService.activeSections.length > 0

    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.padding.normal
        spacing: Appearance.spacing.small

        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            Icon {
                Layout.alignment: Qt.AlignVCenter
                color: root.hasActiveSections ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.large
                themedIcon: IconMap.privacy
                type: Icon.Material
            }

            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurface
                elide: Text.ElideRight
                font.pixelSize: Appearance.fonts.size.normal
                font.weight: Font.DemiBold
                text: qsTr("Privacy")
            }

            StyledRect {
                Layout.alignment: Qt.AlignVCenter
                color: Qt.alpha(ColorsService.m3Colors.m3Error, 0.14)
                implicitHeight: statusBadgeRow.implicitHeight + 6
                implicitWidth: statusBadgeRow.implicitWidth + 14
                radius: Appearance.rounding.full
                visible: root.hasActiveSections

                RowLayout {
                    id: statusBadgeRow

                    anchors.centerIn: parent
                    spacing: 6

                    MaterialShape {
                        Layout.alignment: Qt.AlignVCenter
                        animationDuration: 0
                        color: ColorsService.m3Colors.m3Error
                        implicitHeight: 7
                        implicitWidth: 7
                        shape: MaterialShape.Circle
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        color: ColorsService.m3Colors.m3Error
                        font.pixelSize: Math.max(10, Appearance.fonts.size.small - 1)
                        font.weight: Font.DemiBold
                        text: root.activeAppCount === 1 ? qsTr("1 app active") : qsTr("%1 apps active").arg(root.activeAppCount)
                    }
                }
            }
        }

        ScrollView {
            id: sectionsScrollView

            Layout.fillHeight: true
            Layout.fillWidth: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical.policy: sectionsScrollView.contentHeight > sectionsScrollView.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
            clip: true
            contentWidth: availableWidth

            ColumnLayout {
                id: sectionsColumn

                spacing: Appearance.spacing.small
                width: sectionsScrollView.availableWidth

                Repeater {
                    model: ScriptModel {
                        objectProp: "key"
                        values: PrivacyService.activeSections
                    }
                    delegate: PrivacyCategoryCard {
                        required property var modelData

                        Layout.fillWidth: true
                        entries: modelData.entries
                        kind: modelData.kind
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    border.color: ColorsService.m3Colors.m3OutlineVariant
                    border.width: 1
                    color: ColorsService.m3Colors.m3SurfaceContainerLow
                    implicitHeight: emptyColumn.implicitHeight + Appearance.padding.large * 2
                    radius: Appearance.rounding.normal
                    visible: !root.hasActiveSections

                    ColumnLayout {
                        id: emptyColumn

                        anchors.centerIn: parent
                        spacing: Appearance.spacing.smaller

                        Icon {
                            Layout.alignment: Qt.AlignHCenter
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            themedIcon: IconMap.privacy
                            type: Icon.Material
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: Appearance.fonts.size.small
                            text: qsTr("No apps are currently accessing camera, mic, or audio")
                        }
                    }
                }
            }
        }
    }
}
