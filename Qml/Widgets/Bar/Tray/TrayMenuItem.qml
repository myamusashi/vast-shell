pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    required property QsMenuEntry modelData

    readonly property bool        hasLeadingIcon: (modelData?.icon ?? "") !== ""
    readonly property bool        isCheckBox: modelData !== null && modelData !== undefined && !modelData.hasChildren && modelData.buttonType === QsMenuButtonType.CheckBox
    readonly property bool        isEnabled: modelData?.enabled ?? false
    readonly property bool        isRadioButton: modelData !== null && modelData !== undefined && !modelData.hasChildren && modelData.buttonType === QsMenuButtonType.RadioButton
    readonly property bool        isSeparator: modelData?.isSeparator ?? false
    readonly property bool        isSubmenu: modelData?.hasChildren ?? false

    signal                        clicked

    implicitHeight: isSeparator ? 1 : 44
    opacity: isSeparator || isEnabled ? 1 : 0.4

    Loader {
        anchors.fill: parent
        sourceComponent: root.isSeparator ? separatorComponent : entryComponent
    }

    Component {
        id: separatorComponent

        StyledRect {

            anchors {
                left: parent.left
                leftMargin: Appearance.margin.large
                right: parent.right
                rightMargin: Appearance.margin.large
                verticalCenter: parent.verticalCenter
            }

            color: ColorsService.m3Colors.m3OutlineVariant
            height: 1
            radius: 0
        }
    }

    Component {
        id: entryComponent

        Item {
            anchors.fill: parent

            RowLayout {

                anchors {
                    fill: parent
                    leftMargin: Appearance.margin.larger
                    rightMargin: Appearance.margin.larger
                }

                spacing: Appearance.spacing.normal

                Loader {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: 20
                    active: root.hasLeadingIcon
                    visible: active
                    sourceComponent: TrayIcon {
                        darkStop: ColorsService.isDarkMode ? ColorsService.m3Colors.m3SurfaceContainerLowest : ColorsService.m3Colors.m3OnSurface
                        height: 20
                        iconName: root.modelData ? root.modelData.icon : ""
                        lightStop: ColorsService.isDarkMode ? ColorsService.m3Colors.m3OnSurface : ColorsService.m3Colors.m3SurfaceContainerHighest
                        monoColor: ColorsService.m3Colors.m3OnSurface
                        width: 20
                    }
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.normal
                    font.weight: Font.Medium
                    text: root.modelData ? root.modelData.text : ""
                    verticalAlignment: Text.AlignVCenter
                }

                Loader {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: 20
                    active: root.isCheckBox
                    visible: active
                    sourceComponent: StyledCheckbox {
                        checkState: root.modelData ? root.modelData.checkState : Qt.Unchecked
                        displayOnly: true
                        enabled: root.isEnabled
                    }
                }

                Loader {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: 20
                    active: root.isRadioButton
                    visible: active
                    sourceComponent: StyledRadioButton {
                        checked: root.modelData ? root.modelData.checkState === Qt.Checked : false
                        displayOnly: true
                        enabled: root.isEnabled
                    }
                }

                Loader {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: 20
                    Layout.preferredWidth: 20
                    active: root.isSubmenu
                    visible: active
                    sourceComponent: Icon {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.large
                        height: 20
                        themedIcon: IconMap.chevronRight
                        width: 20
                    }
                }
            }

            RippleMouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: root.isEnabled
                layerRadius: Appearance.rounding.small
                onClicked: root.clicked()
            }
        }
    }
}
