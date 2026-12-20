pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.UPower

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Core.Utils
import qs.Greeter
import qs.Services
import qs.Widgets.Bar
import qs.Services.Theme

StyledRect {
    id: root

    required property bool          expanded
    required property GreeterColors greeterColors
    required property int           screenHeight
    required property int           screenWidth
    required property real          uiScale

    readonly property int           activeBrightnessValue: selectedDisplay ? selectedDisplay.brightness : BrightnessService.value
    readonly property int           availableWidth: Math.max(1, screenWidth - scaled(Appearance.margin.large * 3))
    readonly property bool          batteryAvailable: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property bool          batteryCharging: UPower.displayDevice.state === UPowerDeviceState.Charging
    readonly property int           batteryPercent: batteryAvailable ? Math.round(UPower.displayDevice.percentage * 100) : 100
    readonly property var           brightnessTargets: multiDisplay ? [
        {
            display: qsTr("All"),
            value: ""
        },
        ...BrightnessService.displays.map(displayItem => ({
                    display: displayItem.isInternal ? qsTr("Internal") : String(displayItem.name).split(" ")[0],
                    value: displayItem.id
                }))] : []
    readonly property int           collapsedHeight: pillHeader.implicitHeight + scaled(Appearance.padding.small) * 2
    readonly property int           collapsedWidth: Math.min(availableWidth, pillHeader.implicitWidth + scaled(Appearance.padding.large) * 2)
    readonly property var           connectedWifi: wifiDevice?.networks.values.find(network => network.connected) ?? null
    readonly property bool          ethernetConnected: (wiredDevice?.state ?? ConnectionState.Disconnected) === ConnectionState.Connected
    readonly property int           expandedHeight: headerContainer.implicitHeight + dashboardBody.implicitHeight + scaled(Appearance.padding.normal) * 2 + scaled(Appearance.spacing.smaller)
    readonly property int           expandedWidth: Math.min(availableWidth, Math.max(collapsedWidth, Math.round(Math.min(screenWidth, screenHeight) * 0.52)))
    readonly property bool          multiDisplay: BrightnessService.displays.length > 1
    readonly property string        networkIcon: {
        if (ethernetConnected)
            return "settings_ethernet";
        if (connectedWifi)
            return "wifi";
        return "wifi_off";
    }
    readonly property string        networkLabel: {
        if (ethernetConnected)
            return qsTr("Ethernet");
        if (connectedWifi)
            return connectedWifi.name || qsTr("Wi-Fi");
        return qsTr("Offline");
    }
    readonly property var           selectedDisplay: BrightnessService.displays.find(displayItem => displayItem.id === brightnessTargetId) ?? null
    readonly property WifiDevice    wifiDevice: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property WiredDevice   wiredDevice: Networking.devices.values.find(device => device.type === DeviceType.Wired) ?? null

    property string                 brightnessTargetId: ""
    property string                 hostname: ""
    property bool                   pinnedOpen: false
    property bool                   sliderDragging: false

    signal                          expandedRequested(bool value)
    signal                          interactionCompleted
    signal                          powerActionRequested(string title, string bodyText, string confirmText, string iconName, bool destructive, var commandArgs)

    function                        requestPowerAction(title, bodyText, confirmText, iconName, destructive, commandArgs) {
        pinnedOpen = false;
        expandedRequested(false);
        powerActionRequested(title, bodyText, confirmText, iconName, destructive, commandArgs);
    }

    function                        scaled(value) {
        return Math.max(1, Math.round(value * uiScale));
    }

    function                        togglePinnedPowerPanel() {
        if (!expanded) {
            pinnedOpen = true;
            expandedRequested(true);
        } else if (!pinnedOpen) {
            pinnedOpen = true;
        } else {
            pinnedOpen = false;
            expandedRequested(false);
        }
        interactionCompleted();
    }

    activeFocusOnTab: false
    border.color: expanded ? Qt.alpha(ColorsService.m3Colors.m3Primary, 0.55) : greeterColors.pillBorder
    border.width: 1
    clip: true
    color: greeterColors.pillBackground
    focus: false
    implicitHeight: expanded ? expandedHeight : collapsedHeight
    implicitWidth: expanded ? expandedWidth : collapsedWidth
    radius: expanded ? scaled(Appearance.rounding.large) : Math.round(collapsedHeight / 2)
    onActiveBrightnessValueChanged: {
        if (!brightnessSlider.pressed)
            brightnessSlider.value = activeBrightnessValue;
    }
    onExpandedChanged: {
        if (!expanded)
            pinnedOpen = false;
    }
    onSliderDraggingChanged: {
        if (!sliderDragging && !islandHover.hovered && !pinnedOpen)
            hoverCloseTimer.restart();
    }
    Behavior on implicitHeight {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }
    Behavior on implicitWidth {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }
    Behavior on opacity {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }
    Behavior on radius {
        NAnim {
            duration: Appearance.animations.durations.expressiveDefaultSpatial
            easing.bezierCurve: Appearance.animations.curves.expressiveDefaultSpatial
        }
    }

    Elevation {
        anchors.fill: parent
        level: root.expanded ? 4 : 2
        radius: parent.radius
    }

    FileView {
        id: hostnameFile

        path: "/etc/hostname"
        onLoaded: root.hostname = text().trim()
    }

    Connections {

        function onDisplaysChanged() {
            if (root.brightnessTargetId !== "" && !BrightnessService.displays.some(displayItem => displayItem.id === root.brightnessTargetId))
                root.brightnessTargetId = "";
        }

        target: BrightnessService
    }

    Timer {
        id: hoverCloseTimer

        interval: 220
        onTriggered: {
            if (!islandHover.hovered && !root.pinnedOpen && !root.sliderDragging)
                root.expandedRequested(false);
        }
    }

    HoverHandler {
        id: islandHover

        onHoveredChanged: {
            if (hovered) {
                hoverCloseTimer.stop();
                root.expandedRequested(true);
            } else if (!root.pinnedOpen && !root.sliderDragging) {
                hoverCloseTimer.restart();
            }
        }
    }

    // Absorb clicks on non-interactive island background so they do not fall
    // through to the backdrop and collapse the island.
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: root.interactionCompleted()
    }

    // Compact Dynamic Island header bar (always visible at top of island)
    Item {
        id: headerContainer

        implicitHeight: pillHeader.implicitHeight + root.scaled(Appearance.padding.small) * 2

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }

        RowLayout {
            id: pillHeader

            anchors.centerIn: parent
            spacing: root.scaled(Appearance.spacing.normal)

            // Network glance
            RowLayout {
                spacing: root.scaled(Appearance.spacing.smaller * 0.6)

                Icon {
                    color: (root.ethernetConnected || root.connectedWifi) ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: root.scaled(Appearance.fonts.size.large)
                    icon: root.networkIcon
                }

                StyledText {
                    Layout.maximumWidth: root.scaled(110)
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: root.scaled(Appearance.fonts.size.small)
                    font.weight: Font.Medium
                    text: root.networkLabel
                }
            }

            // Caps Lock badge
            StyledRect {
                color: root.greeterColors.warningBackground
                implicitHeight: capsHeaderRow.implicitHeight + root.scaled(4)
                implicitWidth: capsHeaderRow.implicitWidth + root.scaled(Appearance.padding.small) * 2
                radius: Appearance.rounding.full
                visible: KeylockService.capsLock

                RowLayout {
                    id: capsHeaderRow

                    anchors.centerIn: parent
                    spacing: root.scaled(4)

                    Icon {
                        color: root.greeterColors.warningText
                        font.pixelSize: root.scaled(Appearance.fonts.size.small)
                        themedIcon: IconMap.keyboardCapslock
                    }

                    StyledText {
                        color: root.greeterColors.warningText
                        font.pixelSize: root.scaled(Appearance.fonts.size.small)
                        font.weight: Font.DemiBold
                        text: qsTr("CAPS")
                    }
                }
            }

            // Num Lock subtle badge
            StyledRect {
                color: ColorsService.m3Colors.m3SecondaryContainer
                implicitHeight: numHeaderText.implicitHeight + root.scaled(4)
                implicitWidth: numHeaderText.implicitWidth + root.scaled(Appearance.padding.small) * 2
                radius: Appearance.rounding.full
                visible: KeylockService.numLock

                StyledText {
                    id: numHeaderText

                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSecondaryContainer
                    font.pixelSize: root.scaled(Appearance.fonts.size.small)
                    font.weight: Font.DemiBold
                    text: qsTr("NUM")
                }
            }

            Rectangle {
                Layout.preferredHeight: root.scaled(14)
                Layout.preferredWidth: 1
                color: ColorsService.m3Colors.m3OutlineVariant
            }

            // Center Clock & Date (matching Lockscreen Clock)
            RowLayout {
                spacing: root.scaled(Appearance.spacing.small)

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: root.scaled(Appearance.fonts.size.normal)
                    font.weight: Font.Medium
                    text: Qt.formatDateTime(Time.date, "ddd, d MMM")
                }

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: root.scaled(12)
                    Layout.preferredWidth: 1
                    color: ColorsService.m3Colors.m3OutlineVariant
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: root.scaled(Appearance.fonts.size.larger)
                    font.weight: Font.DemiBold
                    renderType: Text.NativeRendering
                    text: Qt.formatDateTime(Time.date, "HH:mm")
                }
            }

            Rectangle {
                Layout.preferredHeight: root.scaled(14)
                Layout.preferredWidth: 1
                color: ColorsService.m3Colors.m3OutlineVariant
            }

            BatteryWidget {
                heightBattery: root.scaled(18)
                showTooltip: false
                visible: root.batteryAvailable
                widthBattery: root.scaled(34)
            }
        }
    }

    // Expanded Dynamic Island Dashboard Body
    ColumnLayout {
        id: dashboardBody

        opacity: root.expanded ? 1 : 0
        spacing: root.scaled(Appearance.spacing.normal)
        visible: opacity > 0
        Behavior on opacity {
            NAnim {
                duration: Appearance.animations.durations.normal
                easing.bezierCurve: Appearance.animations.curves.emphasized
            }
        }

        anchors {
            left: parent.left
            leftMargin: root.scaled(Appearance.padding.normal)
            right: parent.right
            rightMargin: root.scaled(Appearance.padding.normal)
            top: headerContainer.bottom
            topMargin: root.scaled(Appearance.spacing.smaller * 0.5)
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.5)
        }

        // Top row: Date/Host/Battery on left, Power controls at top-right
        RowLayout {
            Layout.fillWidth: true
            spacing: root.scaled(Appearance.spacing.normal)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.scaled(2)

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: root.scaled(Appearance.fonts.size.large)
                    font.weight: Font.DemiBold
                    text: Qt.formatDateTime(Time.date, "dddd, d MMMM")
                }

                RowLayout {
                    spacing: root.scaled(Appearance.spacing.small)

                    RowLayout {
                        spacing: root.scaled(4)
                        visible: root.hostname !== ""

                        Icon {
                            color: ColorsService.m3Colors.m3Primary
                            font.pixelSize: root.scaled(Appearance.fonts.size.normal)
                            themedIcon: IconMap.computer
                        }

                        StyledText {
                            color: ColorsService.m3Colors.m3OnSurfaceVariant
                            font.pixelSize: root.scaled(Appearance.fonts.size.small)
                            text: root.hostname
                        }
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: root.scaled(Appearance.fonts.size.small)
                        text: root.batteryCharging ? qsTr("%1% · Charging").arg(root.batteryPercent) : `${root.batteryPercent}%`
                        visible: root.batteryAvailable
                    }
                }
            }

            // Power controls at top-right of expanded Dynamic Island
            RowLayout {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: root.scaled(Appearance.spacing.small)

                FloatingButton {
                    Layout.preferredHeight: root.scaled(36)
                    Layout.preferredWidth: root.scaled(36)
                    backgroundRadius: root.scaled(12)
                    color: ColorsService.m3Colors.m3SurfaceContainerHighest
                    icon.color: ColorsService.m3Colors.m3OnSurface
                    icon.name: "bedtime"
                    icon.size: root.scaled(18)
                    size: "regular"
                    tooltipPosition: Edges.Bottom
                    tooltipText: qsTr("Suspend")
                    onClicked: root.requestPowerAction(qsTr("Suspend"), qsTr("Do you want to suspend the system?"), qsTr("Suspend"), "bedtime", false, ["systemctl", "suspend"])
                }

                FloatingButton {
                    Layout.preferredHeight: root.scaled(36)
                    Layout.preferredWidth: root.scaled(36)
                    backgroundRadius: root.scaled(12)
                    color: ColorsService.m3Colors.m3SurfaceContainerHighest
                    icon.color: ColorsService.m3Colors.m3OnSurface
                    icon.name: "restart_alt"
                    icon.size: root.scaled(18)
                    size: "regular"
                    tooltipPosition: Edges.Bottom
                    tooltipText: qsTr("Reboot")
                    onClicked: root.requestPowerAction(qsTr("Reboot"), qsTr("Do you want to reboot the system?"), qsTr("Reboot"), "restart_alt", true, ["systemctl", "reboot"])
                }

                FloatingButton {
                    Layout.preferredHeight: root.scaled(36)
                    Layout.preferredWidth: root.scaled(36)
                    backgroundRadius: root.scaled(12)
                    color: ColorsService.m3Colors.m3SurfaceContainerHighest
                    icon.color: ColorsService.m3Colors.m3OnSurface
                    icon.name: "power_settings_new"
                    icon.size: root.scaled(18)
                    size: "regular"
                    tooltipPosition: Edges.Bottom
                    tooltipText: qsTr("Power off")
                    onClicked: root.requestPowerAction(qsTr("Power off"), qsTr("Do you want to shut down the system?"), qsTr("Power off"), "power_settings_new", true, ["systemctl", "poweroff"])
                }
            }
        }

        // Brightness Controls Card
        StyledRect {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3SurfaceContainer
            implicitHeight: brightnessColumn.implicitHeight + root.scaled(Appearance.padding.normal) * 2
            radius: root.scaled(Appearance.rounding.normal)
            visible: BrightnessService.available

            ColumnLayout {
                id: brightnessColumn

                spacing: root.scaled(Appearance.spacing.small)

                anchors {
                    left: parent.left
                    margins: root.scaled(Appearance.padding.normal)
                    right: parent.right
                    top: parent.top
                }

                // Multi-display target selector chips
                Flow {
                    Layout.fillWidth: true
                    spacing: root.scaled(Appearance.spacing.small)
                    visible: root.multiDisplay

                    Repeater {
                        model: root.brightnessTargets
                        delegate: ExtendedFloatingButton {
                            required property var  modelData

                            readonly property bool selected: root.brightnessTargetId === modelData.value

                            backgroundRadius: Appearance.rounding.full
                            color: selected ? ColorsService.m3Colors.m3SecondaryContainer : ColorsService.m3Colors.m3SurfaceContainerHighest
                            implicitHeight: root.scaled(28)
                            paddingBottom: root.scaled(4)
                            paddingLeft: root.scaled(12)
                            paddingRight: root.scaled(12)
                            paddingTop: root.scaled(4)
                            text: modelData.display
                            textColor: selected ? ColorsService.m3Colors.m3OnSecondaryContainer : ColorsService.m3Colors.m3OnSurfaceVariant
                            textSize: root.scaled(Appearance.fonts.size.small)
                            onClicked: {
                                root.brightnessTargetId = modelData.value;
                                root.interactionCompleted();
                            }
                        }
                    }
                }

                // Brightness Slider Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.scaled(Appearance.spacing.small)

                    Icon {
                        color: ColorsService.m3Colors.m3Primary
                        font.pixelSize: root.scaled(Appearance.fonts.size.large)
                        themedIcon: root.activeBrightnessValue <= 30 ? IconMap.brightnessLow : (root.activeBrightnessValue <= 70 ? IconMap.brightnessMedium : IconMap.brightnessHigh)
                    }

                    StyledSlider {
                        id: brightnessSlider

                        Layout.fillWidth: true
                        activeFocusOnTab: false
                        focus: false
                        from: 5
                        showValuePopup: false
                        to: BrightnessService.maxValue || 100
                        valueHeight: root.scaled(StyledSlider.ContainerSize.S)
                        Component.onCompleted: value = root.activeBrightnessValue
                        onMoved: {
                            const rounded = Math.round(value);
                            if (root.multiDisplay && root.brightnessTargetId === "")
                                BrightnessService.setBrightnessAll(rounded);
                            else if (root.brightnessTargetId !== "")
                                BrightnessService.setBrightnessForDisplay(root.brightnessTargetId, rounded);
                            else
                                BrightnessService.setBrightness(rounded);
                        }
                        onPressedChanged: {
                            root.sliderDragging = pressed;
                            if (!pressed)
                                root.interactionCompleted();
                        }
                    }

                    StyledText {
                        Layout.preferredWidth: root.scaled(36)
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: root.scaled(Appearance.fonts.size.small)
                        horizontalAlignment: Text.AlignRight
                        text: `${Math.round(brightnessSlider.pressed ? brightnessSlider.value : root.activeBrightnessValue)}%`
                    }
                }
            }
        }
    }
}
