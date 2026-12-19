#pragma once

#include <qlist.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qvariant.h>

#include <cstdint>

namespace vast {

    struct SShareWindowEntry {
        quint32 handleLo{0};
        QString windowClass;
        QString title;
        quint64 hyprlandAddress{0};
        QString addressHex;

        bool    operator==(const SShareWindowEntry& other) const = default;
    };

    struct SShareOutputEntry {
        QString name;
        int     x{0};
        int     y{0};
        int     width{0};
        int     height{0};

        bool    operator==(const SShareOutputEntry& other) const = default;
    };

    struct SShareWorkspaceEntry {
        quint64     trackerId{0};
        QString     name;
        QStringList outputs;

        bool        operator==(const SShareWorkspaceEntry& other) const = default;
    };

    struct SSharePickerPayload {
        bool                        allowTokenByDefault{false};
        QList<SShareWindowEntry>    windows;
        QList<SShareOutputEntry>    outputs;
        QList<SShareWorkspaceEntry> workspaces;

        bool                        operator==(const SSharePickerPayload& other) const = default;
    };

    inline constexpr const char*              K_SHARE_PICKER_SERVICE   = "org.vast.Shell.SharePicker";
    inline constexpr const char*              K_SHARE_PICKER_PATH      = "/org/vast/Shell/SharePicker";
    inline constexpr const char*              K_SHARE_PICKER_INTERFACE = "org.vast.Shell.SharePicker";
    inline constexpr const char*              K_SHARE_PICKER_CANCELLED = "org.vast.Shell.SharePicker.Error.Cancelled";

    [[nodiscard]] QList<SShareWindowEntry>    parseWindowSharingList(const QString& raw);
    [[nodiscard]] QList<SShareOutputEntry>    parseOutputSharingList(const QString& raw);
    [[nodiscard]] QList<SShareWorkspaceEntry> parseWorkspaceSharingListV3(const QString& raw);
    [[nodiscard]] QList<SShareWorkspaceEntry> parseWorkspaceSharingListV2(const QString& raw);
    [[nodiscard]] QList<SShareWorkspaceEntry> parseWorkspaceSharingListLegacy(const QString& raw);
    [[nodiscard]] QList<SShareWorkspaceEntry> parseWorkspaceSharingLists(const QString& v3Raw, const QString& v2Raw, const QString& legacyRaw);
    [[nodiscard]] SSharePickerPayload         parseSharePickerRequest(const QVariantMap& request);

    [[nodiscard]] QVariantList                windowsToVariantList(const QList<SShareWindowEntry>& windows);
    [[nodiscard]] QVariantList                outputsToVariantList(const QList<SShareOutputEntry>& outputs);
    [[nodiscard]] QVariantList                workspacesToVariantList(const QList<SShareWorkspaceEntry>& workspaces);

    [[nodiscard]] QString                     formatScreenSelection(const QString& outputName, bool allowToken);
    [[nodiscard]] QString                     formatWindowSelection(quint32 handleLo, bool allowToken);
    [[nodiscard]] QString                     formatWorkspaceSelection(quint64 trackerId, const QString& name, bool allowToken);
    [[nodiscard]] QString                     formatRegionSelection(const QString& outputName, int x, int y, int width, int height, bool allowToken);

} // namespace vast
