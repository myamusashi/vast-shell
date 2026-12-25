#pragma once

#include "VpnTypes.hpp"

#include <qstring.h>
#include <qstringlist.h>
#include <qtypes.h>
#include <qvariant.h>

namespace vast {

    struct SVpnParseResult {
        bool                 ok{false};
        EVpnProtocol         protocol{EVpnProtocol::Other};
        QString              name;
        QString              errorCode;
        QString              errorDetail;
        NmConnectionSettings settings;
        QStringList          createdFiles;
    };

    namespace vpn_parse {

        [[nodiscard]] bool            isValidWireGuardKey(const QString& keyText);
        [[nodiscard]] bool            parseCidrParts(const QString& cidrText, QString& ipOut, quint32& prefixOut, bool& isIpv6Out);
        [[nodiscard]] bool            isValidCidr(const QString& cidrText, bool* isIpv6Out = nullptr);
        [[nodiscard]] bool            isValidEndpoint(const QString& endpointText);
        [[nodiscard]] QString         sanitizeInterfaceName(const QString& rawName);
        [[nodiscard]] QString         stripInlineComment(const QString& line);
        [[nodiscard]] QStringList     splitCsvTrimmed(const QString& value);
        [[nodiscard]] QVariantMap     buildIpSectionFromLists(const QStringList& cidrs, const QStringList& dnsServers, bool ipv6);
        [[nodiscard]] SVpnParseResult makeParseError(const QString& code, const QString& detail = {});

    } // namespace vpn_parse

} // namespace vast
