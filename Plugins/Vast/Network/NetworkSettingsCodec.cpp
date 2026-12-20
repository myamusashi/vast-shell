#include "NetworkSettingsCodec.hpp"

#include <qlist.h>
#include <qmetaobject.h>
#include <qmetatype.h>
#include <qregularexpression.h>
#include <qstringview.h>

#include <algorithm>
#include <array>
#include <bit>
#include <cmath>
#include <cstdint>
#include <optional>
#include <vector>

namespace vast {

    namespace {

        [[nodiscard]] QVariant jsonNull() {
            return QVariant::fromValue(nullptr);
        }

        [[nodiscard]] std::optional<std::array<uint8_t, 4>> parseIpv4Octets(const QString& ipText) {
            const QString trimmed = ipText.trimmed();
            if (trimmed.isEmpty())
                return std::nullopt;

            const auto parts = QStringView(trimmed).split(u'.');
            if (parts.size() != 4)
                return std::nullopt;

            std::array<uint8_t, 4> octets{};
            for (qsizetype i = 0; i < 4; ++i) {
                const QStringView token = parts[i];
                if (token.isEmpty() || token.size() > 3)
                    return std::nullopt;
                if (token.size() > 1 && token.startsWith(u'0'))
                    return std::nullopt;
                for (const QChar ch : token) {
                    if (!ch.isDigit())
                        return std::nullopt;
                }
                bool      ok     = false;
                const int parsed = token.toInt(&ok);
                if (!ok || parsed < 0 || parsed > 255)
                    return std::nullopt;
                octets[static_cast<size_t>(i)] = static_cast<uint8_t>(parsed);
            }
            return octets;
        }

        [[nodiscard]] std::optional<std::vector<uint16_t>> parseIpv6Section(QStringView sectionText) {
            if (sectionText.isEmpty())
                return std::vector<uint16_t>{};

            const auto            tokens = sectionText.split(u':');
            std::vector<uint16_t> result;
            result.reserve(static_cast<size_t>(tokens.size()) + 1);

            for (qsizetype i = 0; i < tokens.size(); ++i) {
                const QStringView token = tokens[i];
                if (token.contains(u'.')) {
                    if (i != tokens.size() - 1)
                        return std::nullopt;
                    const auto octets = parseIpv4Octets(token.toString());
                    if (!octets)
                        return std::nullopt;
                    result.push_back(static_cast<uint16_t>((static_cast<uint16_t>((*octets)[0]) << 8U) | (*octets)[1]));
                    result.push_back(static_cast<uint16_t>((static_cast<uint16_t>((*octets)[2]) << 8U) | (*octets)[3]));
                } else {
                    if (token.isEmpty() || token.size() > 4)
                        return std::nullopt;
                    for (const QChar ch : token) {
                        const ushort u     = ch.unicode();
                        const bool   isHex = (u >= '0' && u <= '9') || (u >= 'a' && u <= 'f') || (u >= 'A' && u <= 'F');
                        if (!isHex)
                            return std::nullopt;
                    }
                    bool       ok     = false;
                    const uint parsed = token.toUInt(&ok, 16);
                    if (!ok || parsed > 0xFFFFU)
                        return std::nullopt;
                    result.push_back(static_cast<uint16_t>(parsed));
                }
            }
            return result;
        }

        [[nodiscard]] std::optional<std::array<uint16_t, 8>> expandIpv6Hextets(const QString& ipText) {
            const QString trimmed = ipText.trimmed();
            if (trimmed.isEmpty())
                return std::nullopt;

            const QStringView view(trimmed);
            const qsizetype   firstDouble = view.indexOf(u"::");
            if (firstDouble == -1) {
                const auto groups = parseIpv6Section(view);
                if (!groups || groups->size() != 8)
                    return std::nullopt;
                std::array<uint16_t, 8> out{};
                for (size_t i = 0; i < 8; ++i)
                    out[i] = (*groups)[i];
                return out;
            }

            // Reject more than one "::"
            if (view.indexOf(u"::", firstDouble + 2) != -1)
                return std::nullopt;

            const auto leftGroups = parseIpv6Section(view.left(firstDouble));
            if (!leftGroups)
                return std::nullopt;

            const auto rightGroups = parseIpv6Section(view.mid(firstDouble + 2));
            if (!rightGroups)
                return std::nullopt;

            const size_t totalExplicit = leftGroups->size() + rightGroups->size();
            if (totalExplicit >= 8)
                return std::nullopt;

            const size_t            missingZeros = 8 - totalExplicit;
            std::array<uint16_t, 8> out{};
            size_t                  cursor = 0;
            for (const uint16_t g : *leftGroups)
                out[cursor++] = g;
            for (size_t z = 0; z < missingZeros; ++z)
                out[cursor++] = 0;
            for (const uint16_t g : *rightGroups)
                out[cursor++] = g;
            return out;
        }

