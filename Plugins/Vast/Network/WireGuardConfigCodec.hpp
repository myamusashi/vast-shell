#pragma once

#include "VpnParseUtils.hpp"

#include <qstring.h>
#include <qvariant.h>

namespace vast {

    // Stateless codec between wg-quick (.conf), WireGuard QML forms, and
    // NetworkManager `wireguard` D-Bus settings dictionaries.
    class CWireGuardConfigCodec final {
      public:
        [[nodiscard]] static SVpnParseResult parseConfig(const QString& content, const QString& fallbackName);
        [[nodiscard]] static SVpnParseResult buildSettings(const QVariantMap& form);
        [[nodiscard]] static QVariantMap     readForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets);
    };

} // namespace vast
