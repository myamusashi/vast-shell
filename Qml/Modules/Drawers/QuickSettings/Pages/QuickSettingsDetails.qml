pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

import qs.Components.Base
import qs.Core.Configs

Item {
    id: root

    required property real          maximumHeight
    required property bool          revealed
    required property string        widget

    readonly property BluetoothList bluetoothPage: detailLoader.item as BluetoothList
    readonly property real          contentMargin: Appearance.margin.normal
    readonly property bool          interactionOpen: (popup?.visible ?? false) || (wifiPage?.passwordDialog.active ?? false) || (wifiPage?.forgetDialog.active ?? false) || (wifiPage?.hiddenDialog.active ?? false) || (bluetoothPage?.forgetDialog.active ?? false)
    readonly property Popup         popup: (detailLoader.item as QuickMediaPlayerCard)?.detailPopup ?? null
    readonly property Item          popupMaskItem: popup?.visible && popup.popupType === Popup.Item ? popup.contentItem?.parent ?? null : null
    readonly property WifiList      wifiPage: detailLoader.item as WifiList

    function                        dismissOverlays(): void {
        root.popup?.close();
        if (root.wifiPage)
            root.wifiPage.dismissDialogs();
        if (root.bluetoothPage)
            root.bluetoothPage.dismissDialogs();
    }

    implicitHeight: Math.min(maximumHeight, detailLoader.implicitHeight + contentMargin * 2)
    visible: widget !== ""

    ScrollView {
        id: detailScroll

        anchors.fill: parent
        anchors.margins: root.contentMargin
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical: ScrollBar {
            enabled: detailScroll.enabled
            height: detailScroll.availableHeight
            parent: root
            policy: ScrollBar.AsNeeded
            visible: root.revealed && size < 1
            width: Math.min(implicitWidth, root.contentMargin)
            x: detailScroll.mirrored ? detailScroll.x - width : detailScroll.x + detailScroll.width
            y: detailScroll.y + detailScroll.topPadding
        }
        clip: true
        contentHeight: detailLoader.implicitHeight
        contentWidth: Math.max(0, availableWidth)
        enabled: root.revealed
        opacity: root.revealed ? 1 : 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.expressiveFastEffects
            }
        }

        Loader {
            id: detailLoader

            width: detailScroll.contentWidth
            sourceComponent: {
                switch (root.widget) {
                case "bluetooth":
                    return bluetoothDetails;
                case "wifi":
                    return wifiDetails;
                case "ethernet":
                    return ethernetDetails;
                case "vpn":
                    return vpnDetails;
                case "media":
                    return mediaDetails;
                case "nightLight":
                    return nightLightDetails;
                case "brightness":
                    return brightnessDetails;
                case "colorPicker":
                    return colorPickerDetails;
                default:
                    return null;
                }
            }
            onLoaded: {
                const viewport = detailScroll.contentItem as Flickable;
                if (viewport)
                    viewport.contentY = viewport.originY;
                if (root.revealed)
                    fadeIn.restart();
            }
        }
    }

    NAnim {
        id: fadeIn

        duration: Appearance.animations.durations.small
        from: 0
        property: "opacity"
        target: detailLoader
        to: 1
    }

    Component {
        id: bluetoothDetails

        BluetoothList {
            maxListHeight: Math.max(120, Math.min(340, root.maximumHeight - 130))
        }
    }

    Component {
        id: wifiDetails

        WifiList {
            maxListHeight: Math.max(120, Math.min(320, root.maximumHeight - 110))
        }
    }

    Component {
        id: ethernetDetails

        EthernetList {}
    }

    Component {
        id: vpnDetails

        VpnList {
            maxListHeight: Math.max(120, Math.min(320, root.maximumHeight - 110))
        }
    }

    Component {
        id: mediaDetails

        QuickMediaPlayerCard {}
    }

    Component {
        id: nightLightDetails

        NightLightControls {}
    }

    Component {
        id: brightnessDetails

        BrightnessControls {}
    }

    Component {
        id: colorPickerDetails

        ColorPickerPanel {}
    }
}