        [[nodiscard]] bool isSignedIntegerText(const QString& text) {
            static const QRegularExpression signedIntRe(QStringLiteral("^-?\\d+$"));
            return signedIntRe.match(text).hasMatch();
        }

        [[nodiscard]] bool isUnsignedIntegerText(const QString& text) {
            static const QRegularExpression unsignedIntRe(QStringLiteral("^\\d+$"));
            return unsignedIntRe.match(text).hasMatch();
        }

        [[nodiscard]] bool isHex64Key(const QString& text) {
            static const QRegularExpression hex64Re(QStringLiteral("^[0-9a-fA-F]{64}$"));
            return hex64Re.match(text).hasMatch();
        }

        [[nodiscard]] QVariantList readAddressList(const QVariantMap& section, int defaultPrefix) {
            const QVariant rawAddresses = section.value(QStringLiteral("address-data"));
            if (!rawAddresses.canConvert<QVariantList>())
                return {};

            const QVariantList addressData = rawAddresses.toList();
            QVariantList       entries;
            entries.reserve(addressData.size());

            for (const QVariant& itemVar : addressData) {
                const QVariantMap item    = itemVar.toMap();
                const QString     address = item.value(QStringLiteral("address")).toString();
                if (address.isEmpty())
                    continue;
                const QVariant prefixVar = item.value(QStringLiteral("prefix"));
                const QString  prefixStr = prefixVar.isValid() && !prefixVar.isNull() ? prefixVar.toString() : QString::number(defaultPrefix);
                entries.append(QVariantMap{
                    {QStringLiteral("address"), address},
                    {QStringLiteral("prefix"), prefixStr},
                });
            }
            return entries;
        }

        [[nodiscard]] QVariantList normalizeAddressesForComparison(const QVariantList& addresses) {
            QVariantList out;
            out.reserve(addresses.size());
            for (const QVariant& entryVar : addresses) {
                const QVariantMap entry = entryVar.toMap();
                out.append(QVariantMap{
                    {QStringLiteral("address"), entry.value(QStringLiteral("address")).toString()},
                    {QStringLiteral("prefix"), entry.value(QStringLiteral("prefix")).toString()},
                });
            }
            return out;
        }

        [[nodiscard]] QString readDnsSearchText(const QVariantMap& section) {
            const QVariant rawSearch = section.value(QStringLiteral("dns-search"));
            if (!rawSearch.canConvert<QVariantList>())
                return {};
            const QVariantList searchList = rawSearch.toList();
            QStringList        items;
            items.reserve(searchList.size());
            for (const QVariant& v : searchList)
                items.append(v.toString());
            return items.join(QStringLiteral(", "));
        }

        [[nodiscard]] QVariantMap makeValidationError(const QString& code, const QString& label = {}, const QString& value = {}, int maxPrefix = 0) {
            return QVariantMap{
                {QStringLiteral("valid"), false}, {QStringLiteral("code"), code},           {QStringLiteral("label"), label},
                {QStringLiteral("value"), value}, {QStringLiteral("maxPrefix"), maxPrefix},
            };
        }

        [[nodiscard]] QVariantMap makeValidationOk() {
            return QVariantMap{
                {QStringLiteral("valid"), true},      {QStringLiteral("code"), QString{}}, {QStringLiteral("label"), QString{}},
                {QStringLiteral("value"), QString{}}, {QStringLiteral("maxPrefix"), 0},
            };
        }

    } // namespace

    CNetworkSettingsCodec::CNetworkSettingsCodec(QObject* parent) : QObject(parent) {}

    bool CNetworkSettingsCodec::isValidIpv4(const QString& ipText) {
        return parseIpv4Octets(ipText).has_value();
    }

    bool CNetworkSettingsCodec::isValidIpv6(const QString& ipText) {
        return expandIpv6Hextets(ipText).has_value();
    }

    quint32 CNetworkSettingsCodec::encodeIpv4Uint32(const QString& ipText) {
        const auto octets = parseIpv4Octets(ipText);
        if (!octets)
            return 0;

        if constexpr (std::endian::native == std::endian::little) {
            return static_cast<quint32>((*octets)[0]) | (static_cast<quint32>((*octets)[1]) << 8U) | (static_cast<quint32>((*octets)[2]) << 16U) |
                (static_cast<quint32>((*octets)[3]) << 24U);
        } else {
            return (static_cast<quint32>((*octets)[0]) << 24U) | (static_cast<quint32>((*octets)[1]) << 16U) | (static_cast<quint32>((*octets)[2]) << 8U) |
                static_cast<quint32>((*octets)[3]);
        }
    }

