#include "SharePickerProtocol.hpp"

#include <qbytearray.h>

#include <limits>

namespace vast {

    namespace {

        constexpr QByteArrayView K_WINDOW_CLASS_SEP = "[HC>]";
        constexpr QByteArrayView K_WINDOW_TITLE_SEP = "[HT>]";
        constexpr QByteArrayView K_WINDOW_END_SEP   = "[HE>]";
        constexpr QByteArrayView K_WINDOW_ADDR_SEP  = "[HA>]";

        constexpr QByteArrayView K_WS_NAME_SEP    = "[HN>]";
        constexpr QByteArrayView K_WS_MONITOR_SEP = "[HM>]";
        constexpr QByteArrayView K_WS_END_SEP     = "[HE>]";

        [[nodiscard]] bool       containsControlLineBreak(const QString& value) {
            for (const QChar ch : value) {
                if (ch == QLatin1Char('\r') || ch == QLatin1Char('\n') || ch == QLatin1Char('\0'))
                    return true;
            }
            return false;
        }

        [[nodiscard]] QString selectionPrefix(bool allowToken) {
            return allowToken ? QStringLiteral("[SELECTION]r/") : QStringLiteral("[SELECTION]/");
        }

        [[nodiscard]] bool readLengthPrefixedUtf8(const QByteArray& bytes, qsizetype& cursor, QString& outValue) {
            const qsizetype colonPos = bytes.indexOf(':', cursor);
            if (colonPos <= cursor)
                return false;

            bool            ok  = false;
            const qlonglong len = bytes.mid(cursor, colonPos - cursor).toLongLong(&ok, 10);
            if (!ok || len < 0)
                return false;

            const qsizetype valueStart = colonPos + 1;
            if (len > bytes.size() - valueStart)
                return false;

            const auto byteLen = static_cast<qsizetype>(len);
            outValue           = QString::fromUtf8(bytes.constData() + valueStart, byteLen);
            cursor             = valueStart + byteLen;
            return true;
        }

    } // namespace

    QList<SShareWindowEntry> parseWindowSharingList(const QString& raw) {
        QList<SShareWindowEntry> result;
        if (raw.isEmpty())
            return result;

        const QString   hcSep = QString::fromLatin1(K_WINDOW_CLASS_SEP);
        const QString   htSep = QString::fromLatin1(K_WINDOW_TITLE_SEP);
        const QString   heSep = QString::fromLatin1(K_WINDOW_END_SEP);
        const QString   haSep = QString::fromLatin1(K_WINDOW_ADDR_SEP);

        qsizetype       pos   = 0;
        const qsizetype total = raw.size();
        while (pos < total) {
            const qsizetype hcPos = raw.indexOf(hcSep, pos);
            if (hcPos < 0)
                break;

            const qsizetype htPos = raw.indexOf(htSep, hcPos + hcSep.size());
            if (htPos < 0)
                break;

            const qsizetype hePos = raw.indexOf(heSep, htPos + htSep.size());
            if (hePos < 0)
                break;

            const QString   handleStr   = raw.mid(pos, hcPos - pos);
            const QString   windowClass = raw.mid(hcPos + hcSep.size(), htPos - (hcPos + hcSep.size()));
            const QString   title       = raw.mid(htPos + htSep.size(), hePos - (htPos + htSep.size()));

            const qsizetype afterHe   = hePos + heSep.size();
            const qsizetype haPos     = raw.indexOf(haSep, afterHe);
            const qsizetype nextHcPos = raw.indexOf(hcSep, afterHe);

            quint64         hyprAddr = 0;
            if (haPos >= 0 && (nextHcPos < 0 || haPos < nextHcPos)) {
                const QString addrStr = raw.mid(afterHe, haPos - afterHe);
                bool          addrOk  = false;
                const quint64 parsed  = addrStr.toULongLong(&addrOk, 10);
                if (addrOk)
                    hyprAddr = parsed;
                pos = haPos + haSep.size();
            } else {
                pos = afterHe;
            }

            bool          handleOk = false;
            const quint32 handleLo = handleStr.toUInt(&handleOk, 10);
            if (!handleOk)
                continue;

            SShareWindowEntry entry;
            entry.handleLo        = handleLo;
            entry.windowClass     = windowClass;
            entry.title           = title;
            entry.hyprlandAddress = hyprAddr;
            entry.addressHex      = hyprAddr != 0 ? QString::number(hyprAddr, 16) : QString();
            result.append(entry);
        }

        return result;
    }

