#include "VpnParseUtils.hpp"

#include "NetworkSettingsCodec.hpp"

#include <qbytearray.h>

#include <algorithm>

namespace vast::vpn_parse {

    bool isValidWireGuardKey(const QString& keyText) {
        const QString trimmed = keyText.trimmed();
        if (trimmed.size() != 44 || !trimmed.endsWith(u'='))
            return false;

        const QByteArray raw = QByteArray::fromBase64(trimmed.toLatin1(), QByteArray::Base64Encoding | QByteArray::AbortOnBase64DecodingErrors);
        return raw.size() == 32 && QString::fromLatin1(raw.toBase64()) == trimmed;
    }

    bool parseCidrParts(const QString& cidrText, QString& ipOut, quint32& prefixOut, bool& isIpv6Out) {
        const QString   trimmed = cidrText.trimmed();
        const qsizetype slash   = trimmed.lastIndexOf(u'/');
        const QString   ipPart  = slash >= 0 ? trimmed.left(slash).trimmed() : trimmed;

        const bool      v4 = CNetworkSettingsCodec::isValidIpv4(ipPart);
        const bool      v6 = !v4 && CNetworkSettingsCodec::isValidIpv6(ipPart);
        if (!v4 && !v6)
            return false;

        const quint32 maxPrefix = v6 ? 128U : 32U;
        quint32       prefix    = maxPrefix;
        if (slash >= 0) {
            bool       ok     = false;
            const uint parsed = trimmed.mid(slash + 1).trimmed().toUInt(&ok);
            if (!ok || parsed > maxPrefix)
                return false;
            prefix = static_cast<quint32>(parsed);
        }

        ipOut     = ipPart;
        prefixOut = prefix;
        isIpv6Out = v6;
        return true;
    }

    bool isValidCidr(const QString& cidrText, bool* isIpv6Out) {
        QString ip;
        quint32 prefix = 0;
        bool    isV6   = false;
        if (!parseCidrParts(cidrText, ip, prefix, isV6))
            return false;
        if (isIpv6Out != nullptr)
            *isIpv6Out = isV6;
        return true;
    }

    bool isValidEndpoint(const QString& endpointText) {
        const QString trimmed = endpointText.trimmed();
        if (trimmed.isEmpty())
            return false;

        QString hostPart;
        QString portPart;
        if (trimmed.startsWith(u'[')) {
            const qsizetype closeBracket = trimmed.indexOf(u']');
            if (closeBracket < 2 || closeBracket + 2 > trimmed.size() || trimmed[closeBracket + 1] != u':')
                return false;
            hostPart = trimmed.mid(1, closeBracket - 1);
            portPart = trimmed.mid(closeBracket + 2);
        } else {
            const qsizetype colon = trimmed.lastIndexOf(u':');
            if (colon <= 0 || colon == trimmed.size() - 1)
                return false;
            hostPart = trimmed.left(colon);
            portPart = trimmed.mid(colon + 1);
        }

        bool       ok   = false;
        const uint port = portPart.toUInt(&ok);
        if (!ok || port < 1U || port > 65535U)
            return false;

        return !hostPart.isEmpty() && !hostPart.contains(u' ');
    }

    QString sanitizeInterfaceName(const QString& rawName) {
        QString out;
        out.reserve(15);
        const QString trimmed = rawName.trimmed();
        for (const QChar ch : trimmed) {
            if (ch.isLetterOrNumber() || ch == u'-' || ch == u'_')
                out.append(ch.toLower());
            else if (ch.isSpace() && !out.isEmpty() && !out.endsWith(u'-'))
                out.append(u'-');
            if (out.size() >= 15)
                break;
        }
        while (out.startsWith(u'-'))
            out.remove(0, 1);
        while (out.endsWith(u'-'))
            out.chop(1);
        return out.isEmpty() ? QStringLiteral("wg0") : out;
    }

    QString stripInlineComment(const QString& line) {
        const qsizetype hashIdx = line.indexOf(u'#');
        const qsizetype semiIdx = line.indexOf(u';');
        qsizetype       cut     = -1;
        if (hashIdx >= 0 && semiIdx >= 0)
            cut = std::min(hashIdx, semiIdx);
        else if (hashIdx >= 0)
            cut = hashIdx;
        else if (semiIdx >= 0)
            cut = semiIdx;
        return (cut >= 0 ? line.left(cut) : line).trimmed();
    }

    QStringList splitCsvTrimmed(const QString& value) {
        QStringList result;
        const auto  parts = value.split(u',', Qt::SkipEmptyParts);
        result.reserve(parts.size());
        for (const QString& part : parts) {
            const QString trimmed = part.trimmed();
            if (!trimmed.isEmpty())
                result.append(trimmed);
        }
        return result;
    }

    QVariantMap buildIpSectionFromLists(const QStringList& cidrs, const QStringList& dnsServers, bool ipv6) {
        NmVariantMapList addressData;
        for (const QString& cidr : cidrs) {
            QString ip;
            quint32 prefix = 0;
            bool    isV6   = false;
            if (!parseCidrParts(cidr, ip, prefix, isV6) || isV6 != ipv6)
                continue;
            addressData.append(QVariantMap{
                {QStringLiteral("address"), ip},
                {QStringLiteral("prefix"), prefix},
            });
        }

        QVariantMap section;
        if (addressData.isEmpty()) {
            section.insert(QStringLiteral("method"), QStringLiteral("disabled"));
            return section;
        }

        section.insert(QStringLiteral("method"), QStringLiteral("manual"));
        section.insert(QStringLiteral("address-data"), QVariant::fromValue(addressData));

        QVariantList encodedDns;
        encodedDns.reserve(dnsServers.size());
        for (const QString& dns : dnsServers) {
            const QString trimmed = dns.trimmed();
            if (ipv6 && CNetworkSettingsCodec::isValidIpv6(trimmed))
                encodedDns.append(CNetworkSettingsCodec::encodeIpv6Bytes(trimmed));
            else if (!ipv6 && CNetworkSettingsCodec::isValidIpv4(trimmed))
                encodedDns.append(CNetworkSettingsCodec::encodeIpv4Uint32(trimmed));
        }
        if (!encodedDns.isEmpty())
            section.insert(QStringLiteral("dns"), encodedDns);

        return section;
    }

    SVpnParseResult makeParseError(const QString& code, const QString& detail) {
        SVpnParseResult res;
        res.ok          = false;
        res.errorCode   = code;
        res.errorDetail = detail;
        return res;
    }

} // namespace vast::vpn_parse