    QString CNetworkSettingsCodec::decodeIpv4Uint32(const QVariant& value) {
        if (value.typeId() == QMetaType::QString)
            return value.toString().trimmed();

        bool         ok  = false;
        const double num = value.toDouble(&ok);
        if (!ok || !std::isfinite(num))
            return {};

        const auto unsignedValue = static_cast<uint32_t>(static_cast<int64_t>(num));
        if constexpr (std::endian::native == std::endian::little) {
            return QStringLiteral("%1.%2.%3.%4")
                .arg(unsignedValue & 0xFFU)
                .arg((unsignedValue >> 8U) & 0xFFU)
                .arg((unsignedValue >> 16U) & 0xFFU)
                .arg((unsignedValue >> 24U) & 0xFFU);
        } else {
            return QStringLiteral("%1.%2.%3.%4")
                .arg((unsignedValue >> 24U) & 0xFFU)
                .arg((unsignedValue >> 16U) & 0xFFU)
                .arg((unsignedValue >> 8U) & 0xFFU)
                .arg(unsignedValue & 0xFFU);
        }
    }

    QByteArray CNetworkSettingsCodec::encodeIpv6Bytes(const QString& ipText) {
        QByteArray bytes(16, '\0');
        const auto groups = expandIpv6Hextets(ipText);
        if (!groups)
            return bytes;

        for (size_t i = 0; i < 8; ++i) {
            bytes[static_cast<qsizetype>(i) * 2]     = static_cast<char>(((*groups)[i] >> 8U) & 0xFFU);
            bytes[static_cast<qsizetype>(i) * 2 + 1] = static_cast<char>((*groups)[i] & 0xFFU);
        }
        return bytes;
    }

    QString CNetworkSettingsCodec::decodeIpv6Bytes(const QVariant& value) {
        if (value.typeId() == QMetaType::QString)
            return value.toString().trimmed();

        std::array<uint8_t, 16> rawBytes{};
        if (value.typeId() == QMetaType::QByteArray) {
            const QByteArray bytes = value.toByteArray();
            if (bytes.size() != 16)
                return {};
            for (qsizetype i = 0; i < 16; ++i)
                rawBytes[static_cast<size_t>(i)] = static_cast<uint8_t>(bytes[i]);
        } else if (value.canConvert<QVariantList>()) {
            const QVariantList list = value.toList();
            if (list.size() != 16)
                return {};
            for (qsizetype i = 0; i < 16; ++i)
                rawBytes[static_cast<size_t>(i)] = static_cast<uint8_t>(list[i].toInt() & 0xFF);
        } else {
            return {};
        }

        std::array<uint16_t, 8> groups{};
        for (size_t i = 0; i < 8; ++i) {
            const auto high = static_cast<uint16_t>(rawBytes[i * 2]);
            const auto low  = static_cast<uint16_t>(rawBytes[i * 2 + 1]);
            groups[i]       = static_cast<uint16_t>((high << 8U) | low);
        }

        int bestStart    = -1;
        int bestLength   = 0;
        int currentStart = -1;
        int currentLen   = 0;

        for (int i = 0; i < 8; ++i) {
            if (groups[static_cast<size_t>(i)] == 0) {
                if (currentStart == -1)
                    currentStart = i;
                ++currentLen;
                if (currentLen > bestLength) {
                    bestStart  = currentStart;
                    bestLength = currentLen;
                }
            } else {
                currentStart = -1;
                currentLen   = 0;
            }
        }

        auto joinRange = [&groups](int begin, int end) {
            QStringList parts;
            parts.reserve(end - begin);
            for (int i = begin; i < end; ++i)
                parts.append(QString::number(groups[static_cast<size_t>(i)], 16));
            return parts.join(u':');
        };

        if (bestLength < 2)
            return joinRange(0, 8);

        return joinRange(0, bestStart) + QStringLiteral("::") + joinRange(bestStart + bestLength, 8);
    }

    QStringList CNetworkSettingsCodec::parseCsvList(const QString& text) {
        static const QRegularExpression separatorRe(QStringLiteral("[\\s,;]+"));
        const QStringList               rawParts = text.split(separatorRe, Qt::SkipEmptyParts);
        QStringList                     result;
        result.reserve(rawParts.size());
        for (const QString& part : rawParts) {
            const QString trimmed = part.trimmed();
            if (!trimmed.isEmpty())
                result.append(trimmed);
        }
        return result;
    }

