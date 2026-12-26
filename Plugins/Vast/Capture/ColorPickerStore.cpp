#include "ColorPickerStore.hpp"

#include <algorithm>

#include <qcolor.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qjsonobject.h>
#include <qsavefile.h>
#include <qstandardpaths.h>

namespace vast::capture {

    namespace {
        constexpr int K_SCHEMA_VERSION = 1;
    } // namespace

    CColorPickerStore::CColorPickerStore(QString filePath) : mFilePath(filePath.isEmpty() ? defaultStoragePath() : std::move(filePath)) {}

    QString CColorPickerStore::defaultStoragePath() {
        QString stateDir = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
        if (stateDir.isEmpty())
            stateDir = QDir::homePath() + QStringLiteral("/.local/state");
        return stateDir + QStringLiteral("/vast-shell/color-picker.json");
    }

    SColorPickerState CColorPickerStore::load(QString* errorMessage) const {
        SColorPickerState state;
        QFile             file(mFilePath);
        if (!file.exists())
            return state;

        if (!file.open(QIODevice::ReadOnly)) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to open color picker state file: %1").arg(file.errorString());
            return state;
        }

        const QByteArray    raw = file.readAll();
        QJsonParseError     parseError{};
        const QJsonDocument doc = QJsonDocument::fromJson(raw, &parseError);
        if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to parse color picker state JSON: %1").arg(parseError.errorString());
            return state;
        }

        const QJsonObject obj = doc.object();
        if (const auto parsed = CColorPickerFormatter::parseFormat(obj.value(QStringLiteral("format")).toString()); parsed.has_value())
            state.format = *parsed;

        const QJsonArray historyArray = obj.value(QStringLiteral("history")).toArray();
        state.history.reserve(std::min(static_cast<int>(historyArray.size()), K_MAX_HISTORY));
        for (const QJsonValue& item : historyArray) {
            if (state.history.size() >= K_MAX_HISTORY)
                break;
            if (!item.isObject())
                continue;

            const QJsonObject entryObj = item.toObject();
            const QColor      parsedColor(entryObj.value(QStringLiteral("hex")).toString());
            if (!parsedColor.isValid())
                continue;

            const EColorPickerFormat entryFormat = CColorPickerFormatter::parseFormat(entryObj.value(QStringLiteral("format")).toString()).value_or(EColorPickerFormat::Hex);
            const QString            hex         = CColorPickerFormatter::formatHex(parsedColor);
            QString                  formatted   = entryObj.value(QStringLiteral("formatted")).toString().trimmed();
            if (formatted.isEmpty())
                formatted = CColorPickerFormatter::formatColor(parsedColor, entryFormat);

            state.history.push_back(SColorHistoryEntry{
                .hex       = hex,
                .formatted = formatted,
                .format    = entryFormat,
            });
        }

        return state;
    }

    bool CColorPickerStore::save(const SColorPickerState& state, QString* errorMessage) const {
        const QFileInfo info(mFilePath);
        QDir            dir = info.dir();
        if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to create state directory: %1").arg(dir.absolutePath());
            return false;
        }

        QJsonArray historyArray;
        const int  limit = std::min(static_cast<int>(state.history.size()), K_MAX_HISTORY);
        for (int i = 0; i < limit; ++i) {
            const SColorHistoryEntry& entry = state.history.at(i);
            QJsonObject               entryObj;
            entryObj.insert(QStringLiteral("hex"), entry.hex);
            entryObj.insert(QStringLiteral("formatted"), entry.formatted);
            entryObj.insert(QStringLiteral("format"), CColorPickerFormatter::formatKey(entry.format));
            historyArray.push_back(entryObj);
        }

        QJsonObject root;
        root.insert(QStringLiteral("version"), K_SCHEMA_VERSION);
        root.insert(QStringLiteral("format"), CColorPickerFormatter::formatKey(state.format));
        root.insert(QStringLiteral("history"), historyArray);

        QSaveFile file(mFilePath);
        if (!file.open(QIODevice::WriteOnly)) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to open color picker state file for writing: %1").arg(file.errorString());
            return false;
        }

        const QByteArray payload = QJsonDocument(root).toJson(QJsonDocument::Indented);
        if (file.write(payload) != payload.size()) {
            file.cancelWriting();
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to write color picker state file: %1").arg(file.errorString());
            return false;
        }

        if (!file.commit()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to commit color picker state file: %1").arg(file.errorString());
            return false;
        }

        return true;
    }

    void CColorPickerStore::recordHistoryEntry(QList<SColorHistoryEntry>& history, const SColorHistoryEntry& entry, int maxCount) {
        if (entry.hex.isEmpty() || entry.formatted.isEmpty() || maxCount <= 0)
            return;

        history.erase(std::remove_if(history.begin(), history.end(),
                                     [&entry](const SColorHistoryEntry& existing) { return existing.formatted.compare(entry.formatted, Qt::CaseInsensitive) == 0; }),
                      history.end());

        history.prepend(entry);
        while (history.size() > maxCount)
            history.removeLast();
    }

} // namespace vast::capture
