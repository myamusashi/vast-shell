#pragma once

#include <qstring.h>
#include <qstringlist.h>

#include <vector>

namespace vast {

    struct SettingsPageDescriptor {
        int     pageIndex = -1;
        QString pageLabel;
        QString sourcePageLabel;
        QString groupLabel;
        QString sourceGroupLabel;
        QString pageIcon;
        QString qmlFile;
        QString hyprlandCategory;
    };

    struct SettingsRawEntry {
        int         pageIndex = -1;
        QString     pageLabel;
        QString     sourcePageLabel;
        QString     groupLabel;
        QString     sourceGroupLabel;
        QString     pageIcon;
        QString     translationContext;
        QString     cardKey;
        QString     cardTitle;
        QString     optionKey;
        QString     optionLabel;
        QString     description;
        QString     technicalKey;
        QStringList extraTerms;
        bool        isDynamic = false;
    };

    // Stateless C++ QML-source scanner for Qml/Modules/Settings pages.
    // Extracts SettingsCard and SettingRow metadata (including inline
    // SettingRow/SettingsCard subtypes, local subcomponents, TabLoaders,
    // Configs.* bindings, and SplitButton choices) without instantiating QML.
    class SettingsQmlScanner {
      public:
        [[nodiscard]] static std::vector<SettingsRawEntry> scanPages(const QString& settingsDir, const std::vector<SettingsPageDescriptor>& pages);
        [[nodiscard]] static std::vector<SettingsRawEntry> scanFile(const QString& filePath, const SettingsPageDescriptor& page);
        [[nodiscard]] static QString                       cleanOptionLabel(const QString& rawLabel);
        [[nodiscard]] static QStringList                   splitIdentifierWords(const QString& identifier);
    };

}