    QVariantMap CNetworkSettingsCodec::readFormState(const QVariantMap& rawSettings, const QString& fallbackId, const QString& fallbackUuid, bool wirelessMode) {
        const QVariantMap connection   = rawSettings.value(QStringLiteral("connection")).toMap();
        const QVariantMap wireless     = rawSettings.value(QStringLiteral("802-11-wireless")).toMap();
        const QVariantMap wifiSecurity = rawSettings.value(QStringLiteral("802-11-wireless-security")).toMap();
        const QVariantMap ethernet     = rawSettings.value(QStringLiteral("802-3-ethernet")).toMap();
        const QVariantMap ipv4         = rawSettings.value(QStringLiteral("ipv4")).toMap();
        const QVariantMap ipv6         = rawSettings.value(QStringLiteral("ipv6")).toMap();
        const QString     keyMgmt      = wifiSecurity.value(QStringLiteral("key-mgmt")).toString();

        auto              readDns = [](const QVariantMap& section, bool ipv6Mode) -> QString {
            const QVariant dnsDataVar = section.value(QStringLiteral("dns-data"));
            if (dnsDataVar.canConvert<QVariantList>()) {
                const QVariantList dnsData = dnsDataVar.toList();
                if (!dnsData.isEmpty()) {
                    QStringList entries;
                    entries.reserve(dnsData.size());
                    for (const QVariant& item : dnsData) {
                        const QString trimmed = item.toString().trimmed();
                        if (!trimmed.isEmpty())
                            entries.append(trimmed);
                    }
                    return entries.join(QStringLiteral(", "));
                }
            }

            const QVariant dnsRawVar = section.value(QStringLiteral("dns"));
            if (!dnsRawVar.canConvert<QVariantList>())
                return {};
            const QVariantList dnsRaw = dnsRawVar.toList();
            if (dnsRaw.isEmpty())
                return {};

            QStringList decoded;
            decoded.reserve(dnsRaw.size());
            for (const QVariant& item : dnsRaw) {
                const QString text = ipv6Mode ? decodeIpv6Bytes(item) : decodeIpv4Uint32(item);
                if (!text.isEmpty())
                    decoded.append(text);
            }
            return decoded.join(QStringLiteral(", "));
        };

        const QVariant autoconnectVar = connection.value(QStringLiteral("autoconnect"));
        const bool     autoconnect    = autoconnectVar.isValid() && !autoconnectVar.isNull() ? autoconnectVar.toBool() : true;

        const QVariant priorityVar = connection.value(QStringLiteral("autoconnect-priority"));
        const int      priority    = priorityVar.isValid() && !priorityVar.isNull() ? priorityVar.toInt() : 0;

        const QVariant meteredVar = connection.value(QStringLiteral("metered"));
        const int      metered    = meteredVar.isValid() && !meteredVar.isNull() ? meteredVar.toInt() : 0;

        const QVariant mtuVar   = ethernet.value(QStringLiteral("mtu"));
        const int      mtuValue = mtuVar.isValid() && !mtuVar.isNull() ? mtuVar.toInt() : 0;

        const QVariant ip6PrivacyVar = ipv6.value(QStringLiteral("ip6-privacy"));
        const int      ip6Privacy    = ip6PrivacyVar.isValid() && !ip6PrivacyVar.isNull() ? ip6PrivacyVar.toInt() : -1;

        const QString  connId   = connection.contains(QStringLiteral("id")) ? connection.value(QStringLiteral("id")).toString() : fallbackId;
        const QString  connUuid = connection.contains(QStringLiteral("uuid")) ? connection.value(QStringLiteral("uuid")).toString() : fallbackUuid;

        const QString  ipv4Method = ipv4.contains(QStringLiteral("method")) ? ipv4.value(QStringLiteral("method")).toString() : QStringLiteral("auto");
        const QString  ipv6Method = ipv6.contains(QStringLiteral("method")) ? ipv6.value(QStringLiteral("method")).toString() : QStringLiteral("auto");

        return QVariantMap{
            {QStringLiteral("connection"),
             QVariantMap{
                 {QStringLiteral("id"), connId},
                 {QStringLiteral("uuid"), connUuid},
                 {QStringLiteral("autoconnect"), autoconnect},
                 {QStringLiteral("autoconnectPriority"), QString::number(priority)},
                 {QStringLiteral("metered"), metered},
                 {QStringLiteral("interfaceName"), connection.value(QStringLiteral("interface-name")).toString()},
             }},
            {QStringLiteral("wifi"),
             QVariantMap{
                 {QStringLiteral("band"), wireless.value(QStringLiteral("band")).toString()},
                 {QStringLiteral("hidden"), wireless.value(QStringLiteral("hidden")).toBool()},
                 {QStringLiteral("clonedMacAddress"), wireless.value(QStringLiteral("cloned-mac-address")).toString()},
                 {QStringLiteral("keyMgmt"), keyMgmt},
                 {QStringLiteral("supportsPsk"), wirelessMode && (keyMgmt == u"wpa-psk" || keyMgmt == u"sae")},
                 {QStringLiteral("password"), QString{}},
             }},
            {QStringLiteral("ethernet"),
             QVariantMap{
                 {QStringLiteral("autoNegotiate"), ethernet.value(QStringLiteral("auto-negotiate")).toBool()},
                 {QStringLiteral("mtu"), mtuValue > 0 ? QString::number(mtuValue) : QString{}},
                 {QStringLiteral("clonedMacAddress"), ethernet.value(QStringLiteral("cloned-mac-address")).toString()},
             }},
            {QStringLiteral("ipv4"),
             QVariantMap{
                 {QStringLiteral("method"), ipv4Method},
                 {QStringLiteral("addresses"), readAddressList(ipv4, 24)},
                 {QStringLiteral("gateway"), ipv4.value(QStringLiteral("gateway")).toString()},
                 {QStringLiteral("dnsText"), readDns(ipv4, false)},
                 {QStringLiteral("dnsSearchText"), readDnsSearchText(ipv4)},
                 {QStringLiteral("ignoreAutoDns"), ipv4.value(QStringLiteral("ignore-auto-dns")).toBool()},
                 {QStringLiteral("neverDefault"), ipv4.value(QStringLiteral("never-default")).toBool()},
             }},
            {QStringLiteral("ipv6"),
             QVariantMap{
                 {QStringLiteral("method"), ipv6Method},
                 {QStringLiteral("addresses"), readAddressList(ipv6, 64)},
                 {QStringLiteral("gateway"), ipv6.value(QStringLiteral("gateway")).toString()},
                 {QStringLiteral("dnsText"), readDns(ipv6, true)},
                 {QStringLiteral("dnsSearchText"), readDnsSearchText(ipv6)},
                 {QStringLiteral("ignoreAutoDns"), ipv6.value(QStringLiteral("ignore-auto-dns")).toBool()},
                 {QStringLiteral("neverDefault"), ipv6.value(QStringLiteral("never-default")).toBool()},
                 {QStringLiteral("ip6Privacy"), ip6Privacy},
             }},
        };
    }