    QList<SShareOutputEntry> parseOutputSharingList(const QString& raw) {
        QList<SShareOutputEntry> result;
        if (raw.isEmpty())
            return result;

        const QByteArray bytes  = raw.toUtf8();
        qsizetype        cursor = 0;

        while (cursor < bytes.size()) {
            QString name;
            if (!readLengthPrefixedUtf8(bytes, cursor, name))
                break;

            if (cursor >= bytes.size() || bytes.at(cursor) != ':')
                break;
            ++cursor;

            const qsizetype semiPos = bytes.indexOf(';', cursor);
            if (semiPos < 0)
                break;

            const QList<QByteArray> coords = bytes.mid(cursor, semiPos - cursor).split(':');
            cursor                         = semiPos + 1;
            if (coords.size() != 4 || name.isEmpty())
                continue;

            bool      okX    = false;
            bool      okY    = false;
            bool      okW    = false;
            bool      okH    = false;
            const int x      = coords.at(0).toInt(&okX, 10);
            const int y      = coords.at(1).toInt(&okY, 10);
            const int width  = coords.at(2).toInt(&okW, 10);
            const int height = coords.at(3).toInt(&okH, 10);
            if (!okX || !okY || !okW || !okH || width <= 0 || height <= 0)
                continue;

            result.append(SShareOutputEntry{
                .name   = name,
                .x      = x,
                .y      = y,
                .width  = width,
                .height = height,
            });
        }

        return result;
    }

    QList<SShareWorkspaceEntry> parseWorkspaceSharingListV3(const QString& raw) {
        QList<SShareWorkspaceEntry> result;
        if (raw.isEmpty())
            return result;

        const QByteArray bytes  = raw.toUtf8();
        qsizetype        cursor = 0;

        while (cursor < bytes.size()) {
            const qsizetype hnPos = bytes.indexOf(K_WS_NAME_SEP, cursor);
            if (hnPos < 0)
                break;

            bool          okId      = false;
            const quint64 trackerId = bytes.mid(cursor, hnPos - cursor).toULongLong(&okId, 10);
            cursor                  = hnPos + K_WS_NAME_SEP.size();

            QString name;
            if (!readLengthPrefixedUtf8(bytes, cursor, name))
                break;

            if (bytes.mid(cursor, K_WS_MONITOR_SEP.size()) != K_WS_MONITOR_SEP)
                break;
            cursor += K_WS_MONITOR_SEP.size();

            QStringList outputs;
            if (bytes.mid(cursor, K_WS_END_SEP.size()) == K_WS_END_SEP) {
                cursor += K_WS_END_SEP.size();
            } else {
                const qsizetype countColonPos = bytes.indexOf(':', cursor);
                const qsizetype endSepPos     = bytes.indexOf(K_WS_END_SEP, cursor);
                if (endSepPos < 0)
                    break;

                if (countColonPos < 0 || countColonPos > endSepPos) {
                    bool            okZero = false;
                    const qlonglong count  = bytes.mid(cursor, endSepPos - cursor).toLongLong(&okZero, 10);
                    if (!okZero || count != 0)
                        break;
                    cursor = endSepPos + K_WS_END_SEP.size();
                } else {
                    bool            okCount     = false;
                    const qlonglong outputCount = bytes.mid(cursor, countColonPos - cursor).toLongLong(&okCount, 10);
                    if (!okCount || outputCount < 0)
                        break;
                    cursor = countColonPos + 1;

                    bool outputsValid = true;
                    for (qlonglong i = 0; i < outputCount; ++i) {
                        if (cursor < bytes.size() && bytes.at(cursor) == ':')
                            ++cursor;

                        QString outputName;
                        if (!readLengthPrefixedUtf8(bytes, cursor, outputName)) {
                            outputsValid = false;
                            break;
                        }
                        if (!outputName.isEmpty())
                            outputs.append(outputName);
                    }
                    if (!outputsValid)
                        break;

                    if (cursor < bytes.size() && bytes.at(cursor) == ':')
                        ++cursor;
                    if (bytes.mid(cursor, K_WS_END_SEP.size()) != K_WS_END_SEP)
                        break;
                    cursor += K_WS_END_SEP.size();
                }
            }

            if (!okId || trackerId == 0 || name.isEmpty())
                continue;

            result.append(SShareWorkspaceEntry{
                .trackerId = trackerId,
                .name      = name,
                .outputs   = outputs,
            });
        }

        return result;
    }

