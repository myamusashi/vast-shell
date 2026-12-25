pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog.FileDialog
import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Components.Input
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: root

    SettingsCard {
        title: qsTr("Color System")

        SettingRow {
            description: qsTr("Auto follows the brightness of your wallpaper.")
            label: qsTr("Color Mode")

            ConnectedButtonGroup {
                readonly property int selectedIndex: model.findIndex(entry => entry.id === ColorsService.configuredMode)

                compact: true
                currentIndex: selectedIndex
                model: [
                    {
                        id: "dark",
                        label: qsTr("Dark")
                    },
                    {
                        id: "light",
                        label: qsTr("Light")
                    },
                    {
                        id: "auto",
                        label: qsTr("Auto")
                    }
                ]
                onClicked: index => {
                    const chosen = model[index]?.id;
                    if (!chosen)
                        return;
                    Configs.colors.colorMode = chosen;
                    if (chosen !== "auto")
                        Configs.colors.isDarkMode = chosen === "dark";
                }
            }
        }

        SettingsGrid {

            SettingRow {
                description: qsTr("Infuse dark and light surfaces with the wallpaper's primary color.")
                label: qsTr("Tinted Surfaces")

                SettingsSwitch {
                    checked: Configs.colors.tintedSurfaces
                    onCheckedChanged: Configs.colors.tintedSurfaces = checked
                }
            }

            SettingRow {
                description: qsTr("Load colors from a custom JSON file and override the generated palette.")
                label: qsTr("Use Static Colors")

                SettingsSwitch {
                    checked: Configs.colors.useStaticColors
                    onCheckedChanged: Configs.colors.useStaticColors = checked
                }
            }
        }

        SettingRow {
            searchKey: "Static Colors Path"
            searchKeywords: ["Static Colors Path"]
            label: qsTr("Color file")

            MaterialTextField {
                id: staticColorsPathField

                compact: true
                Layout.preferredWidth: 280
                text: Configs.colors.staticColorsPath
                onEditingFinished: Configs.colors.staticColorsPath = text

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        staticColorsPathField.forceActiveFocus();
                        staticColorsFileDialog.openFileDialog();
                    }
                }
            }

            FileDialog {
                id: staticColorsFileDialog

                nameFilters: ["*.json"]
                showHidden: true
                onFileSelected: path => Configs.colors.staticColorsPath = path
            }
        }

        SettingRow {
            label: qsTr("Material Scheme")

            SplitButton {
                readonly property int selectedIndex: model.findIndex(entry => entry.display === Configs.colors.scheme)

                compact: true
                currentIndex: selectedIndex
                icon.name: "format_color_fill"
                model: ["vibrant", "tonal-spot", "expressive", "monochrome", "rainbow", "fruit-salad", "neutral", "fidelity", "content"].map(name => ({
                            display: name
                        }))
                text: model[selectedIndex]?.display ?? Configs.colors.scheme
                textRole: "display"
                onMenuItemActivated: index => Configs.colors.scheme = model[index].display
            }
        }
    }

    SettingsCard {
        title: qsTr("Typography System")

        SettingRow {
            label: qsTr("Sans Serif Font")

            FontPicker {
                Layout.preferredWidth: 250
                searchField: Appearance.fonts.family.sans
                onConfigChanged: value => Appearance.fonts.family.sans = value
            }
        }

        SettingRow {
            label: qsTr("Monospace Font")

            FontPicker {
                Layout.preferredWidth: 250
                searchField: Appearance.fonts.family.mono
                onConfigChanged: value => Appearance.fonts.family.mono = value
            }
        }

        SettingRow {
            label: qsTr("Nerd Font")

            FontPicker {
                Layout.preferredWidth: 250
                searchField: Appearance.fonts.family.nerd
                onConfigChanged: value => Appearance.fonts.family.nerd = value
            }
        }

        SettingRow {
            searchKey: "Font Size Scale"
            searchKeywords: ["Font Size Scale"]
            label: qsTr("Text size")

            SettingsValueSlider {
                displayScale: 100
                suffix: "%"
                from: 0.1
                snapEnabled: true
                stepSize: 0.1
                to: 2.0
                value: Appearance.fonts.size.scale
                onMoved: Appearance.fonts.size.scale = value
            }
        }
    }

    SettingsCard {
        id: iconCard

        readonly property var samples: ["settings", "search", "lock", "wifi", "mic", "music_note", "folder", "volume_up", "refresh", "power", "palette", "delete"]

        title: qsTr("Icons")

        SettingRow {
            label: qsTr("Icon Set")

            RowLayout {
                spacing: Appearance.spacing.smaller

                ConnectedButtonGroup {
                    readonly property int selectedIndex: model.findIndex(entry => entry.id === IconFonts.type)

                    compact: true
                    Layout.alignment: Qt.AlignHCenter
                    currentIndex: selectedIndex
                    model: IconFonts.availableSets.map(entry => {
                        return {
                            id: entry.id,
                            label: entry.display
                        };
                    })
                    onClicked: index => Appearance.icons.type = model[index]?.id ?? Appearance.icons.type
                }

                FloatingButton {
                    size: "compact"
                    color: "transparent"
                    icon.name: "refresh"
                    tooltipText: qsTr("Reload icon fonts")
                    onClicked: IconFonts.reload()
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.normal
            text: qsTr("Rendering with \"%1\"%2%3.").arg(IconFonts.activeFamily).arg(IconFonts.isLoaded(IconFonts.type) ? qsTr(" (registered)") : qsTr(" (system font)")).arg(IconFonts.isAvailable(IconFonts.type) ? "" : qsTr(" Font file not found."))
        }

        Flow {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                color: ColorsService.m3Colors.m3Primary
                font.bold: true
                font.pixelSize: Appearance.fonts.size.normal
                text: IconFonts.activeSet.display
            }

            Repeater {
                model: iconCard.samples
                delegate: Icon {
                    required property string modelData

                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.larger
                    icon: modelData
                    // type follows the selection, same as every other icon in the shell
                }
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: qsTr("%1 px corners · %2 px spacing").arg(Appearance.rounding.normal).arg(Appearance.spacing.normal)
        title: qsTr("Shapes & Layout")

        SettingRow {
            searchKey: "UI Corner Roundness (Normal)"
            searchKeywords: ["UI Corner Roundness (Normal)"]
            label: qsTr("Corner radius")

            SettingsValueSlider {
                suffix: " px"
                from: 0
                stepSize: 1
                to: 50
                value: Appearance.rounding.normal
                onMoved: Appearance.rounding.normal = value
            }
        }

        SettingRow {
            searchKey: "Element Spacing (Normal)"
            searchKeywords: ["Element Spacing (Normal)"]
            label: qsTr("Spacing")

            SettingsValueSlider {
                suffix: " px"
                from: 0
                stepSize: 1
                to: 50
                value: Appearance.spacing.normal
                onMoved: Appearance.spacing.normal = value
            }
        }

        SettingRow {
            searchKey: "Padding (Normal)"
            searchKeywords: ["Padding (Normal)"]
            label: qsTr("Padding")

            SettingsValueSlider {
                suffix: " px"
                from: 0
                stepSize: 1
                to: 50
                value: Appearance.padding.normal
                onMoved: Appearance.padding.normal = value
            }
        }

        SettingRow {
            searchKey: "Margin (Normal)"
            searchKeywords: ["Margin (Normal)"]
            label: qsTr("Margin")

            SettingsValueSlider {
                suffix: " px"
                from: 0
                stepSize: 1
                to: 50
                value: Appearance.margin.normal
                onMoved: Appearance.margin.normal = value
            }
        }
    }

    SettingsCard {
        collapsible: true
        summary: qsTr("%1 · %2×").arg(Appearance.animations.scheme === "standard" ? qsTr("Standard") : qsTr("Expressive")).arg(Appearance.animations.durations.scale)
        title: qsTr("Motion & Animation")

        SettingRow {
            description: qsTr("Expressive uses playful spring physics; Standard settles crisply with minimal bounce.")
            searchKey: "Motion Scheme"
            searchKeywords: ["Motion Scheme", "Expressive", "Standard", "Spring"]
            label: qsTr("Motion scheme")

            ConnectedButtonGroup {
                readonly property int selectedIndex: Appearance.animations.scheme === "standard" ? 1 : 0

                compact: true
                currentIndex: selectedIndex
                model: [
                    {
                        id: "expressive",
                        label: qsTr("Expressive")
                    },
                    {
                        id: "standard",
                        label: qsTr("Standard")
                    }
                ]
                onClicked: index => {
                    const chosen = model[index]?.id;
                    if (chosen)
                        Appearance.animations.scheme = chosen;
                }
            }
        }

        SettingRow {
            description: qsTr("Higher values slow down animations.")
            searchKey: "Animation Durations Scale"
            searchKeywords: ["Animation Durations Scale"]
            label: qsTr("Animation duration")

            SettingsValueSlider {
                suffix: "×"
                from: 1
                snapEnabled: true
                stepSize: 1
                to: 5
                value: Appearance.animations.durations.scale
                onMoved: Appearance.animations.durations.scale = value
            }
        }
    }

    component FontPicker: Item {
        id: fontPicker

        property string configValue
        property var    filteredModel: {
            if (!popupLoader.active)
                return [];
            const query  = searchText.toLowerCase();
            const result = [];
            if (!query)
                result.push({
                    name: "",
                    index: -1
                });
            for (let i = 0; i < FontListService.fontListModel.count; i++) {
                const item = FontListService.fontListModel.get(i);
                if (!query || item.name.toLowerCase().includes(query))
                    result.push(item);
            }
            return result;
        }
        property alias  searchField: input.placeholderText
        property string searchText: ""

        signal          configChanged(string value)

        function        openPopup() {
            popupLoader.active = true;
            (popupLoader.item as Popup).open();
        }

        implicitHeight: input.implicitHeight
        implicitWidth: 250

        MaterialTextField {
            id: input

            compact: true
            anchors.fill: parent
            placeholderText: qsTr("Search font...")
            Component.onCompleted: text = fontPicker.configValue
            onActiveFocusChanged: {
                if (activeFocus)
                    fontPicker.openPopup();
            }
            onTextChanged: {
                fontPicker.searchText = text;
                fontPicker.openPopup();
            }
        }

        Loader {
            id: popupLoader

            active: false
            sourceComponent: Popup {
                id: popup

                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                implicitHeight: Math.min(listView.contentHeight + 16, 280)
                width: input.width
                y: input.height + 4
                onClosed: popupLoader.active = false
                background: StyledRect {
                    color: ColorsService.m3Colors.m3SurfaceContainerLow
                    radius: Appearance.rounding.normal

                    Elevation {
                        anchors.fill: parent
                        level: 2
                        radius: parent.radius
                        z: -1
                    }
                }
                contentItem: ListView {
                    id: listView

                    cacheBuffer: 0
                    clip: true
                    model: fontPicker.filteredModel
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        contentItem: StyledRect {
                            color: Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.38)
                            implicitWidth: 4
                            radius: 2
                        }
                    }
                    delegate: ItemDelegate {
                        id: fontDelegate

                        required property int  index
                        required property var  modelData

                        readonly property bool itemActive: modelData.name === fontPicker.configValue

                        bottomPadding: 0
                        height: Math.max(32, Appearance.fonts.size.normal + Appearance.spacing.normal)
                        leftPadding: 16
                        rightPadding: 16
                        topPadding: 0
                        width: listView.width
                        background: StyledRect {
                            color: fontDelegate.itemActive ? ColorsService.m3Colors.m3TertiaryContainer : fontDelegate.highlighted ? Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.08) : "transparent"
                            radius: Appearance.rounding.normal
                        }
                        contentItem: StyledText {
                            color: ColorsService.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.family: fontDelegate.itemActive || fontDelegate.highlighted ? fontDelegate.modelData.name : ""
                            font.pixelSize: Appearance.fonts.size.normal
                            text: fontDelegate.modelData.name || qsTr("System default")
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            fontPicker.configChanged(modelData.name);
                            input.text            = modelData.name;
                            fontPicker.searchText = "";
                            popup.close();
                        }
                    }
                    footer: Item {
                        height: 8
                    }
                    header: Item {
                        height: 8
                    }
                }
            }
        }
    }
}