    QVariantMap CNetworkSettingsCodec::buildIpPatch(const QVariantMap& originalConfig, const QVariantMap& editedConfig, bool ipv6Mode) {
        QVariantMap   patch;
        const QString editedMethod     = editedConfig.value(QStringLiteral("method")).toString();
        const QString originalMethod   = originalConfig.value(QStringLiteral("method")).toString();
        const bool    methodChanged    = editedMethod != originalMethod;
        const bool    disabledOrIgnore = editedMethod == u"disabled" || editedMethod == u"ignore";

        if (methodChanged)
            patch.insert(QStringLiteral("method"), editedMethod);

        const QVariantList originalAddresses = normalizeAddressesForComparison(originalConfig.value(QStringLiteral("addresses")).toList());
        const QVariantList editedAddresses   = normalizeAddressesForComparison(editedConfig.value(QStringLiteral("addresses")).toList());
        const bool         addressesChanged  = originalAddresses != editedAddresses;
        const QString      originalGateway   = originalConfig.value(QStringLiteral("gateway")).toString().trimmed();
        const QString      editedGateway     = editedConfig.value(QStringLiteral("gateway")).toString().trimmed();
        const bool         gatewayChanged    = originalGateway != editedGateway;

        if (editedMethod == u"manual") {
            if (methodChanged || addressesChanged) {
                QVariantList addressData;
                addressData.reserve(editedAddresses.size());
                for (const QVariant& entryVar : editedAddresses) {
                    const QVariantMap entry = entryVar.toMap();
                    addressData.append(QVariantMap{
                        {QStringLiteral("address"), entry.value(QStringLiteral("address")).toString().trimmed()},
                        {QStringLiteral("prefix"), static_cast<quint32>(entry.value(QStringLiteral("prefix")).toString().trimmed().toUInt())},
                    });
                }
                patch.insert(QStringLiteral("address-data"), addressData);
                patch.insert(QStringLiteral("addresses"), jsonNull());
            }
            if (methodChanged || gatewayChanged) {
                patch.insert(QStringLiteral("gateway"), editedGateway.isEmpty() ? jsonNull() : QVariant(editedGateway));
                patch.insert(QStringLiteral("addresses"), jsonNull());
            }
        } else if (originalMethod == u"manual") {
            patch.insert(QStringLiteral("address-data"), jsonNull());
            patch.insert(QStringLiteral("addresses"), jsonNull());
            patch.insert(QStringLiteral("gateway"), jsonNull());
        }

        const QStringList originalDnsList = parseCsvList(originalConfig.value(QStringLiteral("dnsText")).toString());
        const QStringList editedDnsList   = disabledOrIgnore ? QStringList{} : parseCsvList(editedConfig.value(QStringLiteral("dnsText")).toString());
        if (originalDnsList != editedDnsList || (methodChanged && disabledOrIgnore)) {
            if (editedDnsList.isEmpty()) {
                patch.insert(QStringLiteral("dns"), jsonNull());
                patch.insert(QStringLiteral("dns-data"), jsonNull());
            } else {
                QVariantList encodedDns;
                encodedDns.reserve(editedDnsList.size());
                for (const QString& ipText : editedDnsList) {
                    if (ipv6Mode)
                        encodedDns.append(encodeIpv6Bytes(ipText));
                    else
                        encodedDns.append(encodeIpv4Uint32(ipText));
                }
                patch.insert(QStringLiteral("dns"), encodedDns);
                patch.insert(QStringLiteral("dns-data"), jsonNull());
            }
        }

        const QStringList originalSearchList = parseCsvList(originalConfig.value(QStringLiteral("dnsSearchText")).toString());
        const QStringList editedSearchList   = disabledOrIgnore ? QStringList{} : parseCsvList(editedConfig.value(QStringLiteral("dnsSearchText")).toString());
        if (originalSearchList != editedSearchList || (methodChanged && disabledOrIgnore)) {
            if (editedSearchList.isEmpty()) {
                patch.insert(QStringLiteral("dns-search"), jsonNull());
            } else {
                QVariantList searchEntries;
                searchEntries.reserve(editedSearchList.size());
                for (const QString& domain : editedSearchList)
                    searchEntries.append(domain);
                patch.insert(QStringLiteral("dns-search"), searchEntries);
            }
        }

        const bool supportsAutoDns = editedMethod == u"auto" || editedMethod == u"dhcp";
        const bool editedIgnoreDns = supportsAutoDns && editedConfig.value(QStringLiteral("ignoreAutoDns")).toBool();
        if (originalConfig.value(QStringLiteral("ignoreAutoDns")).toBool() != editedIgnoreDns)
            patch.insert(QStringLiteral("ignore-auto-dns"), editedIgnoreDns);

        const bool editedNeverDefault = !disabledOrIgnore && editedConfig.value(QStringLiteral("neverDefault")).toBool();
        if (originalConfig.value(QStringLiteral("neverDefault")).toBool() != editedNeverDefault)
            patch.insert(QStringLiteral("never-default"), editedNeverDefault);

        if (ipv6Mode) {
            const int editedPrivacy = disabledOrIgnore ? -1 : editedConfig.value(QStringLiteral("ip6Privacy")).toInt();
            if (originalConfig.value(QStringLiteral("ip6Privacy")).toInt() != editedPrivacy)
                patch.insert(QStringLiteral("ip6-privacy"), editedPrivacy);
        }

        return patch;
    }

