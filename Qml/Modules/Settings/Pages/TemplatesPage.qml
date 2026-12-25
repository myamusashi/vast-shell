pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Components.Button
import qs.Components.Dialog.FileDialog
import qs.Components.Tooltip
import qs.Core.Configs
import qs.Components.Input
import qs.Services.Theme

import "../Components"

SettingsPageBase {
    id: root

    property int       browseIndex: -1
    property ListModel templateModel: ListModel {}

    function           addTemplate() {
        templateModel.append({
            name: qsTr("New template"),
            input: "",
            outputPath: "",
            postHook: "",
            templateEnabled: true
        });
        flushToConfig();
    }

    function           configEntries() {
        const entries = [];
        for (let index = 0; index < templateModel.count; index++) {
            const entry = templateModel.get(index);
            entries.push({
                name: entry.name,
                input: entry.input,
                output_path: entry.outputPath,
                post_hook: entry.postHook,
                enabled: entry.templateEnabled
            });
        }
        return entries;
    }

    function           flushToConfig() {
        TemplateConfigs.templates = configEntries();
    }

    function           removeTemplate(index) {
        templateModel.remove(index);
        flushToConfig();
    }

    function           saveField(index, role, value) {
        const entry = templateModel.get(index);
        if (entry[role] === value)
            return;
        templateModel.setProperty(index, role, value);
        flushToConfig();
    }

    function           seedFromConfig() {
        templateModel.clear();
        for (const template of TemplateConfigs.templates ?? []) {
            templateModel.append({
                name: template.name ?? "",
                input: template.input ?? "",
                outputPath: template.output_path ?? "",
                postHook: template.post_hook ?? "",
                templateEnabled: template.enabled !== false
            });
        }
    }

    fillViewport: true
    Component.onCompleted: seedFromConfig()

    Connections {

        function onTemplatesChanged(): void {
            if (JSON.stringify(root.configEntries()) === JSON.stringify(TemplateConfigs.templates ?? []))
                return;
            root.seedFromConfig();
        }

        target: TemplateConfigs
    }

    SettingsCard {
        Layout.fillWidth: true
        Layout.fillHeight: true
        searchKeywords: ["Name", "Output", "Template", "Post hook", "Path of the template file", "Command that runs after the file is written"]
        title: qsTr("Templates")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Templates use the current wallpaper palette. Leave Output blank to render beside the template.")
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3Error
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Rendering replaces existing output files, including any manual edits.")
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.small
                text: qsTr("Template list: %1").arg(TemplateConfigs.configPath)
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3OnSurfaceVariant
                font.pixelSize: Appearance.fonts.size.medium
                text: qsTr("No templates yet. Add a template to use wallpaper colors in other apps.")
                visible: templateRepeater.count === 0
                wrapMode: Text.Wrap
            }

            Repeater {
                id: templateRepeater

                model: root.templateModel
                delegate: SettingsEntryCard {
                    id: templateDelegate

                    required property bool   templateEnabled
                    required property string input
                    required property int    index
                    required property string name
                    required property string outputPath
                    required property string postHook

                    headingText: templateDelegate.name || qsTr("New template")
                    summary: (templateDelegate.templateEnabled ? qsTr("On") : qsTr("Off")) + " · " + (templateDelegate.outputPath || templateDelegate.input)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        MaterialTextField {
                            compact: true
                            Layout.topMargin: 8
                            outlined: true
                            surfaceColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            label: qsTr("Name")
                            text: templateDelegate.name
                            onEditingFinished: root.saveField(templateDelegate.index, "name", text)
                        }

                        SettingsSwitch {
                            id: templateEnabledSwitch

                            checked: templateDelegate.templateEnabled
                            onCheckedChanged: root.saveField(templateDelegate.index, "templateEnabled", checked)

                            Tooltip {
                                anchorItem: templateEnabledSwitch
                                text: templateDelegate.templateEnabled ? qsTr("Disable template") : qsTr("Enable template")
                            }
                        }

                        FloatingButton {
                            size: "compact"
                            icon.name: "delete"
                            tooltipText: qsTr("Delete template")
                            onClicked: root.removeTemplate(templateDelegate.index)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacing.small

                        MaterialTextField {
                            compact: true
                            Layout.topMargin: 8
                            outlined: true
                            surfaceColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            label: qsTr("Template")
                            placeholderText: qsTr("Path of the template file")
                            text: templateDelegate.input
                            onEditingFinished: root.saveField(templateDelegate.index, "input", text)
                        }

                        FloatingButton {
                            size: "compact"
                            icon.name: "folder_open"
                            tooltipText: qsTr("Browse template file")
                            onClicked: {
                                root.browseIndex = templateDelegate.index;
                                templateFileDialog.openFileDialog();
                            }
                        }
                    }

                    MaterialTextField {
                        compact: true
                        Layout.topMargin: 8
                        outlined: true
                        surfaceColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                        Layout.fillWidth: true
                        label: qsTr("Output")
                        placeholderText: qsTr("Rendered into: %1").arg(TemplateRenderService.resolvedOutputPath({
                            input: templateDelegate.input,
                            output_path: templateDelegate.outputPath
                        }))
                        text: templateDelegate.outputPath
                        onEditingFinished: root.saveField(templateDelegate.index, "outputPath", text)
                    }

                    MaterialTextField {
                        compact: true
                        Layout.topMargin: 8
                        outlined: true
                        surfaceColor: ColorsService.m3Colors.m3SurfaceContainerHigh
                        Layout.fillWidth: true
                        label: qsTr("Post hook")
                        placeholderText: qsTr("Command that runs after the file is written")
                        text: templateDelegate.postHook
                        onEditingFinished: root.saveField(templateDelegate.index, "postHook", text)
                    }
                }
            }
        }
    }

    footer: [
        Item {
            Layout.fillWidth: true
        },
        ExtendedFloatingButton {
            compact: true
            icon.name: "add"
            text: qsTr("Add Template")
            textColor: ColorsService.m3Colors.m3OnSurface
            color: ColorsService.m3Colors.m3SecondaryContainer
            onClicked: {
                root.addTemplate();
                root.revealItem(templateRepeater, templateRepeater.count - 1);
            }
        },
        ExtendedFloatingButton {
            compact: true
            enabled: !TemplateRenderService.renderRunning
            icon.name: "refresh"
            text: qsTr("Render Now")
            textColor: ColorsService.m3Colors.m3OnSurface
            color: ColorsService.m3Colors.m3SecondaryContainer
            onClicked: TemplateRenderService.render()
        }
    ]

    FileDialog {
        id: templateFileDialog

        nameFilters: ["*.tmpl", "*.template", "*"]
        onFileSelected: path => {
            if (root.browseIndex < 0)
                return;
            root.templateModel.setProperty(root.browseIndex, "input", path);
            root.flushToConfig();
            root.browseIndex = -1;
        }
    }
}
