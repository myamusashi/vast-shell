#pragma once

#include "VpnParseUtils.hpp"

#include <qstring.h>
#include <qvariant.h>

namespace vast {

    // Stateless codec between OpenVPN (.ovpn) files, OpenVPN QML forms, and
    // NetworkManager `org.freedesktop.NetworkManager.openvpn` D-Bus settings.
    class COpenVpnConfigCodec final {
      public:
        [[nodiscard]] static SVpnParseResult parseConfig(const QString& content, const QString& fallbackName, const QString& certOutputDir);
        [[nodiscard]] static SVpnParseResult buildSettings(const QVariantMap& form);
        [[nodiscard]] static QVariantMap     readForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets);
    };

} // namespace vast