    QVariantMap CNetworkSettingsCodec::buildWritePatch(const QVariantMap& originalState, const QVariantMap& editedState, bool wirelessMode) {
        QVariantMap       patch;
        QVariantMap       connectionPatch;

        const QVariantMap origConn   = originalState.value(QStringLiteral("connection")).toMap();
        const QVariantMap editedConn = editedState.value(QStringLiteral("connection")).toMap();

        const QString     editedName = editedConn.value(QStringLiteral("id")).toString().trimmed();
        if (editedName != origConn.value(QStringLiteral("id")).toString().trimmed())
            connectionPatch.insert(QStringLiteral("id"), editedName);

        const bool editedAutoconnect = editedConn.value(QStringLiteral("autoconnect")).toBool();
        if (editedAutoconnect != origConn.value(QStringLiteral("autoconnect")).toBool())
            connectionPatch.insert(QStringLiteral("autoconnect"), editedAutoconnect);

        const int editedPriority   = editedConn.value(QStringLiteral("autoconnectPriority"), QStringLiteral("0")).toString().trimmed().toInt();
        const int originalPriority = origConn.value(QStringLiteral("autoconnectPriority"), QStringLiteral("0")).toString().trimmed().toInt();
        if (editedPriority != originalPriority)
            connectionPatch.insert(QStringLiteral("autoconnect-priority"), editedPriority);

        const int editedMetered   = editedConn.value(QStringLiteral("metered")).toInt();
        const int originalMetered = origConn.value(QStringLiteral("metered")).toInt();
        if (editedMetered != originalMetered)
            connectionPatch.insert(QStringLiteral("metered"), static_cast<quint32>(std::max(0, editedMetered)));

        const QString editedInterface   = editedConn.value(QStringLiteral("interfaceName")).toString().trimmed();
        const QString originalInterface = origConn.value(QStringLiteral("interfaceName")).toString().trimmed();
        if (editedInterface != originalInterface)
            connectionPatch.insert(QStringLiteral("interface-name"), editedInterface.isEmpty() ? jsonNull() : QVariant(editedInterface));

        if (!connectionPatch.isEmpty())
            patch.insert(QStringLiteral("connection"), connectionPatch);

        if (wirelessMode) {
            const QVariantMap origWifi   = originalState.value(QStringLiteral("wifi")).toMap();
            const QVariantMap editedWifi = editedState.value(QStringLiteral("wifi")).toMap();
            QVariantMap       wirelessPatch;

            const QString     editedBand = editedWifi.value(QStringLiteral("band")).toString();
            if (editedBand != origWifi.value(QStringLiteral("band")).toString())
                wirelessPatch.insert(QStringLiteral("band"), editedBand.isEmpty() ? jsonNull() : QVariant(editedBand));

            const bool editedHidden = editedWifi.value(QStringLiteral("hidden")).toBool();
            if (editedHidden != origWifi.value(QStringLiteral("hidden")).toBool())
                wirelessPatch.insert(QStringLiteral("hidden"), editedHidden);

            const QString editedMac = editedWifi.value(QStringLiteral("clonedMacAddress")).toString();
            if (editedMac != origWifi.value(QStringLiteral("clonedMacAddress")).toString())
                wirelessPatch.insert(QStringLiteral("cloned-mac-address"), editedMac.isEmpty() ? jsonNull() : QVariant(editedMac));

            if (!wirelessPatch.isEmpty())
                patch.insert(QStringLiteral("802-11-wireless"), wirelessPatch);

            const QString password = editedWifi.value(QStringLiteral("password")).toString();
            if (editedWifi.value(QStringLiteral("supportsPsk")).toBool() && !password.isEmpty()) {
                patch.insert(QStringLiteral("802-11-wireless-security"), QVariantMap{{QStringLiteral("psk"), password}});
            }
        } else {
            const QVariantMap origEth   = originalState.value(QStringLiteral("ethernet")).toMap();
            const QVariantMap editedEth = editedState.value(QStringLiteral("ethernet")).toMap();
            QVariantMap       ethernetPatch;

            const bool        editedAutoNeg = editedEth.value(QStringLiteral("autoNegotiate")).toBool();
            if (editedAutoNeg != origEth.value(QStringLiteral("autoNegotiate")).toBool())
                ethernetPatch.insert(QStringLiteral("auto-negotiate"), editedAutoNeg);

            const QString editedMtuText   = editedEth.value(QStringLiteral("mtu")).toString().trimmed();
            const QString originalMtuText = origEth.value(QStringLiteral("mtu")).toString().trimmed();
            if (editedMtuText != originalMtuText) {
                const uint parsedMtu = editedMtuText.isEmpty() ? 0U : editedMtuText.toUInt();
                ethernetPatch.insert(QStringLiteral("mtu"), parsedMtu > 0U ? QVariant::fromValue(static_cast<quint32>(parsedMtu)) : jsonNull());
            }

            const QString editedMac = editedEth.value(QStringLiteral("clonedMacAddress")).toString();
            if (editedMac != origEth.value(QStringLiteral("clonedMacAddress")).toString())
                ethernetPatch.insert(QStringLiteral("cloned-mac-address"), editedMac.isEmpty() ? jsonNull() : QVariant(editedMac));

            if (!ethernetPatch.isEmpty())
                patch.insert(QStringLiteral("802-3-ethernet"), ethernetPatch);
        }

        const QVariantMap ipv4Patch = buildIpPatch(originalState.value(QStringLiteral("ipv4")).toMap(), editedState.value(QStringLiteral("ipv4")).toMap(), false);
        if (!ipv4Patch.isEmpty())
            patch.insert(QStringLiteral("ipv4"), ipv4Patch);

        const QVariantMap ipv6Patch = buildIpPatch(originalState.value(QStringLiteral("ipv6")).toMap(), editedState.value(QStringLiteral("ipv6")).toMap(), true);
        if (!ipv6Patch.isEmpty())
            patch.insert(QStringLiteral("ipv6"), ipv6Patch);

        return patch;
    }

