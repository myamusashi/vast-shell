pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Core.Configs
import qs.Components.Input
import qs.Services.Theme

ColumnLayout {
    id: root

    property ListModel addressModel: ListModel {}
    property bool      ipv6Mode: false

    signal             addressesEdited

    function           addEmptyAddress(): void {
        root.addressModel.append({
            address: "",
            prefix: root.ipv6Mode ? "64" : "24"
        });
        root.addressesEdited();
    }

    function           loadAddresses(addresses): void {
        root.addressModel.clear();
        const entries = addresses ?? [];
        for (let index = 0; index < entries.length; index++) {
            root.addressModel.append({
                address: String(entries[index].address ?? ""),
                prefix: String(entries[index].prefix ?? (root.ipv6Mode ? "64" : "24"))
            });
        }
    }

    function           removeAddress(index: int): void {
        if (index < 0 || index >= root.addressModel.count)
            return;
        root.addressModel.remove(index);
        root.addressesEdited();
    }

    function           toAddresses() {
        const result = [];
        for (let index = 0; index < root.addressModel.count; index++) {
            const item = root.addressModel.get(index);
            result.push({
                address: String(item.address ?? ""),
                prefix: String(item.prefix ?? "")
            });
        }
        return result;
    }

    function           updateEntry(index: int, role: string, value: string): void {
        if (index < 0 || index >= root.addressModel.count)
            return;
        const item = root.addressModel.get(index);
        if (item[role] === value)
            return;
        root.addressModel.setProperty(index, role, value);
        root.addressesEdited();
    }

    Layout.fillWidth: true
    spacing: Appearance.spacing.small

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.normal
            font.weight: Font.Medium
            text: qsTr("Static addresses")
        }

        ExtendedFloatingButton {
            color: ColorsService.m3Colors.m3SecondaryContainer
            icon.color: ColorsService.m3Colors.m3OnSecondaryContainer
            icon.name: "add"
            text: qsTr("Add Address")
            textColor: ColorsService.m3Colors.m3OnSecondaryContainer
            onClicked: root.addEmptyAddress()
        }
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        font.pixelSize: Appearance.fonts.size.small
        text: qsTr("No static addresses configured yet. Add at least one address for manual mode.")
        visible: root.addressModel.count === 0
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: root.addressModel
        delegate: RowLayout {
            id: addressRow

            required property string address
            required property int    index
            required property string prefix

            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            MaterialTextField {
                Layout.fillWidth: true
                compact: true
                label: qsTr("IP address")
                outlined: true
                placeholderText: root.ipv6Mode ? "2001:db8::10" : "192.168.1.50"
                text: addressRow.address
                onTextEdited: root.updateEntry(addressRow.index, "address", text)
            }

            MaterialTextField {
                Layout.preferredWidth: 96
                compact: true
                label: qsTr("Prefix")
                outlined: true
                placeholderText: root.ipv6Mode ? "64" : "24"
                text: addressRow.prefix
                onTextEdited: root.updateEntry(addressRow.index, "prefix", text)
            }

            FloatingButton {
                backgroundRadius: Appearance.rounding.normal
                color: "transparent"
                icon.color: ColorsService.m3Colors.m3OnSurfaceVariant
                icon.name: "delete"
                icon.size: Appearance.fonts.size.large * 1.3
                implicitHeight: 32
                implicitWidth: 32
                tooltipText: qsTr("Remove address")
                onClicked: root.removeAddress(addressRow.index)
            }
        }
    }
}
