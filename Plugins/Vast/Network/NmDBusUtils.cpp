#include "NmDBusUtils.hpp"

#include "NetworkSettingsCodec.hpp"

#include <qdbusargument.h>

namespace vast::nm_dbus {

    bool isValidObjectPath(const QString& path) {
        return !path.isEmpty() && path != QStringLiteral("/");
    }

    NmStringMap extractStringMap(const QVariant& value) {
        NmStringMap out;
        if (!value.isValid() || value.isNull())
            return out;
        if (value.canConvert<NmStringMap>())
            return value.value<NmStringMap>();
        if (value.canConvert<QDBusArgument>()) {
            const auto arg = value.value<QDBusArgument>();
            if (arg.currentType() == QDBusArgument::MapType) {
                arg.beginMap();
                while (!arg.atEnd()) {
                    arg.beginMapEntry();
                    QString k;
                    QString v;
                    arg >> k >> v;
                    arg.endMapEntry();
                    out.insert(k, v);
                }
                arg.endMap();
                return out;
            }
        }
        const QVariantMap map = value.toMap();
        for (auto it = map.constBegin(); it != map.constEnd(); ++it)
            out.insert(it.key(), it.value().toString());
        return out;
    }

    NmVariantMapList extractVariantMapList(const QVariant& value) {
        NmVariantMapList out;
        if (!value.isValid() || value.isNull())
            return out;
        if (value.canConvert<NmVariantMapList>())
            return value.value<NmVariantMapList>();
        if (value.canConvert<QDBusArgument>()) {
            const auto arg = value.value<QDBusArgument>();
            if (arg.currentType() == QDBusArgument::ArrayType) {
                arg.beginArray();
                while (!arg.atEnd()) {
                    QVariantMap entry;
                    arg >> entry;
                    out.append(entry);
                }
                arg.endArray();
                return out;
            }
        }
        const QVariantList list = value.toList();
        out.reserve(list.size());
        for (const QVariant& item : list)
            out.append(item.toMap());
        return out;
    }

    QList<QByteArray> extractByteArrayList(const QVariant& value) {
        QList<QByteArray> items;
        if (!value.isValid() || value.isNull())
            return items;
        if (value.canConvert<QDBusArgument>()) {
            const auto arg = value.value<QDBusArgument>();
            if (arg.currentType() == QDBusArgument::ArrayType) {
                arg.beginArray();
                while (!arg.atEnd()) {
                    QByteArray bytes;
                    arg >> bytes;
                    items.append(bytes);
                }
                arg.endArray();
            }
            return items;
        }
        const QVariantList list = value.toList();
        items.reserve(list.size());
        for (const QVariant& entry : list)
            items.append(entry.toByteArray());
        return items;
    }

    QList<QDBusObjectPath> extractObjectPathList(const QVariant& value) {
        QList<QDBusObjectPath> paths;
        if (!value.isValid() || value.isNull())
            return paths;
        if (value.canConvert<QList<QDBusObjectPath>>())
            return value.value<QList<QDBusObjectPath>>();
        if (value.canConvert<QDBusArgument>()) {
            const auto arg = value.value<QDBusArgument>();
            if (arg.currentType() == QDBusArgument::ArrayType) {
                arg.beginArray();
                while (!arg.atEnd()) {
                    QDBusObjectPath path;
                    arg >> path;
                    paths.append(path);
                }
                arg.endArray();
            }
        }
        return paths;
    }

    QString pickPrimaryAddress(const NmVariantMapList& entries, bool ipv6) {
        QString fallback;
        for (const QVariantMap& entry : entries) {
            const QString addr = entry.value(QStringLiteral("address")).toString().trimmed();
            if (addr.isEmpty())
                continue;
            const uint    prefix    = entry.value(QStringLiteral("prefix")).toUInt();
            const QString formatted = prefix > 0U ? QStringLiteral("%1/%2").arg(addr).arg(prefix) : addr;
            if (!ipv6)
                return formatted;
            if (!addr.startsWith(QStringLiteral("fe80:"), Qt::CaseInsensitive))
                return formatted;
            if (fallback.isEmpty())
                fallback = formatted;
        }
        return fallback;
    }

    QStringList extractDnsServers(const QVariantMap& props, bool ipv6) {
        QStringList            servers;
        const NmVariantMapList nsData = extractVariantMapList(props.value(QStringLiteral("NameserverData")));
        servers.reserve(nsData.size());
        for (const QVariantMap& entry : nsData) {
            const QString addr = entry.value(QStringLiteral("address")).toString().trimmed();
            if (!addr.isEmpty() && !servers.contains(addr))
                servers.append(addr);
        }
        if (!servers.isEmpty() || !ipv6)
            return servers;

        const QList<QByteArray> rawNs = extractByteArrayList(props.value(QStringLiteral("Nameservers")));
        for (const QByteArray& bytes : rawNs) {
            if (bytes.size() != 16)
                continue;
            const QString addr = CNetworkSettingsCodec::decodeIpv6Bytes(bytes);
            if (!addr.isEmpty() && !servers.contains(addr))
                servers.append(addr);
        }
        return servers;
    }

} // namespace vast::nm_dbus
