#include "RegionSelectionStore.hpp"

#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qjsondocument.h>
#include <qjsonobject.h>
#include <qsavefile.h>
#include <qstandardpaths.h>

namespace vast::capture {

    namespace {
        constexpr int K_SCHEMA_VERSION = 1;
    } // namespace

    CRegionSelectionStore::CRegionSelectionStore(QString filePath) : mFilePath(filePath.isEmpty() ? defaultStoragePath() : std::move(filePath)) {}

    QString CRegionSelectionStore::defaultStoragePath() {
        QString stateDir = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
        if (stateDir.isEmpty())
            stateDir = QDir::homePath() + QStringLiteral("/.local/state");
        return stateDir + QStringLiteral("/vast-shell/screenshot-region.json");
    }

    std::optional<QRect> CRegionSelectionStore::load(QString* errorMessage) const {
        QFile file(mFilePath);
        if (!file.exists())
            return std::nullopt;

        if (!file.open(QIODevice::ReadOnly)) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to open region state file: %1").arg(file.errorString());
            return std::nullopt;
        }

        const QByteArray    raw = file.readAll();
        QJsonParseError     parseError{};
        const QJsonDocument doc = QJsonDocument::fromJson(raw, &parseError);
        if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to parse region state JSON: %1").arg(parseError.errorString());
            return std::nullopt;
        }

        const QJsonObject obj  = doc.object();
        const QJsonValue  xVal = obj.value(QStringLiteral("x"));
        const QJsonValue  yVal = obj.value(QStringLiteral("y"));
        const QJsonValue  wVal = obj.value(QStringLiteral("width"));
        const QJsonValue  hVal = obj.value(QStringLiteral("height"));
        if (!xVal.isDouble() || !yVal.isDouble() || !wVal.isDouble() || !hVal.isDouble())
            return std::nullopt;

        const int x = xVal.toInt();
        const int y = yVal.toInt();
        const int w = wVal.toInt();
        const int h = hVal.toInt();
        if (w <= 0 || h <= 0)
            return std::nullopt;

        return QRect(x, y, w, h);
    }

    bool CRegionSelectionStore::save(const QRect& region, QString* errorMessage) const {
        if (region.width() <= 0 || region.height() <= 0) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Cannot persist an empty region.");
            return false;
        }

        const QFileInfo info(mFilePath);
        QDir            dir = info.dir();
        if (!dir.exists() && !dir.mkpath(QStringLiteral("."))) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to create state directory: %1").arg(dir.absolutePath());
            return false;
        }

        QJsonObject root;
        root.insert(QStringLiteral("version"), K_SCHEMA_VERSION);
        root.insert(QStringLiteral("x"), region.x());
        root.insert(QStringLiteral("y"), region.y());
        root.insert(QStringLiteral("width"), region.width());
        root.insert(QStringLiteral("height"), region.height());

        QSaveFile file(mFilePath);
        if (!file.open(QIODevice::WriteOnly)) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to open region state file for writing: %1").arg(file.errorString());
            return false;
        }

        const QByteArray payload = QJsonDocument(root).toJson(QJsonDocument::Indented);
        if (file.write(payload) != payload.size()) {
            file.cancelWriting();
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to write region state file: %1").arg(file.errorString());
            return false;
        }

        if (!file.commit()) {
            if (errorMessage != nullptr)
                *errorMessage = QStringLiteral("Failed to commit region state file: %1").arg(file.errorString());
            return false;
        }

        return true;
    }

} // namespace vast::capture
