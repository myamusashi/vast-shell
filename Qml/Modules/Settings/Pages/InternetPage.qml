pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Components.Feedback
import qs.Components.Input
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Services.Notifications
import qs.Services.Theme
import qs.Services.Wifi
import qs.Widgets.Shared

import "../Components"
import "./Internet"

Item {
    id: root

    readonly property bool   canBrowseWifi: WifiService.hasAdapter && WifiService.wifiEnabled && WifiService.wifiHardwareEnabled && !WifiService.isAccessPointMode && WifiService.nmManaged
    readonly property var    filteredAvailableNetworks: root.filterNetworks(WifiService.availableNetworks)
    readonly property var    filteredSavedNetworks: root.filterNetworks(WifiService.savedNetworks)
    readonly property bool   isEditing: editingNetwork !== null
    readonly property string normalizedFilter: root.networkFilterText.trim().toLowerCase()
    readonly property bool   showConnectedInFilter: WifiService.connectedNetwork !== null && (root.normalizedFilter === "" || WifiUtils.displayName(WifiService.connectedNetwork).toLowerCase().indexOf(root.normalizedFilter) !== -1)

    property Network         editingNetwork: null
    property string          networkFilterText: ""
    property WifiNetwork     pendingForgetNetwork: null

    function                 filterNetworks(list) {
        if (root.normalizedFilter === "")
            return list;
        return list.filter(net => WifiUtils.displayName(net).toLowerCase().indexOf(root.normalizedFilter) !== -1);
    }

    function                 revealCard(cardTitle: string): bool {
        if (root.isEditing)
            root.editingNetwork = null;
        return cardRevealer.reveal(cardTitle);
    }

    function                 revealTarget(cardTitle: string, optionLabel: string, cardKey: string, optionKey: string): bool {
        if (root.isEditing)
            root.editingNetwork = null;
        return cardRevealer.revealTarget(cardTitle, optionLabel, cardKey, optionKey);
    }

    function                 syncScannerLease(): void {
        if (root.visible && !root.isEditing)
            WifiService.acquireScanner("settingsInternet");
        else
            WifiService.releaseScanner("settingsInternet");
    }

    Layout.fillHeight: true
    Layout.fillWidth: true
    Component.onCompleted: root.syncScannerLease()
    Component.onDestruction: WifiService.releaseScanner("settingsInternet")
    onIsEditingChanged: root.syncScannerLease()
    onVisibleChanged: root.syncScannerLease()

    WifiPskDialog {
        id: wifiPskDialog
    }

    HiddenWifiDialog {
        id: hiddenWifiDialog
    }

    ConfirmDialog {
        active: root.pendingForgetNetwork !== null
        bodyText: root.pendingForgetNetwork ? qsTr("Forget \"%1\"? You will need to re-enter its password to connect again.").arg(WifiUtils.displayName(root.pendingForgetNetwork)) : ""
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Forget")
        title: qsTr("Forget Wi-Fi Network?")
        onAccepted: {
            const target              = root.pendingForgetNetwork;
            root.pendingForgetNetwork = null;
            if (target) {
                const name = WifiUtils.displayName(target);
                target.forget();
                ToastService.show(qsTr("Forgot \"%1\".").arg(name), qsTr("Wi-Fi"), "delete", 3000);
            }
        }
        onRejected: root.pendingForgetNetwork = null
    }

    CardRevealer {
        id: cardRevealer

        container: contentColumn
        target: pageFlickable
    }

    Loader {
        id: connectionEditorLoader

        active: root.isEditing
        visible: root.isEditing

        anchors {
            fill: parent
            margins: Appearance.margin.large
        }

        sourceComponent: ConnectionEditorView {
            network: root.editingNetwork
            onBackRequested: root.editingNetwork = null
        }
    }

    ColumnLayout {
        spacing: Appearance.spacing.normal
        visible: !root.isEditing

        anchors {
            fill: parent
            margins: Appearance.margin.large
        }

        StyledText {
            Layout.bottomMargin: Appearance.margin.normal
            color: ColorsService.m3Colors.m3OnSurface
            font.bold: true
            font.pixelSize: Appearance.fonts.size.extraLarge
            text: qsTr("Network & Internet")
        }

        Flickable {
            id: pageFlickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: contentColumn.implicitHeight

            ColumnLayout {
                id: contentColumn

                spacing: Appearance.spacing.normal
                width: parent.width

                SettingsCard {
                    searchKeywords: ["Connectivity", "Internet", "Captive Portal", "Offline", "Online"]
                    title: qsTr("Connectivity")

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.normal

                        Rectangle {
                            Layout.preferredHeight: 36
                            Layout.preferredWidth: 36
                            color: {
                                if (WifiService.connectivity === NetworkConnectivity.Full)
                                    return ColorsService.m3Colors.m3PrimaryContainer;
                                if (WifiService.connectivity === NetworkConnectivity.Portal || WifiService.connectivity === NetworkConnectivity.Limited || WifiService.connectivity === NetworkConnectivity.None)
                                    return ColorsService.m3Colors.m3ErrorContainer;
                                return ColorsService.m3Colors.m3SurfaceContainerHigh;
                            }
                            radius: Appearance.rounding.small

                            Icon {
                                anchors.centerIn: parent
                                color: {
                                    if (WifiService.connectivity === NetworkConnectivity.Full)
                                        return ColorsService.m3Colors.m3OnPrimaryContainer;
                                    if (WifiService.connectivity === NetworkConnectivity.Portal || WifiService.connectivity === NetworkConnectivity.Limited || WifiService.connectivity === NetworkConnectivity.None)
                                        return ColorsService.m3Colors.m3OnErrorContainer;
                                    return ColorsService.m3Colors.m3OnSurfaceVariant;
                                }
                                font.pixelSize: Appearance.fonts.size.large
                                themedIcon: WifiService.connectivity === NetworkConnectivity.Full ? IconMap.checkCircle : (WifiService.connectivity === NetworkConnectivity.Portal || WifiService.connectivity === NetworkConnectivity.Limited || WifiService.connectivity === NetworkConnectivity.None) ? IconMap.warning : IconMap.publicIcon
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: WifiUtils.connectivityLabel(WifiService.connectivity)
                            }

                            StyledText {
                                Layout.fillWidth: true
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.small
                                text: {
                                    if (WifiService.connectivity === NetworkConnectivity.Portal)
                                        return qsTr("This network requires browser authentication before internet access is granted.");
                                    if (WifiService.connectivity === NetworkConnectivity.Limited)
                                        return qsTr("Connected to local network, but unable to reach the internet.");
                                    if (WifiService.connectivity === NetworkConnectivity.None)
                                        return qsTr("No active internet route detected.");
                                    if (WifiService.connectedNetwork)
                                        return qsTr("Active Wi-Fi: %1").arg(WifiUtils.displayName(WifiService.connectedNetwork));
                                    if (SystemUsageService.statusWiredInterface === "connected")
                                        return qsTr("Active wired connection on %1").arg(SystemUsageService.wiredInterface);
                                    return qsTr("NetworkManager connectivity status.");
                                }
                                wrapMode: Text.WordWrap
                            }
                        }

                        ExtendedFloatingButton {
                            color: ColorsService.m3Colors.m3Primary
                            icon.color: ColorsService.m3Colors.m3OnPrimary
                            icon.themedIcon: IconMap.openInNew
                            text: qsTr("Sign in")
                            textColor: ColorsService.m3Colors.m3OnPrimary
                            visible: WifiService.connectivity === NetworkConnectivity.Portal
                            onClicked: WifiService.openCaptivePortal()
                        }

                        FloatingButton {
                            backgroundRadius: Appearance.rounding.small
                            buttonEnabled: WifiService.canCheckConnectivity && !WifiService.checkingConnectivity
                            color: ColorsService.m3Colors.m3SurfaceContainerHigh
                            icon.color: ColorsService.m3Colors.m3OnSurface
                            icon.themedIcon: IconMap.refresh
                            implicitHeight: 34
                            implicitWidth: 34
                            spinning: WifiService.checkingConnectivity
                            tooltipText: qsTr("Check connectivity")
                            visible: WifiService.canCheckConnectivity
                            onClicked: WifiService.checkConnectivity()
                        }
                    }

                    SettingRow {
                        description: qsTr("Periodically probe internet reachability and detect captive portals.")
                        label: qsTr("Connectivity checking:")
                        visible: WifiService.canCheckConnectivity

                        StyledSwitch {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 52
                            checked: WifiService.connectivityCheckEnabled
                            onToggled: WifiService.setConnectivityCheckEnabled(checked)
                        }
                    }
                }

                SettingsCard {
                    searchKeywords: ["IPv4", "IPv6", "DNS", "Static IP", "Hidden network", "SSID", "Adapter"]
                    title: qsTr("Wi-Fi")

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Error
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("NetworkManager backend is unavailable.")
                        visible: Networking.backend === NetworkBackendType.None
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Error
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("No Wi-Fi adapter found. Check that wireless hardware is present and drivers are loaded.")
                        visible: Networking.backend !== NetworkBackendType.None && !WifiService.hasAdapter
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Error
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("Wi-Fi is disabled by hardware switch or rfkill. Unblock it with: rfkill unblock wifi")
                        visible: WifiService.hasAdapter && !WifiService.wifiHardwareEnabled
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Error
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("Adapter %1 is currently unmanaged by NetworkManager.").arg(WifiService.activeDevice ? WifiService.activeDevice.name : "")
                        visible: WifiService.hasAdapter && !WifiService.nmManaged
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Primary
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("Adapter %1 is currently in Access Point (Hotspot) mode. Stop Hotspot below to connect to Wi-Fi networks.").arg(WifiService.activeDevice ? WifiService.activeDevice.name : "")
                        visible: WifiService.isAccessPointMode
                        wrapMode: Text.WordWrap
                    }

                    SettingRow {
                        description: qsTr("Turn Wi-Fi scanning and connections on or off.")
                        label: qsTr("Enable Wi-Fi:")

                        StyledSwitch {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 52
                            checked: WifiService.wifiEnabled
                            enabled: WifiService.canToggleWifi
                            onToggled: WifiService.setWifiEnabled(checked)
                        }
                    }

                    SettingRow {
                        description: qsTr("Choose which wireless interface to manage.")
                        label: qsTr("Wi-Fi adapter:")
                        visible: WifiService.wifiDevices.length > 1

                        DropdownField {
                            currentValue: WifiService.activeDevice ? WifiService.activeDevice.name : ""
                            model: WifiService.adapterModel
                            textRole: "display"
                            valueRole: "value"
                            onActivated: index => {
                                const entry = WifiService.adapterModel[index];
                                if (entry)
                                    WifiService.selectedDeviceName = entry.value;
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Automatically reconnect this adapter to known networks.")
                        label: qsTr("Autoconnect:")
                        visible: WifiService.hasAdapter && WifiService.wifiHardwareEnabled

                        StyledSwitch {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 52
                            checked: WifiService.activeDevice?.autoconnect ?? false
                            onToggled: WifiService.setAutoconnect(checked)
                        }
                    }

                    StyledRect {
                        Layout.fillWidth: true
                        color: Qt.alpha(ColorsService.m3Colors.m3SurfaceContainerHigh, 0.6)
                        implicitHeight: detailsLayout.implicitHeight + Appearance.margin.normal * 2
                        radius: Appearance.rounding.normal
                        visible: WifiService.hasAdapter

                        ColumnLayout {
                            id: detailsLayout

                            anchors.fill: parent
                            anchors.margins: Appearance.margin.normal
                            spacing: Appearance.spacing.small

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.spacing.small

                                StyledText {
                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurface
                                    font.pixelSize: Appearance.fonts.size.small
                                    font.weight: Font.DemiBold
                                    text: WifiService.connectedNetwork ? qsTr("Active connection details") : qsTr("Adapter details")
                                }

                                FloatingButton {
                                    backgroundRadius: Appearance.rounding.small
                                    buttonEnabled: !WifiService.detailsRefreshing
                                    color: "transparent"
                                    icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    icon.size: 16
                                    icon.themedIcon: IconMap.refresh
                                    implicitHeight: 24
                                    implicitWidth: 24
                                    spinning: WifiService.detailsRefreshing
                                    tooltipText: qsTr("Refresh connection details")
                                    visible: WifiService.connectedNetwork !== null
                                    onClicked: WifiService.refreshDetails()
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columnSpacing: Appearance.spacing.large
                                columns: 2
                                rowSpacing: Math.round(Appearance.spacing.small * 0.6)

                                DetailCell {
                                    label: qsTr("Interface")
                                    value: WifiService.activeDevice?.name ?? "—"
                                }

                                DetailCell {
                                    label: qsTr("Hardware address")
                                    value: WifiService.activeDevice?.address || "—"
                                }

                                DetailCell {
                                    label: qsTr("Band & channel")
                                    value: WifiService.band !== "" ? (WifiService.channel > 0 ? qsTr("%1 · Ch %2 (%3 MHz)").arg(WifiService.band).arg(WifiService.channel).arg(WifiService.frequencyMhz) : WifiService.band) : "—"
                                    visible: WifiService.connectedNetwork !== null
                                }

                                DetailCell {
                                    label: qsTr("Link speed")
                                    value: WifiService.bitrateMbps > 0 ? qsTr("%1 Mbps").arg(WifiService.bitrateMbps) : "—"
                                    visible: WifiService.connectedNetwork !== null
                                }

                                DetailCell {
                                    label: qsTr("IPv4 address")
                                    value: WifiService.ipv4Address || "—"
                                    visible: WifiService.connectedNetwork !== null
                                }

                                DetailCell {
                                    label: qsTr("IPv4 gateway")
                                    value: WifiService.ipv4Gateway || "—"
                                    visible: WifiService.connectedNetwork !== null && WifiService.ipv4Gateway !== ""
                                }

                                DetailCell {
                                    label: qsTr("IPv6 address")
                                    value: WifiService.ipv6Address || "—"
                                    visible: WifiService.connectedNetwork !== null && WifiService.ipv6Address !== ""
                                }

                                DetailCell {
                                    label: qsTr("DNS servers")
                                    value: {
                                        const servers = WifiService.ipv4Dns.concat(WifiService.ipv6Dns);
                                        return servers.length > 0 ? servers.join(", ") : "—";
                                    }
                                    visible: WifiService.connectedNetwork !== null
                                }

                                DetailCell {
                                    label: qsTr("BSSID")
                                    value: WifiService.bssid || "—"
                                    visible: WifiService.connectedNetwork !== null && WifiService.bssid !== ""
                                }

                                DetailCell {
                                    label: qsTr("Downloaded today")
                                    value: SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessDownloadUsage)
                                    visible: WifiService.connectedNetwork !== null
                                }
                            }
                        }
                    }

                    Progress {
                        Layout.fillWidth: true
                        condition: WifiService.isScanning
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small
                        visible: root.canBrowseWifi

                        MaterialTextField {
                            Layout.fillWidth: true
                            compact: true
                            outlined: true
                            placeholderText: qsTr("Filter Wi-Fi networks…")
                            text: root.networkFilterText
                            onTextEdited: root.networkFilterText = text
                        }

                        FloatingButton {
                            backgroundRadius: Appearance.rounding.small
                            color: "transparent"
                            icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                            icon.size: 18
                            icon.themedIcon: IconMap.close
                            implicitHeight: 32
                            implicitWidth: 32
                            tooltipText: qsTr("Clear filter")
                            visible: root.networkFilterText !== ""
                            onClicked: root.networkFilterText = ""
                        }

                        ExtendedFloatingButton {
                            color: ColorsService.m3Colors.m3SurfaceContainerHigh
                            icon.color: ColorsService.m3Colors.m3OnSurface
                            icon.themedIcon: IconMap.wifiAdd
                            outlined: true
                            text: qsTr("Join Hidden")
                            textColor: ColorsService.m3Colors.m3OnSurface
                            onClicked: hiddenWifiDialog.show()
                        }

                        FloatingButton {
                            backgroundRadius: Appearance.rounding.small
                            color: ColorsService.m3Colors.m3SurfaceContainerHigh
                            icon.color: ColorsService.m3Colors.m3OnSurface
                            icon.size: 18
                            icon.themedIcon: IconMap.refresh
                            implicitHeight: 34
                            implicitWidth: 34
                            spinning: WifiService.isScanning
                            tooltipText: qsTr("Rescan Wi-Fi networks")
                            onClicked: WifiService.rescan()
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Turn on Wi-Fi to view and connect to nearby networks.")
                        visible: WifiService.hasAdapter && WifiService.wifiHardwareEnabled && WifiService.nmManaged && !WifiService.isAccessPointMode && !WifiService.wifiEnabled
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            if (root.normalizedFilter !== "")
                                return qsTr("No networks match \"%1\".").arg(root.networkFilterText.trim());
                            return WifiService.isScanning ? qsTr("Scanning for Wi-Fi networks…") : qsTr("No Wi-Fi networks found.");
                        }
                        visible: root.canBrowseWifi && !root.showConnectedInFilter && root.filteredSavedNetworks.length === 0 && root.filteredAvailableNetworks.length === 0
                        wrapMode: Text.WordWrap
                    }

                    Loader {
                        Layout.fillWidth: true
                        active: root.canBrowseWifi && root.showConnectedInFilter
                        visible: active
                        sourceComponent: WifiNetworkRow {
                            bandText: WifiService.band
                            connectivity: WifiService.connectivity
                            linkSpeedMbps: WifiService.bitrateMbps
                            network: WifiService.connectedNetwork
                            showEditAction: true
                            showForgetAction: true
                            onConnectRequested: target => WifiService.connectNetwork(target, net => wifiPskDialog.show(net))
                            onDisconnectRequested: target => target.disconnect()
                            onEditRequested: target => root.editingNetwork = target
                            onForgetRequested: target => root.pendingForgetNetwork = target
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.topMargin: Appearance.spacing.small
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: qsTr("Saved networks")
                        visible: root.canBrowseWifi && root.filteredSavedNetworks.length > 0
                    }

                    Repeater {
                        model: ScriptModel {
                            objectProp: "name"
                            values: root.canBrowseWifi ? root.filteredSavedNetworks : []
                        }
                        delegate: WifiNetworkRow {
                            id: settingsSavedRow

                            required property WifiNetwork modelData

                            network: modelData
                            showEditAction: true
                            showForgetAction: true
                            onConnectRequested: target => WifiService.connectNetwork(target, net => wifiPskDialog.show(net))
                            onDisconnectRequested: target => target.disconnect()
                            onEditRequested: target => root.editingNetwork = target
                            onForgetRequested: target => root.pendingForgetNetwork = target

                            Connections {

                                function onConnectionFailed(reason) {
                                    WifiService.notifyConnectionFailed(settingsSavedRow.modelData, reason, net => wifiPskDialog.show(net), wifiPskDialog.network === settingsSavedRow.modelData);
                                }

                                target: settingsSavedRow.modelData
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.topMargin: Appearance.spacing.small
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        font.weight: Font.DemiBold
                        text: qsTr("Available networks")
                        visible: root.canBrowseWifi && root.filteredAvailableNetworks.length > 0
                    }

                    Repeater {
                        model: ScriptModel {
                            objectProp: "name"
                            values: root.canBrowseWifi ? root.filteredAvailableNetworks : []
                        }
                        delegate: WifiNetworkRow {
                            id: settingsAvailableRow

                            required property WifiNetwork modelData

                            network: modelData
                            showEditAction: true
                            showForgetAction: true
                            onConnectRequested: target => WifiService.connectNetwork(target, net => wifiPskDialog.show(net))
                            onDisconnectRequested: target => target.disconnect()
                            onEditRequested: target => root.editingNetwork = target
                            onForgetRequested: target => root.pendingForgetNetwork = target

                            Connections {

                                function onConnectionFailed(reason) {
                                    WifiService.notifyConnectionFailed(settingsAvailableRow.modelData, reason, net => wifiPskDialog.show(net), wifiPskDialog.network === settingsAvailableRow.modelData);
                                }

                                target: settingsAvailableRow.modelData
                            }
                        }
                    }
                }

                WiredDeviceCard {
                    onEditRequested: targetNetwork => root.editingNetwork = targetNetwork
                }

                SettingsCard {
                    title: qsTr("Hotspot")

                    Progress {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        condition: HotspotService.status === HotspotService.Status.Starting || HotspotService.status === HotspotService.Status.Stopping
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Error
                        text: HotspotService.errorMessage
                        visible: HotspotService.errorMessage !== ""
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.small
                        text: qsTr("Starting a hotspot on %1 will disconnect your current Wi-Fi connection.").arg(HotspotService.hotspotInterface)
                        visible: !HotspotService.isActive && HotspotService.hotspotInterface !== "" && WifiService.connectedNetwork !== null && WifiService.activeDevice !== null && WifiService.activeDevice.name === HotspotService.hotspotInterface
                        wrapMode: Text.WordWrap
                    }

                    SettingRow {
                        description: qsTr("Toggle Wi-Fi hotspot and internet sharing.")
                        label: qsTr("Enable hotspot & sharing internet:")

                        StyledSwitch {
                            Layout.alignment: Qt.AlignRight
                            checked: HotspotService.isActive
                            enabled: HotspotService.hotspotInterface !== "" && HotspotService.status !== HotspotService.Status.Starting && HotspotService.status !== HotspotService.Status.Stopping
                            onToggled: HotspotService.toggle()
                        }
                    }

                    GridLayout {
                        columns: 2

                        SettingRow {
                            description: qsTr("SSID broadcast name for the hotspot.")
                            label: qsTr("Hotspot name (SSID):")

                            MaterialTextField {
                                enabled: !HotspotService.isActive
                                opacity: enabled ? 1.0 : 0.5
                                placeholderText: qsTr("Default: Quickshell")
                                text: HotspotService.ssid
                                onTextChanged: HotspotService.ssid = text
                            }
                        }

                        SettingRow {
                            description: qsTr("Password required to join the hotspot.")
                            label: qsTr("Hotspot password:")

                            StyledTextInput {
                                enabled: !HotspotService.isActive
                                opacity: enabled ? 1.0 : 0.5
                                passwordMode: true
                                placeholderText: qsTr("Default: password123")
                                text: HotspotService.password
                                toggleButtonVisible: true
                                onTextChanged: HotspotService.password = text
                            }
                        }

                        SettingRow {
                            description: qsTr("Network interface used for hotspot sharing.")
                            label: qsTr("Hotspot interface:")

                            MaterialTextField {
                                enabled: false
                                opacity: 0.7
                                placeholderText: qsTr("Default: %1").arg(HotspotService.hotspotInterface || qsTr("none detected"))
                                text: HotspotService.hotspotInterface
                            }
                        }

                        SettingRow {
                            description: qsTr("Wi-Fi frequency band for the hotspot.")
                            label: qsTr("Wi-Fi band:")

                            SplitButton {
                                readonly property int selectedIndex: HotspotService.band === "a" ? 1 : 0

                                currentIndex: selectedIndex
                                enabled: !HotspotService.isActive
                                icon.name: "graphic_eq"
                                model: [
                                    {
                                        display: "bg (2.4 GHz)"
                                    },
                                    {
                                        display: "a (5 GHz)"
                                    }
                                ]
                                opacity: enabled ? 1.0 : 0.5
                                text: model[selectedIndex]?.display ?? "bg (2.4 GHz)"
                                textRole: "display"
                                onMenuItemActivated: index => HotspotService.band = index === 0 ? "bg" : "a"
                            }
                        }
                    }

                    ExtendedFloatingButton {
                        Layout.alignment: Qt.AlignRight
                        color: ColorsService.m3Colors.m3Primary
                        enabled: HotspotService.hotspotInterface !== "" && HotspotService.status !== HotspotService.Status.Starting && HotspotService.status !== HotspotService.Status.Stopping
                        text: HotspotService.isActive ? qsTr("Apply && Restart") : qsTr("Start Hotspot")
                        textColor: ColorsService.m3Colors.m3OnPrimary
                        onClicked: HotspotService.restart()
                    }
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }
    }

    component DetailCell: ColumnLayout {
        id: detailCell

        required property string label
        required property string value

        Layout.fillWidth: true
        spacing: 2

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.small
            text: detailCell.label
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            elide: Text.ElideRight
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            text: detailCell.value
        }
    }
}
