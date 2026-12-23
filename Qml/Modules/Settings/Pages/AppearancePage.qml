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

Item {
    id: root

    function revealCard(cardTitle: string): bool {
        return cardRevealer.reveal(cardTitle);
    }

    function revealTarget(cardTitle: string, optionLabel: string, cardKey: string, optionKey: string): bool {
        return cardRevealer.revealTarget(cardTitle, optionLabel, cardKey, optionKey);
    }

    Layout.fillHeight: true
    Layout.fillWidth: true

    CardRevealer {
        id: cardRevealer

        container: contentColumn
        target: pageFlickable
    }

    Flickable {
        id: pageFlickable

        anchors.fill: parent
        clip: true
        contentHeight: contentColumn.implicitHeight + (Appearance.margin.large * 2)
        contentWidth: parent.width
        ScrollBar.vertical: ScrollBar {}

        ColumnLayout {
            id: contentColumn

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Appearance.margin.large
            spacing: Appearance.spacing.large
            width: parent.width - (Appearance.margin.large * 2)

            StyledText {
                Layout.bottomMargin: Appearance.margin.normal
                color: ColorsService.m3Colors.m3OnSurface
                font.bold: true
                font.pixelSize: Appearance.fonts.size.extraLarge
                text: qsTr("Appearance & Theming")
            }

            SettingsCard {
                title: qsTr("Color System")

                SettingRow {
                    description: qsTr("Choose dark, light, or automatically adapt to wallpaper brightness.")
                    label: qsTr("Color Mode:")

                    ConnectedButtonGroup {
                        readonly property int selectedIndex: model.findIndex(entry => entry.id === ColorsService.configuredMode)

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

                GridLayout {
                    columns: 2

                    SettingRow {
                        description: qsTr("Infuse dark and light surfaces with the wallpaper's primary color.")
                        label: qsTr("Tinted Surfaces:")

                        StyledSwitch {
                            checked: Configs.colors.tintedSurfaces
                            onCheckedChanged: Configs.colors.tintedSurfaces = checked
                        }
                    }

                    SettingRow {
                        description: qsTr("Load colors from a custom JSON file and override the generated palette.")
                        label: qsTr("Use Static Colors:")

                        StyledSwitch {
                            checked: Configs.colors.useStaticColors
                            onCheckedChanged: Configs.colors.useStaticColors = checked
                        }
                    }
                }

                SettingRow {
                    description: qsTr("File path to the custom colors JSON when static colors are enabled.")
                    label: qsTr("Static Colors Path:")

                    MaterialTextField {
                        id: staticColorsPathField

                        implicitWidth: 350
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
                    description: qsTr("Material You color scheme variant for palette generation.")
                    label: qsTr("Material Scheme:")

                    SplitButton {
                        readonly property int selectedIndex: model.findIndex(entry => entry.display === Configs.colors.scheme)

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

                GridLayout {
                    columns: 2

                    SettingRow {
                        description: qsTr("Primary font for UI text and labels.")
                        label: qsTr("Sans Serif Font:")

                        FontPicker {
                            Layout.preferredWidth: 250
                            searchField: Appearance.fonts.family.sans
                            onConfigChanged: value => Appearance.fonts.family.sans = value
                        }
                    }

                    SettingRow {
                        description: qsTr("Font for code and monospaced text.")
                        label: qsTr("Monospace Font:")

                        FontPicker {
                            Layout.preferredWidth: 250
                            searchField: Appearance.fonts.family.mono
                            onConfigChanged: value => Appearance.fonts.family.mono = value
                        }
                    }

                    SettingRow {
                        description: qsTr("Nerd font used for icon or font text.")
                        label: qsTr("Nerd Font:")

                        FontPicker {
                            Layout.preferredWidth: 250
                            searchField: Appearance.fonts.family.nerd
                            onConfigChanged: value => Appearance.fonts.family.nerd = value
                        }
                    }

                    SettingRow {
                        description: qsTr("Global multiplier for all font sizes.")
                        label: qsTr("Font Size Scale:")

                        StyledSlider {
                            Layout.preferredWidth: 200
                            from: 0.1
                            popupDecimals: 1
                            showValuePopup: true
                            snapEnabled: true
                            stepSize: 0.1
                            to: 2.0
                            value: Appearance.fonts.size.scale
                            onMoved: Appearance.fonts.size.scale = value
                        }
                    }
                }
            }

            SettingsCard {
                id: iconCard

                readonly property var samples: ["settings", "search", "lock", "wifi", "mic", "music_note", "folder", "volume_up", "refresh", "power", "palette", "delete"]

                title: qsTr("Icons")

                SettingRow {
                    description: qsTr("Icon font used across the shell. Both sets ship with the shell; only the selected one is loaded.")
                    label: qsTr("Icon Set:")

                    RowLayout {
                        spacing: Appearance.spacing.smaller

                        ConnectedButtonGroup {
                            readonly property int selectedIndex: model.findIndex(entry => entry.id === IconFonts.type)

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
                            color: "transparent"
                            icon.name: "refresh"
                            implicitHeight: 40
                            implicitWidth: 40
                            tooltipText: qsTr("Reload icon fonts")
                            onClicked: IconFonts.reload()
                        }
                    }
                }

                StyledText {
                    Layout.bottomMargin: Appearance.spacing.smaller
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    text: qsTr("Rendering with \"%1\"%2%3.").arg(IconFonts.activeFamily).arg(IconFonts.isLoaded(IconFonts.type) ? qsTr(" (registered)") : qsTr(" (system font)")).arg(IconFonts.isAvailable(IconFonts.type) ? "" : qsTr(" Font file not found."))
                }

                RowLayout {
                    spacing: Appearance.spacing.normal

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
                title: qsTr("Shapes & Layout")

                GridLayout {
                    columns: 2

                    SettingRow {
                        description: qsTr("Corner radius.")
                        label: qsTr("UI Corner Roundness (Normal):")

                        StyledSlider {
                            Layout.preferredWidth: 200
                            from: 0
                            stepSize: 1
                            to: 50
                            value: Appearance.rounding.normal
                            onMoved: Appearance.rounding.normal = value
                        }
                    }

                    SettingRow {
                        description: qsTr("Default spacing between UI elements.")
                        label: qsTr("Element Spacing (Normal):")

                        StyledSlider {
                            Layout.preferredWidth: 200
                            from: 0
                            stepSize: 1
                            to: 50
                            value: Appearance.spacing.normal
                            onMoved: Appearance.spacing.normal = value
                        }
                    }

                    SettingRow {
                        description: qsTr("Inner padding.")
                        label: qsTr("Padding (Normal):")

                        StyledSlider {
                            Layout.preferredWidth: 200
                            from: 0
                            stepSize: 1
                            to: 50
                            value: Appearance.padding.normal
                            onMoved: Appearance.padding.normal = value
                        }
                    }

                    SettingRow {
                        description: qsTr("Outer margin.")
                        label: qsTr("Margin (Normal):")

                        StyledSlider {
                            Layout.preferredWidth: 200
                            from: 0
                            stepSize: 1
                            to: 50
                            value: Appearance.margin.normal
                            onMoved: Appearance.margin.normal = value
                        }
                    }
                }
            }

            SettingsCard {
                title: qsTr("Motion & Animation")

                SettingRow {
                    description: qsTr("Multiplier for all animation durations. Higher is slower.")
                    label: qsTr("Animation Durations Scale:")

                    StyledSlider {
                        Layout.preferredWidth: 200
                        from: 1
                        showValuePopup: true
                        snapEnabled: true
                        stepSize: 1
                        to: 5
                        value: Appearance.animations.durations.scale
                        onMoved: Appearance.animations.durations.scale = value
                    }
                }
            }

            Item {
                Layout.fillHeight: true
                implicitHeight: Appearance.margin.large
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
                    radius: Appearance.rounding.large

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
                        height: 52
                        leftPadding: 16
                        rightPadding: 16
                        topPadding: 0
                        width: listView.width
                        background: StyledRect {
                            color: fontDelegate.itemActive ? ColorsService.m3Colors.m3TertiaryContainer : fontDelegate.highlighted ? Qt.alpha(ColorsService.m3Colors.m3OnSurface, 0.08) : "transparent"
                            radius: Appearance.rounding.large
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
