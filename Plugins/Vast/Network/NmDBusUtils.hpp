#pragma once

#include "VpnTypes.hpp"

#include <qbytearray.h>
#include <qdbusextratypes.h>
#include <qlist.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qvariant.h>

namespace vast::nm_dbus {

    [[nodiscard]] bool                   isValidObjectPath(const QString& path);
    [[nodiscard]] NmStringMap            extractStringMap(const QVariant& value);
    [[nodiscard]] NmVariantMapList       extractVariantMapList(const QVariant& value);
    [[nodiscard]] QList<QByteArray>      extractByteArrayList(const QVariant& value);
    [[nodiscard]] QList<QDBusObjectPath> extractObjectPathList(const QVariant& value);
    [[nodiscard]] QString                pickPrimaryAddress(const NmVariantMapList& entries, bool ipv6);
    [[nodiscard]] QStringList            extractDnsServers(const QVariantMap& props, bool ipv6);

} // namespace vast::nm_dbus
