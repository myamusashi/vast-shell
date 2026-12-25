pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell.Networking

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog
import qs.Components.Menu
import qs.Core.Configs
import qs.Core.Utils
import qs.Components.Input
import qs.Services.Notifications
import qs.Services.Theme

import "../../Components"

Item {
    id: root

    required property Network network

    readonly property var     activeSettings: {
        const list = root.settingsList;
        if (list.length === 0)
            return null;
        const clamped = Math.max(0, Math.min(root.selectedProfileIndex, list.length - 1));
        return list[clamped];
    }
    readonly property var     bandModel: [
        {
            display: qsTr("Automatic"),
            value: ""
        },
        {
            display: qsTr("2.4 GHz (bg)"),
            value: "bg"
        },
        {
            display: qsTr("5 GHz (a)"),
            value: "a"
        }
    ]
    readonly property bool    isWired: root.network !== null && root.network.device !== null && root.network.device.type === DeviceType.Wired
    readonly property bool    isWireless: root.network !== null && root.network.device !== null && root.network.device.type === DeviceType.Wifi
    readonly property var     macModeModel: [
        {
            display: qsTr("Default"),
            value: ""
        },
        {
            display: qsTr("Preserve"),
            value: "preserve"
        },
        {
            display: qsTr("Permanent"),
            value: "permanent"
        },
        {
            display: qsTr("Random"),
            value: "random"
        },
        {
            display: qsTr("Stable"),
            value: "stable"
        }
    ]
    readonly property var     meteredModel: [
        {
            display: qsTr("Automatic"),
            value: 0
        },
        {
            display: qsTr("Yes (Metered)"),
            value: 1
        },
        {
            display: qsTr("No (Unmetered)"),
            value: 2
        }
    ]
    readonly property var     profileModel: {
        const list  = root.settingsList;
        const items = [];
        for (let index = 0; index < list.length; index++) {
            items.push({
                display: NetworkSettingsUtils.profileDisplayName(list[index], index),
                value: index
            });
        }
        return items;
    }
    readonly property var     settingsList: root.network ? (root.network.nmSettings ?? []) : []

    property bool             autoconnectEnabled: true
    property string           autoconnectPriority: "0"
    property bool             autoNegotiate: false
    property bool             clearSecretsDialogOpen: false
    property string           clonedMacAddress: ""
    property string           connectionName: ""
    property string           connectionUuid: ""
    property bool             discardDialogOpen: false
    property bool             forgetDialogOpen: false
    property bool             hasUnsavedChanges: false
    property bool             hiddenNetwork: false
    property string           interfaceName: ""
    property bool             loadingProfile: false
    property string           maximumTransmissionUnit: ""
    property int              meteredMode: 0
    property var              originalState: null
    property string           passwordText: ""
    property bool             pendingReconnectAfterDisconnect: false
    property bool             pendingReconnectAfterSave: false
    property int              selectedProfileIndex: 0
    property bool             supportsPsk: false
    property string           validationError: ""
    property string           wirelessBand: ""

    signal                    backRequested

    function                  currentFormState() {
        return {
            connection: {
                id: root.connectionName,
                uuid: root.connectionUuid,
                autoconnect: root.autoconnectEnabled,
                autoconnectPriority: root.autoconnectPriority,
                metered: root.meteredMode,
                interfaceName: root.interfaceName
            },
            wifi: {
                band: root.wirelessBand,
                hidden: root.hiddenNetwork,
                clonedMacAddress: root.clonedMacAddress,
                supportsPsk: root.supportsPsk,
                password: root.passwordText
            },
            ethernet: {
                autoNegotiate: root.autoNegotiate,
                mtu: root.maximumTransmissionUnit,
                clonedMacAddress: root.clonedMacAddress
            },
            ipv4: ipv4Card.toConfig(),
            ipv6: ipv6Card.toConfig()
        };
    }

    function                  loadActiveProfile(): void {
        if (!root.activeSettings)
            return;
        root.loadingProfile          = true;
        const state                  = NetworkSettingsUtils.readFormState(root.activeSettings, root.isWireless);
        root.originalState           = state;
        root.connectionName          = state.connection.id;
        root.connectionUuid          = state.connection.uuid;
        root.autoconnectEnabled      = state.connection.autoconnect;
        root.autoconnectPriority     = state.connection.autoconnectPriority;
        root.meteredMode             = state.connection.metered;
        root.interfaceName           = state.connection.interfaceName;
        root.wirelessBand            = state.wifi.band;
        root.hiddenNetwork           = state.wifi.hidden;
        root.supportsPsk             = state.wifi.supportsPsk;
        root.passwordText            = "";
        root.autoNegotiate           = state.ethernet.autoNegotiate;
        root.maximumTransmissionUnit = state.ethernet.mtu;
        root.clonedMacAddress        = root.isWireless ? state.wifi.clonedMacAddress : state.ethernet.clonedMacAddress;
        ipv4Card.loadConfig(state.ipv4);
        ipv6Card.loadConfig(state.ipv6);
        root.validationError   = "";
        root.hasUnsavedChanges = false;
        root.loadingProfile    = false;
    }

    function                  markEdited(): void {
        if (root.loadingProfile)
            return;
        root.validationError   = "";
        root.hasUnsavedChanges = !NetworkSettingsUtils.statesEqual(root.originalState, root.currentFormState(), root.isWireless);
    }

    function                  requestBack(): void {
        if (root.hasUnsavedChanges)
            root.discardDialogOpen = true;
        else
            root.backRequested();
    }

    function                  saveProfile(reconnectAfterSave: bool): void {
        if (!root.activeSettings)
            return;

        const editedState = root.currentFormState();
        const validation  = NetworkSettingsUtils.validateFormState(editedState, root.isWireless);
        if (!validation.valid) {
            root.validationError = validation.error;
            return;
        }

        if (NetworkSettingsUtils.statesEqual(root.originalState, editedState, root.isWireless)) {
            root.hasUnsavedChanges = false;
            return;
        }

        if (!NetworkSettingsUtils.writePatch(root.activeSettings, root.originalState, editedState, root.isWireless))
            return;

        root.passwordText                    = "";
        root.originalState                   = root.currentFormState();
        root.validationError                 = "";
        root.hasUnsavedChanges               = false;
        root.pendingReconnectAfterSave       = reconnectAfterSave && root.network !== null;
        root.pendingReconnectAfterDisconnect = false;

        if (reconnectAfterSave && root.network)
            ToastService.show(qsTr("Saved and reconnecting \"%1\".").arg(root.connectionName), qsTr("Network"), "wifi", 3000);
        else
            ToastService.show(qsTr("Saved connection \"%1\".").arg(root.connectionName), qsTr("Network"), "wifi", 3000);
    }

    Layout.fillHeight: true
    Layout.fillWidth: true
    Component.onCompleted: root.loadActiveProfile()
    onActiveSettingsChanged: {
        root.pendingReconnectAfterSave       = false;
        root.pendingReconnectAfterDisconnect = false;
        if (!root.activeSettings)
            root.backRequested();
        else
            root.loadActiveProfile();
    }

    Connections {

        function onKnownChanged(): void {
            if (!root.network.known)
                root.backRequested();
        }

        function onNmSettingsChanged(): void {
            if (root.settingsList.length === 0) {
                root.backRequested();
                return;
            }
            if (root.selectedProfileIndex >= root.settingsList.length)
                root.selectedProfileIndex = 0;
        }

        function onStateChanged(): void {
            if (!root.pendingReconnectAfterDisconnect)
                return;
            if (root.network.state === ConnectionState.Disconnected && root.activeSettings) {
                root.pendingReconnectAfterDisconnect = false;
                root.network.connectWithSettings(root.activeSettings);
            }
        }

        enabled: root.network !== null
        target: root.network
    }

    Connections {

        function onSettingsChanged(): void {
            if (!root.hasUnsavedChanges)
                root.loadActiveProfile();
            if (!root.pendingReconnectAfterSave)
                return;
            root.pendingReconnectAfterSave = false;
            if (!root.network || !root.activeSettings)
                return;
            if (root.network.connected) {
                root.pendingReconnectAfterDisconnect = true;
                root.network.disconnect();
            } else {
                root.network.connectWithSettings(root.activeSettings);
            }
        }

        enabled: root.activeSettings !== null
        ignoreUnknownSignals: true
        target: root.activeSettings
    }

    ConfirmDialog {
        active: root.discardDialogOpen
        bodyText: qsTr("You have unsaved changes for \"%1\". Discard them and go back?").arg(root.connectionName || root.network.name)
        cancelText: qsTr("Keep Editing")
        confirmText: qsTr("Discard")
        title: qsTr("Discard Changes?")
        onAccepted: {
            root.discardDialogOpen = false;
            root.backRequested();
        }
        onRejected: root.discardDialogOpen = false
    }

    ConfirmDialog {
        active: root.clearSecretsDialogOpen
        bodyText: qsTr("Clear all saved passwords and secrets for \"%1\"? You may be prompted to re-enter them when reconnecting.").arg(root.connectionName || root.network.name)
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Clear Secrets")
        title: qsTr("Clear Saved Secrets?")
        onAccepted: {
            root.clearSecretsDialogOpen = false;
            if (root.activeSettings) {
                root.activeSettings.clearSecrets();
                ToastService.show(qsTr("Cleared saved secrets for \"%1\".").arg(root.connectionName), qsTr("Network"), "lock_open_right", 3000);
            }
        }
        onRejected: root.clearSecretsDialogOpen = false
    }

    ConfirmDialog {
        active: root.forgetDialogOpen
        bodyText: qsTr("Delete the saved NetworkManager profile \"%1\"? This cannot be undone.").arg(root.connectionName || root.network.name)
        cancelText: qsTr("Cancel")
        confirmText: qsTr("Forget")
        title: qsTr("Forget Connection?")
        onAccepted: {
            root.forgetDialogOpen = false;
            if (root.activeSettings)
                root.activeSettings.forget();
            root.backRequested();
        }
        onRejected: root.forgetDialogOpen = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.normal

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            FloatingButton {
                size: "compact"
                backgroundRadius: Appearance.rounding.normal
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.name: "arrow_back"
                tooltipText: qsTr("Back to Network & Internet")
                onClicked: root.requestBack()
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.bold: true
                    font.pixelSize: Math.round(22 * Appearance.fonts.size.scale)
                    text: root.connectionName.length > 0 ? root.connectionName : root.network.name
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.small
                    text: {
                        const typeLabel  = root.isWireless ? qsTr("Wi-Fi") : root.isWired ? qsTr("Wired") : qsTr("Network");
                        const devicePart = root.network.device && root.network.device.name ? ` · ${root.network.device.name}` : "";
                        const uuidPart   = root.connectionUuid.length > 0 ? ` · ${root.connectionUuid}` : "";
                        return typeLabel + devicePart + uuidPart;
                    }
                }
            }

            DropdownField {
                compact: true
                currentValue: root.selectedProfileIndex
                model: root.profileModel
                textRole: "display"
                valueRole: "value"
                visible: root.profileModel.length > 1
                onActivated: index => {
                    root.selectedProfileIndex = index;
                }
            }
        }

        Flickable {
            id: editorFlickable

            Layout.fillHeight: true
            Layout.fillWidth: true
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: editorCardsColumn.implicitHeight
            contentWidth: width
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: editorCardsColumn

                spacing: Appearance.spacing.normal
                width: editorFlickable.width

                SettingsCard {
                    title: qsTr("General")

                    SettingRow {
                        description: qsTr("Display name of this saved NetworkManager profile.")
                        label: qsTr("Connection name:")

                        MaterialTextField {
                            Layout.preferredWidth: 280
                            compact: true
                            outlined: true
                            placeholderText: qsTr("Connection name")
                            text: root.connectionName
                            onTextEdited: {
                                root.connectionName = text;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Automatically activate this profile when available.")
                        label: qsTr("Connect automatically:")

                        SettingsSwitch {
                            checked: root.autoconnectEnabled
                            onToggled: {
                                root.autoconnectEnabled = checked;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Higher values are preferred when multiple profiles can connect (-999 to 999).")
                        label: qsTr("Autoconnect priority:")

                        MaterialTextField {
                            Layout.preferredWidth: 140
                            compact: true
                            outlined: true
                            placeholderText: "0"
                            text: root.autoconnectPriority
                            onTextEdited: {
                                root.autoconnectPriority = text;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Tell applications whether bandwidth is limited on this connection.")
                        label: qsTr("Metered connection:")

                        DropdownField {
                            compact: true
                            currentValue: root.meteredMode
                            model: root.meteredModel
                            textRole: "display"
                            valueRole: "value"
                            onActivated: index => {
                                root.meteredMode = root.meteredModel[index].value;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Optional interface name to restrict this profile to a specific device.")
                        label: qsTr("Bind to interface:")

                        MaterialTextField {
                            Layout.preferredWidth: 280
                            compact: true
                            outlined: true
                            placeholderText: qsTr("Any matching interface")
                            text: root.interfaceName
                            onTextEdited: {
                                root.interfaceName = text;
                                root.markEdited();
                            }
                        }
                    }
                }

                SettingsCard {
                    title: qsTr("Wi-Fi & Security")
                    visible: root.isWireless

                    SettingRow {
                        description: qsTr("Restrict this connection to a specific radio frequency band.")
                        label: qsTr("Band:")

                        DropdownField {
                            compact: true
                            currentValue: root.wirelessBand
                            model: root.bandModel
                            textRole: "display"
                            valueRole: "value"
                            onActivated: index => {
                                root.wirelessBand = root.bandModel[index].value;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Enable if the access point does not broadcast its SSID.")
                        label: qsTr("Hidden network:")

                        SettingsSwitch {
                            checked: root.hiddenNetwork
                            onToggled: {
                                root.hiddenNetwork = checked;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("MAC address policy used when connecting to this network.")
                        label: qsTr("MAC address mode:")

                        DropdownField {
                            compact: true
                            currentValue: root.clonedMacAddress
                            model: root.macModeModel
                            textRole: "display"
                            valueRole: "value"
                            onActivated: index => {
                                root.clonedMacAddress = root.macModeModel[index].value;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Enter a new password to update it. Existing passwords are never displayed.")
                        label: qsTr("Wi-Fi password:")
                        visible: root.supportsPsk

                        StyledTextInput {
                            Layout.preferredHeight: 32
                            fontSize: Appearance.fonts.size.medium
                            Layout.preferredWidth: 280
                            autoFocus: false
                            passwordMode: true
                            placeholderText: qsTr("Leave blank to keep existing")
                            text: root.passwordText
                            toggleButtonVisible: true
                            onTextChanged: {
                                if (root.loadingProfile)
                                    return;
                                root.passwordText = text;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Remove stored credentials from NetworkManager for this profile.")
                        label: qsTr("Saved secrets:")

                        ExtendedFloatingButton {
                            compact: true
                            color: ColorsService.m3Colors.m3SurfaceContainerHigh
                            icon.color: ColorsService.m3Colors.m3OnSurface
                            icon.name: "lock_open_right"
                            outlined: true
                            text: qsTr("Clear Secrets")
                            textColor: ColorsService.m3Colors.m3OnSurface
                            onClicked: root.clearSecretsDialogOpen = true
                        }
                    }
                }

                SettingsCard {
                    title: qsTr("Ethernet")
                    visible: root.isWired

                    SettingRow {
                        description: qsTr("Automatically negotiate link speed and duplex settings.")
                        label: qsTr("Auto-negotiate:")

                        SettingsSwitch {
                            checked: root.autoNegotiate
                            onToggled: {
                                root.autoNegotiate = checked;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("Maximum transmission unit in bytes (leave blank or 0 for automatic).")
                        label: qsTr("MTU:")

                        MaterialTextField {
                            Layout.preferredWidth: 160
                            compact: true
                            outlined: true
                            placeholderText: qsTr("Automatic")
                            text: root.maximumTransmissionUnit
                            onTextEdited: {
                                root.maximumTransmissionUnit = text;
                                root.markEdited();
                            }
                        }
                    }

                    SettingRow {
                        description: qsTr("MAC address policy used on this wired connection.")
                        label: qsTr("MAC address mode:")

                        DropdownField {
                            compact: true
                            currentValue: root.clonedMacAddress
                            model: root.macModeModel
                            textRole: "display"
                            valueRole: "value"
                            onActivated: index => {
                                root.clonedMacAddress = root.macModeModel[index].value;
                                root.markEdited();
                            }
                        }
                    }
                }

                IpConfigCard {
                    id: ipv4Card

                    ipv6Mode: false
                    onConfigEdited: root.markEdited()
                }

                IpConfigCard {
                    id: ipv6Card

                    ipv6Mode: true
                    onConfigEdited: root.markEdited()
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3Error
            font.pixelSize: Appearance.fonts.size.small
            text: root.validationError
            visible: root.validationError.length > 0
            wrapMode: Text.WordWrap
        }

        GridLayout {
            id: editorActions

            readonly property real singleRowWidth: forgetButton.implicitWidth + resetButton.implicitWidth + saveButton.implicitWidth + (reconnectButton.visible ? reconnectButton.implicitWidth + columnSpacing : 0) + 3 * columnSpacing

            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.small
            columns: width >= singleRowWidth ? 5 : 2
            rowSpacing: Appearance.spacing.small

            ExtendedFloatingButton {
                id: forgetButton

                Layout.alignment: Qt.AlignLeft
                compact: true
                color: ColorsService.m3Colors.m3ErrorContainer
                icon.color: ColorsService.m3Colors.m3OnErrorContainer
                icon.name: "delete"
                text: qsTr("Forget")
                textColor: ColorsService.m3Colors.m3OnErrorContainer
                onClicked: root.forgetDialogOpen = true
            }

            Item {
                Layout.fillWidth: true
                visible: editorActions.columns === 5
            }

            ExtendedFloatingButton {
                id: resetButton

                Layout.alignment: Qt.AlignRight
                compact: true
                color: ColorsService.m3Colors.m3SurfaceContainerHigh
                enabled: root.hasUnsavedChanges
                icon.color: ColorsService.m3Colors.m3OnSurface
                icon.name: "restart_alt"
                outlined: true
                text: qsTr("Reset")
                textColor: ColorsService.m3Colors.m3OnSurface
                onClicked: root.loadActiveProfile()
            }

            ExtendedFloatingButton {
                id: reconnectButton

                Layout.alignment: Qt.AlignRight
                compact: true
                color: ColorsService.m3Colors.m3SecondaryContainer
                enabled: root.hasUnsavedChanges
                icon.color: ColorsService.m3Colors.m3OnSecondaryContainer
                icon.name: "refresh"
                text: qsTr("Save && Reconnect")
                textColor: ColorsService.m3Colors.m3OnSecondaryContainer
                visible: root.network.connected
                onClicked: root.saveProfile(true)
            }

            ExtendedFloatingButton {
                id: saveButton

                Layout.alignment: Qt.AlignRight
                compact: true
                color: ColorsService.m3Colors.m3Primary
                enabled: root.hasUnsavedChanges
                icon.color: ColorsService.m3Colors.m3OnPrimary
                icon.name: "check"
                text: qsTr("Save")
                textColor: ColorsService.m3Colors.m3OnPrimary
                onClicked: root.saveProfile(false)
            }
        }
    }
}
