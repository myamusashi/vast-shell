import QtQuick
import Vast.Translation

import qs.Components.Button
import qs.Core.Configs

import "../Components"

SettingsPageBase {

    SettingsCard {
        showTitle: false
        title: qsTr("Locale Preference")

        SettingRow {
            description: Qt.locale(Configs.language.language).nativeLanguageName
            label: qsTr("Current Language")

            SplitButton {
                id: languageSelector
                readonly property int selectedIndex: Math.max(0, model.findIndex(entry => entry.display === Configs.language.language))

                compact: true
                currentIndex: selectedIndex
                onClicked: languageSelector.openMenu()
                icon.name: "language"
                model: TranslationManager.availableLanguages().map(language => ({
                            display: language
                        }))
                text: model[selectedIndex]?.display ?? Configs.language.language
                textRole: "display"
                onMenuItemActivated: index => Configs.language.language = model[index].display
            }
        }
    }
}
