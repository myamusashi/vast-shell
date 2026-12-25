#pragma once

#include "VpnParseUtils.hpp"

#include <qstring.h>
#include <qvariant.h>

namespace vast {

    // Facade coordinating config file auto-detection, generic NetworkManager VPN
    // settings serialization, and delegation to protocol-specific codecs.
    class CVpnConfigParser final {
      public:
        [[nodiscard]] static bool            isValidWireGuardKey(const QString& keyText);
        [[nodiscard]] static bool            isValidCidr(const QString& cidrText, bool* isIpv6Out = nullptr);
        [[nodiscard]] static bool            isValidEndpoint(const QString& endpointText);
        [[nodiscard]] static QString         sanitizeInterfaceName(const QString& rawName);

        [[nodiscard]] static SVpnParseResult parseWireGuardConfig(const QString& content, const QString& fallbackName);
        [[nodiscard]] static SVpnParseResult parseOpenVpnConfig(const QString& content, const QString& fallbackName, const QString& certOutputDir);
        [[nodiscard]] static SVpnParseResult parseConfigFile(const QString& filePath, const QString& preferredType, const QString& certOutputDir);

        [[nodiscard]] static SVpnParseResult buildWireGuardSettings(const QVariantMap& form);
        [[nodiscard]] static SVpnParseResult buildOpenVpnSettings(const QVariantMap& form);
        [[nodiscard]] static SVpnParseResult buildGenericNmVpnSettings(const QVariantMap& form);

        [[nodiscard]] static QVariantMap     readWireGuardForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets);
        [[nodiscard]] static QVariantMap     readOpenVpnForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets);
        [[nodiscard]] static QVariantMap     readGenericNmVpnForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets);
    };

} // namespace vast
