pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

Item {
    id: root

    required property var  modelData

    readonly property bool hasAppIcon: modelData.appIcon?.length > 0
    readonly property bool hasImage: modelData.image?.length > 0

    implicitHeight: 36
    implicitWidth: 36

    ClippingRectangle {
        anchors.centerIn: parent
        color: root.modelData.urgency === NotificationUrgency.Critical ? ColorsService.m3Colors.m3Error : root.modelData.urgency === NotificationUrgency.Low ? ColorsService.m3Colors.m3SecondaryContainer : ColorsService.m3Colors.m3PrimaryContainer
        implicitHeight: 36
        implicitWidth: 36
        radius: Appearance.rounding.full

        Loader {
            active: true
            anchors.fill: parent
            sourceComponent: {
                if (root.hasImage)
                    return imageComponent;
                return fallbackIconComponent;
            }
        }
    }

    Component {
        id: imageComponent

        IconImage {
            backer.cache: true
            implicitSize: 36
            source: root.modelData.image ? Qt.resolvedUrl(root.modelData.image) : IconUtils.fallbackSource
        }
    }

    Component {
        id: iconComponent

        IconImage {
            backer.cache: true
            implicitSize: 24
            source: root.modelData.appIcon ? Quickshell.iconPath(root.modelData.appIcon) : IconUtils.fallbackSource
        }
    }

    Component {
        id: fallbackIconComponent

        IconImage {
            backer.cache: true
            implicitSize: 30
            source: root.hasAppIcon ? Quickshell.iconPath(root.modelData.appIcon) : (root.modelData.image ? Qt.resolvedUrl(root.modelData.image) : IconUtils.fallbackSource)
        }
    }

    Loader {
        id: appIcon

        active: root.hasImage && root.hasAppIcon
        height: 20
        width: 20
        z: 1
        sourceComponent: StyledRect {
            color: ColorsService.m3Colors.m3Surface
            implicitHeight: 20
            implicitWidth: 20
            radius: 10

            border {
                color: ColorsService.m3Colors.m3OutlineVariant
                width: 1
            }

            ClippingWrapperRectangle {
                anchors.centerIn: parent
                implicitHeight: 16
                implicitWidth: 16
                radius: 8

                IconImage {
                    backer.cache: true
                    implicitSize: 16
                    source: root.modelData.appIcon ? Quickshell.iconPath(root.modelData.appIcon) : IconUtils.fallbackSource
                }
            }
        }

        anchors {
            bottom: parent.bottom
            bottomMargin: -4
            right: parent.right
            rightMargin: -4
        }
    }
}