    bool CNetworkSettingsCodec::writePatch(QObject* nmSettings, const QVariantMap& originalState, const QVariantMap& editedState, bool wirelessMode) {
        if (nmSettings == nullptr)
            return false;

        const QVariantMap patch = buildWritePatch(originalState, editedState, wirelessMode);
        if (patch.isEmpty())
            return false;

        // Invoke NMSettings::write(QVariantMap) directly from C++ so unsigned 32-bit
        // values (e.g. address-data[*].prefix, connection.metered, ethernet.mtu) do not
        // round-trip through QJSEngine and lose their D-Bus 'u' (uint32) type.
        return QMetaObject::invokeMethod(nmSettings, "write", Qt::DirectConnection, Q_ARG(QVariantMap, patch));
    }

    bool CNetworkSettingsCodec::statesEqual(const QVariantMap& firstState, const QVariantMap& secondState, bool wirelessMode) {
        if (firstState.isEmpty() || secondState.isEmpty())
            return true;
        if (wirelessMode && !secondState.value(QStringLiteral("wifi")).toMap().value(QStringLiteral("password")).toString().isEmpty())
            return false;
        return buildWritePatch(firstState, secondState, wirelessMode).isEmpty();
    }

    QVariantMap CNetworkSettingsCodec::validateFormState(const QVariantMap& state, bool wirelessMode) {
        if (state.isEmpty())
            return makeValidationError(QStringLiteral("noProfile"));

        const QVariantMap conn = state.value(QStringLiteral("connection")).toMap();
        if (conn.value(QStringLiteral("id")).toString().trimmed().isEmpty())
            return makeValidationError(QStringLiteral("emptyName"));

        const QString priorityText = conn.value(QStringLiteral("autoconnectPriority"), QStringLiteral("0")).toString().trimmed();
        if (!isSignedIntegerText(priorityText))
            return makeValidationError(QStringLiteral("priorityNotInt"));

        const int priority = priorityText.toInt();
        if (priority < -999 || priority > 999)
            return makeValidationError(QStringLiteral("priorityOutOfRange"));

        if (wirelessMode) {
            const QVariantMap wifi     = state.value(QStringLiteral("wifi")).toMap();
            const QString     password = wifi.value(QStringLiteral("password")).toString();
            if (wifi.value(QStringLiteral("supportsPsk")).toBool() && !password.isEmpty()) {
                if (!isHex64Key(password) && (password.size() < 8 || password.size() > 63))
                    return makeValidationError(QStringLiteral("invalidPsk"));
            }
        } else {
            const QVariantMap ethernet = state.value(QStringLiteral("ethernet")).toMap();
            const QString     mtuText  = ethernet.value(QStringLiteral("mtu")).toString().trimmed();
            if (!mtuText.isEmpty()) {
                if (!isUnsignedIntegerText(mtuText))
                    return makeValidationError(QStringLiteral("mtuNotPositiveInt"));
                const int mtu = mtuText.toInt();
                if (mtu != 0 && (mtu < 68 || mtu > 9000))
                    return makeValidationError(QStringLiteral("mtuOutOfRange"));
            }
        }

        QVariantMap ipv4Validation = validateIpSection(state.value(QStringLiteral("ipv4")).toMap(), false);
        if (!ipv4Validation.value(QStringLiteral("valid")).toBool())
            return ipv4Validation;

        QVariantMap ipv6Validation = validateIpSection(state.value(QStringLiteral("ipv6")).toMap(), true);
        if (!ipv6Validation.value(QStringLiteral("valid")).toBool())
            return ipv6Validation;

        return makeValidationOk();
    }