    QList<SShareWorkspaceEntry> parseWorkspaceSharingListV2(const QString& raw) {
        QList<SShareWorkspaceEntry> result;
        if (raw.isEmpty())
            return result;

        const QByteArray bytes  = raw.toUtf8();
        qsizetype        cursor = 0;

        while (cursor < bytes.size()) {
            QString name;
            if (!readLengthPrefixedUtf8(bytes, cursor, name))
                break;

            if (cursor >= bytes.size() || bytes.at(cursor) != ':')
                break;
            ++cursor;

            const qsizetype semiPos = bytes.indexOf(';', cursor);
            if (semiPos < 0)
                break;

            bool          okId      = false;
            const quint64 trackerId = bytes.mid(cursor, semiPos - cursor).toULongLong(&okId, 10);
            cursor                  = semiPos + 1;

            if (!okId || trackerId == 0 || name.isEmpty())
                continue;

            result.append(SShareWorkspaceEntry{
                .trackerId = trackerId,
                .name      = name,
                .outputs   = {},
            });
        }

        return result;
    }

    QList<SShareWorkspaceEntry> parseWorkspaceSharingListLegacy(const QString& raw) {
        QList<SShareWorkspaceEntry> result;
        if (raw.isEmpty())
            return result;

        const QString sep = QString::fromLatin1(K_WS_NAME_SEP);
        qsizetype     pos = 0;
        while (pos < raw.size()) {
            const qsizetype nextSep = raw.indexOf(sep, pos);
            if (nextSep < 0)
                break;

            const QString name = raw.mid(pos, nextSep - pos);
            pos                = nextSep + sep.size();
            if (name.isEmpty() || containsControlLineBreak(name))
                continue;

            result.append(SShareWorkspaceEntry{
                .trackerId = 0,
                .name      = name,
                .outputs   = {},
            });
        }

        return result;
    }

    QList<SShareWorkspaceEntry> parseWorkspaceSharingLists(const QString& v3Raw, const QString& v2Raw, const QString& legacyRaw) {
        if (!v3Raw.isEmpty()) {
            const auto parsed = parseWorkspaceSharingListV3(v3Raw);
            if (!parsed.isEmpty())
                return parsed;
        }
        if (!v2Raw.isEmpty()) {
            const auto parsed = parseWorkspaceSharingListV2(v2Raw);
            if (!parsed.isEmpty())
                return parsed;
        }
        return parseWorkspaceSharingListLegacy(legacyRaw);
    }

