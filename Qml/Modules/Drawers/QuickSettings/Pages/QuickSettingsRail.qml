pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Bluetooth
import qs.Services.Capture
import qs.Services.Hyprland
import qs.Services.QuickSettings

ScrollView {
    id: root

    required property string              activeWidget

    readonly property alias               firstTile: bluetoothTile
    readonly property QuickTileCard       focusedTile: tiles.find(tile => tile.activeFocus) ?? null
    readonly property string              hoveredWidget: tiles.find(tile => tile.detailName !== "" && tile.previewHovered)?.detailName ?? ""
    readonly property list<QuickTileCard> tiles: [bluetoothTile, wifiTile, ethernetTile, vpnTile, mediaTile, nightLightTile, brightnessTile, colorPickerTile]
    readonly property Flickable           viewport: root.contentItem as Flickable

    signal                                widgetClicked(string widget)

    function                              tileBounds(widget: string): rect {
        const tile = root.tiles.find(tile => tile.detailName === widget);
        if (!tile)
            return Qt.rect(0, 0, 0, 0);
        // The layout is a direct child of the ScrollView's Flickable content item.
        const viewportY      = root.viewport?.y ?? 0;
        const viewportHeight = root.viewport?.height ?? root.height;
        const rawTop         = widgetColumn.y + tile.y - (root.viewport?.contentY ?? 0);
        const clampedTop     = Math.max(0, Math.min(rawTop, viewportHeight));
        const clampedBottom  = Math.max(clampedTop, Math.min(rawTop + tile.height, viewportHeight));
        return Qt.rect(tile.x, viewportY + clampedTop, tile.width, clampedBottom - clampedTop);
    }

    function                              tileCenter(widget: string): real {
        const bounds = root.tileBounds(widget);
        if (bounds.height <= 0)
            return 0;
        return bounds.y + bounds.height / 2;
    }

    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    ScrollBar.vertical.policy: ScrollBar.AsNeeded
    clip: true
    contentHeight: widgetColumn.implicitHeight
    contentWidth: availableWidth
    implicitHeight: widgetColumn.implicitHeight
    onFocusedTileChanged: {
        if (!focusedTile || !viewport)
            return;
        const top         = widgetColumn.y + focusedTile.y;
        viewport.contentY = Math.max(viewport.originY, Math.min(top, Math.max(viewport.contentY, top + focusedTile.height - viewport.height)));
    }

    ColumnLayout {
        id: widgetColumn

        spacing: Math.max(2, Math.round(Appearance.spacing.small / 3))
        width: root.availableWidth

        QuickTileCard {
            id: bluetoothTile

            detailName: "bluetooth"
            emphasized: BluetoothService.tileEmphasized
            glyph: BluetoothService.tileIcon
            selected: root.activeWidget === detailName
            statusText: BluetoothService.tileStatus
            text: qsTr("Bluetooth")
            onClicked: root.widgetClicked(detailName)
        }

        QuickTileCard {
            id: wifiTile

            detailName: "wifi"
            emphasized: QuickSettingsIndicators.wifiEmphasized
            glyph: QuickSettingsIndicators.wifiIcon
            selected: root.activeWidget === detailName
            statusText: QuickSettingsIndicators.wifiStatus
            text: qsTr("Wi-Fi")
            onClicked: root.widgetClicked(detailName)
        }

        QuickTileCard {
            id: ethernetTile

            detailName: "ethernet"
            emphasized: QuickSettingsIndicators.ethernetConnected
            glyph: IconMap.settingsEthernet
            selected: root.activeWidget === detailName
            statusText: QuickSettingsIndicators.ethernetConnected ? qsTr("Connected") : qsTr("Disconnected")
            text: qsTr("Ethernet")
            onClicked: root.widgetClicked(detailName)
        }

        QuickTileCard {
            id: vpnTile

            detailName: "vpn"
            emphasized: QuickSettingsIndicators.vpnEmphasized
            glyph: QuickSettingsIndicators.vpnIcon
            selected: root.activeWidget === detailName
            statusText: QuickSettingsIndicators.vpnStatus
            text: qsTr("VPN")
            onClicked: root.widgetClicked(detailName)
        }

        QuickMediaTile {
            id: mediaTile

            detailName: "media"
            selected: root.activeWidget === detailName
            onClicked: root.widgetClicked(detailName)
        }

        QuickTileCard {
            id: nightLightTile

            detailName: "nightLight"
            emphasized: HyprsunsetService.isNightModeOn
            glyph: IconMap.bedtime
            selected: root.activeWidget === detailName
            statusText: HyprsunsetService.isNightModeOn ? qsTr("%1K").arg(HyprsunsetService.temperature) : qsTr("Off")
            text: qsTr("Night Light")
            onClicked: root.widgetClicked(detailName)
        }

        QuickBrightnessTile {
            id: brightnessTile

            detailName: "brightness"
            selected: root.activeWidget === detailName
            onClicked: root.widgetClicked(detailName)
        }

        QuickTileCard {
            id: colorPickerTile

            detailName: "colorPicker"
            emphasized: ColorPickerService.isOpen
            glyph: IconMap.colorize
            selected: root.activeWidget === detailName
            statusText: ColorPickerService.latestColorFormatted !== "" ? ColorPickerService.latestColorFormatted : qsTr("Pick a color")
            text: qsTr("Color Picker")
            onClicked: root.widgetClicked(detailName)
        }
    }
}