    QVariantMap CNetworkSettingsCodec::validateIpSection(const QVariantMap& config, bool ipv6Mode) {
        const QString label            = ipv6Mode ? QStringLiteral("IPv6") : QStringLiteral("IPv4");
        const int     maxPrefix        = ipv6Mode ? 128 : 32;
        const QString method           = config.value(QStringLiteral("method")).toString();
        const bool    disabledOrIgnore = method == u"disabled" || method == u"ignore";

        if (method == u"manual") {
            const QVariantList addresses = config.value(QStringLiteral("addresses")).toList();
            if (addresses.isEmpty())
                return makeValidationError(QStringLiteral("manualRequiresAddress"), label);

            for (const QVariant& entryVar : addresses) {
                const QVariantMap entry       = entryVar.toMap();
                const QString     addressText = entry.value(QStringLiteral("address")).toString().trimmed();
                const QString     prefixText  = entry.value(QStringLiteral("prefix")).toString().trimmed();
                const bool        addressOk   = ipv6Mode ? isValidIpv6(addressText) : isValidIpv4(addressText);
                if (!addressOk)
                    return makeValidationError(QStringLiteral("invalidIpAddress"), label, addressText);

                if (!isUnsignedIntegerText(prefixText))
                    return makeValidationError(QStringLiteral("invalidIpPrefix"), label, addressText);

                const int prefix = prefixText.toInt();
                if (prefix < 1 || prefix > maxPrefix)
                    return makeValidationError(QStringLiteral("prefixOutOfRange"), label, {}, maxPrefix);
            }

            const QString gatewayText = config.value(QStringLiteral("gateway")).toString().trimmed();
            if (!gatewayText.isEmpty()) {
                const bool gatewayOk = ipv6Mode ? isValidIpv6(gatewayText) : isValidIpv4(gatewayText);
                if (!gatewayOk)
                    return makeValidationError(QStringLiteral("invalidGateway"), label, gatewayText);
            }
        }

        if (!disabledOrIgnore) {
            const QStringList dnsList = parseCsvList(config.value(QStringLiteral("dnsText")).toString());
            for (const QString& dnsIp : dnsList) {
                const bool dnsOk = ipv6Mode ? isValidIpv6(dnsIp) : isValidIpv4(dnsIp);
                if (!dnsOk)
                    return makeValidationError(QStringLiteral("invalidDns"), label, dnsIp);
            }
        }

        return makeValidationOk();
    }

} // namespace vast