    SSharePickerPayload parseSharePickerRequest(const QVariantMap& request) {
        SSharePickerPayload payload;
        payload.allowTokenByDefault = request.value(QStringLiteral("allowTokenByDefault")).toBool();
        payload.windows             = parseWindowSharingList(request.value(QStringLiteral("windowList")).toString());
        payload.outputs             = parseOutputSharingList(request.value(QStringLiteral("outputList")).toString());
        payload.workspaces = parseWorkspaceSharingLists(request.value(QStringLiteral("workspaceListV3")).toString(), request.value(QStringLiteral("workspaceListV2")).toString(),
                                                        request.value(QStringLiteral("workspaceListLegacy")).toString());
        return payload;
    }

    QVariantList windowsToVariantList(const QList<SShareWindowEntry>& windows) {
        QVariantList list;
        list.reserve(windows.size());
        for (const SShareWindowEntry& window : windows) {
            QVariantMap item;
            item.insert(QStringLiteral("handleLo"), window.handleLo);
            item.insert(QStringLiteral("windowClass"), window.windowClass);
            item.insert(QStringLiteral("title"), window.title);
            item.insert(QStringLiteral("hyprlandAddress"), QString::number(window.hyprlandAddress));
            item.insert(QStringLiteral("addressHex"), window.addressHex);
            list.append(item);
        }
        return list;
    }

    QVariantList outputsToVariantList(const QList<SShareOutputEntry>& outputs) {
        QVariantList list;
        list.reserve(outputs.size());
        for (const SShareOutputEntry& output : outputs) {
            QVariantMap item;
            item.insert(QStringLiteral("name"), output.name);
            item.insert(QStringLiteral("x"), output.x);
            item.insert(QStringLiteral("y"), output.y);
            item.insert(QStringLiteral("width"), output.width);
            item.insert(QStringLiteral("height"), output.height);
            list.append(item);
        }
        return list;
    }

    QVariantList workspacesToVariantList(const QList<SShareWorkspaceEntry>& workspaces) {
        QVariantList list;
        list.reserve(workspaces.size());
        for (const SShareWorkspaceEntry& workspace : workspaces) {
            QVariantMap item;
            item.insert(QStringLiteral("trackerId"), QString::number(workspace.trackerId));
            item.insert(QStringLiteral("name"), workspace.name);
            item.insert(QStringLiteral("outputs"), workspace.outputs);
            list.append(item);
        }
        return list;
    }

    QString formatScreenSelection(const QString& outputName, bool allowToken) {
        const QString trimmed = outputName.trimmed();
        if (trimmed.isEmpty() || containsControlLineBreak(trimmed))
            return {};
        return selectionPrefix(allowToken) + QStringLiteral("screen:") + trimmed;
    }

    QString formatWindowSelection(quint32 handleLo, bool allowToken) {
        return selectionPrefix(allowToken) + QStringLiteral("window:") + QString::number(handleLo);
    }

    QString formatWorkspaceSelection(quint64 trackerId, const QString& name, bool allowToken) {
        if (trackerId > 0)
            return selectionPrefix(allowToken) + QStringLiteral("workspace-id:") + QString::number(trackerId);

        const QString trimmed = name.trimmed();
        if (trimmed.isEmpty() || containsControlLineBreak(trimmed))
            return {};
        return selectionPrefix(allowToken) + QStringLiteral("workspace:") + trimmed;
    }

    QString formatRegionSelection(const QString& outputName, int x, int y, int width, int height, bool allowToken) {
        const QString trimmed = outputName.trimmed();
        if (trimmed.isEmpty() || containsControlLineBreak(trimmed))
            return {};
        if (x < 0 || y < 0 || width <= 0 || height <= 0)
            return {};
        constexpr int maxCoord = std::numeric_limits<int>::max();
        if (x > maxCoord || y > maxCoord || width > maxCoord || height > maxCoord)
            return {};

        return selectionPrefix(allowToken) + QStringLiteral("region:%1@%2,%3,%4,%5").arg(trimmed).arg(x).arg(y).arg(width).arg(height);
    }

} // namespace vast
