pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Vast.Search
import Vast.Translation

import qs.Components.Base
import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Hyprland
import qs.Components.Input
import qs.Services.Theme

Item {
    id: root

    required property var    pageDescriptors

    readonly property real   availablePopupHeight: {
        if (maxPopupHeight > 0)
            return maxPopupHeight;
        if (parent && parent.height > 0)
            return Math.max(100, parent.height - y - height - Appearance.spacing.small);
        return 400;
    }
    readonly property string query: searchField.text.trim()

    property real            maxPopupHeight: 0
    property int             selectedIndex: -1

    signal                   activated(int page, string cardKey, string cardTitle, string optionKey, string optionLabel)

    function                 activateIndex(row: int): void {
        const entry = searchModel.entryAt(row);
        if (!entry || entry.pageIndex === undefined || entry.pageIndex < 0)
            return;

        activated(entry.pageIndex, entry.cardKey ?? "", entry.cardTitle ?? "", entry.optionKey ?? "", entry.optionLabel ?? "");
        clear();
    }

    function                 buildDynamicEntries(): var {
        const dynamic      = [];
        const byCategory   = {};
        let windowRulePage = null;
        let layerRulePage  = null;
        let envPage        = null;

        for (const desc of root.pageDescriptors ?? []) {
            if (desc.hyprlandCategory)
                byCategory[desc.hyprlandCategory] = desc;
            else if (desc.qmlFile === "Pages/Hyprland/WindowRulesPage.qml")
                windowRulePage = desc;
            else if (desc.qmlFile === "Pages/Hyprland/LayerRulesPage.qml")
                layerRulePage = desc;
            else if (desc.qmlFile === "Pages/Hyprland/EnvironmentPage.qml")
                envPage = desc;
        }

        for (const option of GeneralSchema.options ?? []) {
            const page = byCategory[option.category];
            if (!page)
                continue;

            const extraTerms = [];
            const choices    = GeneralSchema.choicesFor(option.path);
            if (choices) {
                for (const choice of choices)
                    extraTerms.push(String(choice.label ?? ""));
            }
            if (option.values) {
                for (const val of option.values) {
                    if (val !== "")
                        extraTerms.push(String(val));
                }
            }

            dynamic.push({
                pageIndex: page.pageIndex,
                pageLabel: page.pageLabel,
                sourcePageLabel: page.sourcePageLabel,
                groupLabel: page.groupLabel,
                sourceGroupLabel: page.sourceGroupLabel,
                pageIcon: page.pageIcon,
                cardKey: option.card,
                cardTitle: option.card,
                optionKey: option.path,
                optionLabel: GeneralSchema.optionLabel(option.path),
                description: GeneralSchema.descriptionFor(option.path),
                technicalKey: option.path,
                extraTerms: extraTerms
            });
        }

        if (windowRulePage) {
            for (const effect of WindowRuleSchema.effects ?? []) {
                dynamic.push({
                    pageIndex: windowRulePage.pageIndex,
                    pageLabel: windowRulePage.pageLabel,
                    sourcePageLabel: windowRulePage.sourcePageLabel,
                    groupLabel: windowRulePage.groupLabel,
                    sourceGroupLabel: windowRulePage.sourceGroupLabel,
                    pageIcon: windowRulePage.pageIcon,
                    cardKey: "Rules",
                    cardTitle: qsTr("Rules"),
                    optionKey: effect.key,
                    optionLabel: WindowRuleSchema.labelFromKey(effect.key),
                    description: effect.description ?? "",
                    technicalKey: effect.key,
                    extraTerms: effect.hint ? [effect.hint] : []
                });
            }
            for (const prop of WindowRuleSchema.matchProps ?? []) {
                dynamic.push({
                    pageIndex: windowRulePage.pageIndex,
                    pageLabel: windowRulePage.pageLabel,
                    sourcePageLabel: windowRulePage.sourcePageLabel,
                    groupLabel: windowRulePage.groupLabel,
                    sourceGroupLabel: windowRulePage.sourceGroupLabel,
                    pageIcon: windowRulePage.pageIcon,
                    cardKey: "Rules",
                    cardTitle: qsTr("Rules"),
                    optionKey: prop.key,
                    optionLabel: WindowRuleSchema.labelFromKey(prop.key),
                    description: prop.description ?? "",
                    technicalKey: prop.key,
                    extraTerms: []
                });
            }
        }

        if (layerRulePage) {
            for (const effect of LayerRuleSchema.effects ?? []) {
                dynamic.push({
                    pageIndex: layerRulePage.pageIndex,
                    pageLabel: layerRulePage.pageLabel,
                    sourcePageLabel: layerRulePage.sourcePageLabel,
                    groupLabel: layerRulePage.groupLabel,
                    sourceGroupLabel: layerRulePage.sourceGroupLabel,
                    pageIcon: layerRulePage.pageIcon,
                    cardKey: "Rules",
                    cardTitle: qsTr("Rules"),
                    optionKey: effect.key,
                    optionLabel: LayerRuleSchema.labelFromKey(effect.key),
                    description: effect.description ?? "",
                    technicalKey: effect.key,
                    extraTerms: []
                });
            }
            for (const prop of LayerRuleSchema.matchProps ?? []) {
                dynamic.push({
                    pageIndex: layerRulePage.pageIndex,
                    pageLabel: layerRulePage.pageLabel,
                    sourcePageLabel: layerRulePage.sourcePageLabel,
                    groupLabel: layerRulePage.groupLabel,
                    sourceGroupLabel: layerRulePage.sourceGroupLabel,
                    pageIcon: layerRulePage.pageIcon,
                    cardKey: "Rules",
                    cardTitle: qsTr("Rules"),
                    optionKey: prop.key,
                    optionLabel: LayerRuleSchema.labelFromKey(prop.key),
                    description: prop.description ?? "",
                    technicalKey: prop.key,
                    extraTerms: []
                });
            }
        }

        if (envPage) {
            for (const preset of EnvSchema.presets ?? []) {
                dynamic.push({
                    pageIndex: envPage.pageIndex,
                    pageLabel: envPage.pageLabel,
                    sourcePageLabel: envPage.sourcePageLabel,
                    groupLabel: envPage.groupLabel,
                    sourceGroupLabel: envPage.sourceGroupLabel,
                    pageIcon: envPage.pageIcon,
                    cardKey: "Environment Variables",
                    cardTitle: qsTr("Environment Variables"),
                    optionKey: preset.key,
                    optionLabel: preset.key,
                    description: preset.description ?? "",
                    technicalKey: preset.key,
                    extraTerms: [EnvSchema.categoryLabel(String(preset.category ?? ""))]
                });
            }
        }

        return dynamic;
    }

    function                 clear(): void {
        searchField.text = "";
        searchModel.clear();
        selectedIndex             = -1;
        resultsFlickable.contentY = 0;
    }

    function                 ensureSelectedVisible(): void {
        if (root.selectedIndex < 0 || root.selectedIndex >= resultRepeater.count)
            return;
        const item = resultRepeater.itemAt(root.selectedIndex);
        if (!item || resultsFlickable.height <= 0)
            return;

        const itemTop    = item.y;
        const itemBottom = item.y + item.height;
        const maxY       = Math.max(0, resultsFlickable.contentHeight - resultsFlickable.height);
        if (itemTop < resultsFlickable.contentY)
            resultsFlickable.contentY = Math.max(0, itemTop);
        else if (itemBottom > resultsFlickable.contentY + resultsFlickable.height)
            resultsFlickable.contentY = Math.min(maxY, itemBottom - resultsFlickable.height);
    }

    function                 focusSearch(): void {
        searchField.forceActiveFocus();
        searchField.selectAll();
    }

    function                 reindex(): void {
        searchModel.indexSettings(`${Paths.rootDir}/Modules/Settings`, root.pageDescriptors ?? [], root.buildDynamicEntries());
    }

    implicitHeight: searchField.implicitHeight
    z: 2
    Component.onCompleted: root.reindex()

    SettingsSearchModel {
        id: searchModel

        maxResults: 10
        onCountChanged: root.selectedIndex = count > 0 ? 0 : -1
    }

    Connections {

        function onLanguageChanged(): void {
            // Defer past engine->retranslate() so qsTr() bindings on pageDescriptors and schemas update first.
            Qt.callLater(() => root.reindex());
        }

        target: TranslationManager
    }

    DebouncedValue {
        id: searchDebounce

        interval: 40
        value: root.query
        onDebouncedValueChanged: {
            searchModel.query         = debouncedValue;
            root.selectedIndex        = searchModel.count > 0 ? 0 : -1;
            resultsFlickable.contentY = 0;
        }
    }

    RowLayout {
        id: searchBox

        anchors.fill: parent
        spacing: Appearance.spacing.normal

        Icon {
            color: ColorsService.m3Colors.m3OnSurfaceVariant
            font.pixelSize: Appearance.fonts.size.large
            themedIcon: IconMap.search
        }

        MaterialTextField {
            id: searchField

            Layout.fillWidth: true
            placeholderText: qsTr("Search settings…")
            onAccepted: {
                if (root.selectedIndex >= 0 && root.selectedIndex < searchModel.count)
                    root.activateIndex(root.selectedIndex);
            }
            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Escape:
                    if (root.query.length > 0 || searchModel.count > 0) {
                        event.accepted = true;
                        root.clear();
                    }
                    break;
                case Qt.Key_Down:
                    event.accepted = true;
                    if (root.selectedIndex < searchModel.count - 1) {
                        root.selectedIndex++;
                        root.ensureSelectedVisible();
                    }
                    break;
                case Qt.Key_Up:
                    event.accepted = true;
                    if (root.selectedIndex > 0) {
                        root.selectedIndex--;
                        root.ensureSelectedVisible();
                    }
                    break;
                }
            }
        }
    }

    Rectangle {
        id: resultsPopup

        readonly property real desiredHeight: resultsColumn.implicitHeight + (Appearance.margin.normal * 2)

        anchors.top: parent.bottom
        anchors.topMargin: Appearance.spacing.small
        border.color: ColorsService.m3Colors.m3OutlineVariant
        border.width: 1
        clip: true
        color: ColorsService.m3Colors.m3SurfaceContainerHigh
        height: Math.min(desiredHeight, root.availablePopupHeight)
        radius: Appearance.rounding.normal
        visible: root.query.length > 0 && (searchModel.count > 0 || !searchModel.indexing)
        width: parent.width

        Flickable {
            id: resultsFlickable

            anchors.fill: parent
            anchors.margins: Appearance.margin.normal
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: resultsColumn.implicitHeight
            contentWidth: width
            interactive: contentHeight > height
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: resultsColumn

                spacing: Appearance.spacing.smaller
                width: resultsFlickable.width

                StyledText {
                    Layout.fillWidth: true
                    Layout.margins: Appearance.margin.normal
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.normal
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("No matching settings")
                    visible: searchModel.count === 0 && !searchModel.indexing
                }

                Repeater {
                    id: resultRepeater

                    model: searchModel
                    delegate: Rectangle {
                        id: resultDelegate

                        required property string cardKey
                        required property string cardTitle
                        required property string description
                        required property int    index
                        required property string matchedReason
                        required property string optionKey
                        required property string optionLabel
                        required property string pageIcon
                        required property int    pageIndex
                        required property string pageLabel
                        required property string technicalKey

                        readonly property string breadcrumbText: {
                            if (optionLabel !== "" && cardTitle !== "" && cardTitle !== pageLabel)
                                return `${pageLabel} › ${cardTitle}`;
                            return pageLabel;
                        }
                        readonly property string primaryTitle: optionLabel !== "" ? optionLabel : cardTitle
                        readonly property string snippetText: {
                            if (matchedReason === "key" && technicalKey !== "" && technicalKey !== primaryTitle)
                                return technicalKey;
                            if (matchedReason === "description" && description !== "")
                                return description;
                            return "";
                        }

                        Layout.fillWidth: true
                        color: {
                            if (resultDelegate.index === root.selectedIndex)
                                return ColorsService.m3Colors.m3SurfaceContainerHighest;
                            return "transparent";
                        }
                        implicitHeight: resultRow.implicitHeight + (Appearance.margin.normal * 2)
                        radius: Appearance.rounding.small

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            onClicked: root.activateIndex(resultDelegate.index)
                            onEntered: root.selectedIndex = resultDelegate.index
                        }

                        RowLayout {
                            id: resultRow

                            anchors.fill: parent
                            anchors.margins: Appearance.margin.normal
                            spacing: Appearance.spacing.normal

                            Icon {
                                Layout.alignment: Qt.AlignVCenter
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.large
                                icon: resultDelegate.pageIcon !== "" ? resultDelegate.pageIcon : "tune"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurface
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.normal
                                    font.weight: Font.Medium
                                    text: searchModel.highlight(resultDelegate.primaryTitle, ColorsService.m3Colors.m3Primary.toString())
                                    textFormat: Text.RichText
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: searchModel.highlight(resultDelegate.breadcrumbText, ColorsService.m3Colors.m3Primary.toString())
                                    textFormat: Text.RichText
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.78)
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: searchModel.highlight(resultDelegate.snippetText, ColorsService.m3Colors.m3Primary.toString())
                                    textFormat: Text.RichText
                                    visible: resultDelegate.snippetText !== ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
