#include "WireGuardConfigCodec.hpp"

#include "NetworkSettingsCodec.hpp"
#include "NmDBusUtils.hpp"

#include <qbytearray.h>
#include <qdbusargument.h>
#include <qmap.h>
#include <quuid.h>

#include <cstdint>
#include <utility>

namespace vast {

    namespace {

        constexpr quint32 K_NM_SECRET_FLAG_NONE = 0U;

        void              appendDnsFromSection(const QVariantMap& section, bool ipv6, QStringList& dnsServers) {
            const QStringList dnsData = section.value(QStringLiteral("dns-data")).toStringList();
            if (!dnsData.isEmpty()) {
                dnsServers.append(dnsData);
                return;
            }

            const QVariant rawDns = section.value(QStringLiteral("dns"));
            if (rawDns.canConvert<QDBusArgument>()) {
                const auto arg = rawDns.value<QDBusArgument>();
                if (arg.currentType() == QDBusArgument::ArrayType) {
                    arg.beginArray();
                    while (!arg.atEnd()) {
                        if (ipv6) {
                            QByteArray bytes;
                            arg >> bytes;
                            const QString decoded = CNetworkSettingsCodec::decodeIpv6Bytes(bytes);
                            if (!decoded.isEmpty())
                                dnsServers.append(decoded);
                        } else {
                            quint32 raw = 0;
                            arg >> raw;
                            const QString decoded = CNetworkSettingsCodec::decodeIpv4Uint32(QVariant::fromValue(raw));
                            if (!decoded.isEmpty())
                                dnsServers.append(decoded);
                        }
                    }
                    arg.endArray();
                    return;
                }
            }

            const QVariantList rawList = rawDns.toList();
            for (const QVariant& item : rawList) {
                const QString decoded = ipv6 ? CNetworkSettingsCodec::decodeIpv6Bytes(item) : CNetworkSettingsCodec::decodeIpv4Uint32(item);
                if (!decoded.isEmpty())
                    dnsServers.append(decoded);
            }
        }

    } // namespace

    SVpnParseResult CWireGuardConfigCodec::parseConfig(const QString& content, const QString& fallbackName) {
        enum class ESection : std::uint8_t {
            None,
            Interface,
            Peer,
        };

        ESection     section = ESection::None;
        QString      privateKey;
        QStringList  addresses;
        QStringList  dnsServers;
        QString      listenPort;
        QString      mtu;
        QVariantList peers;
        QVariantMap  currentPeer;
        bool         hasInterfaceSection = false;

        auto         flushPeer = [&]() {
            if (!currentPeer.isEmpty()) {
                peers.append(currentPeer);
                currentPeer.clear();
            }
        };

        const QStringList lines = content.split(u'\n');
        for (const QString& rawLine : lines) {
            const QString line = vpn_parse::stripInlineComment(rawLine);
            if (line.isEmpty())
                continue;

            if (line.startsWith(u'[') && line.endsWith(u']')) {
                const QString secName = line.mid(1, line.size() - 2).trimmed().toLower();
                if (secName == u"interface") {
                    flushPeer();
                    section             = ESection::Interface;
                    hasInterfaceSection = true;
                } else if (secName == u"peer") {
                    flushPeer();
                    section = ESection::Peer;
                } else {
                    flushPeer();
                    section = ESection::None;
                }
                continue;
            }

            const qsizetype eqIdx = line.indexOf(u'=');
            if (eqIdx <= 0)
                continue;

            const QString key   = line.left(eqIdx).trimmed().toLower();
            const QString value = line.mid(eqIdx + 1).trimmed();

            if (section == ESection::Interface) {
                if (key == u"privatekey")
                    privateKey = value;
                else if (key == u"address")
                    addresses.append(vpn_parse::splitCsvTrimmed(value));
                else if (key == u"dns")
                    dnsServers.append(vpn_parse::splitCsvTrimmed(value));
                else if (key == u"listenport")
                    listenPort = value;
                else if (key == u"mtu")
                    mtu = value;
            } else if (section == ESection::Peer) {
                if (key == u"publickey")
                    currentPeer.insert(QStringLiteral("publicKey"), value);
                else if (key == u"presharedkey")
                    currentPeer.insert(QStringLiteral("presharedKey"), value);
                else if (key == u"endpoint")
                    currentPeer.insert(QStringLiteral("endpoint"), value);
                else if (key == u"allowedips") {
                    const QString existing = currentPeer.value(QStringLiteral("allowedIps")).toString();
                    currentPeer.insert(QStringLiteral("allowedIps"), existing.isEmpty() ? value : (existing + QStringLiteral(", ") + value));
                } else if (key == u"persistentkeepalive")
                    currentPeer.insert(QStringLiteral("persistentKeepalive"), value);
            }
        }
        flushPeer();

        if (!hasInterfaceSection)
            return vpn_parse::makeParseError(QStringLiteral("invalidWireGuardConfig"), QStringLiteral("Missing [Interface] section."));

        const QString     name = fallbackName.trimmed().isEmpty() ? QStringLiteral("WireGuard") : fallbackName.trimmed();
        const QVariantMap form{
            {QStringLiteral("name"), name},
            {QStringLiteral("interfaceName"), vpn_parse::sanitizeInterfaceName(name)},
            {QStringLiteral("autoconnect"), false},
            {QStringLiteral("privateKey"), privateKey},
            {QStringLiteral("listenPort"), listenPort},
            {QStringLiteral("mtu"), mtu},
            {QStringLiteral("addresses"), addresses.join(QStringLiteral(", "))},
            {QStringLiteral("dns"), dnsServers.join(QStringLiteral(", "))},
            {QStringLiteral("peers"), peers},
        };
        return buildSettings(form);
    }

    SVpnParseResult CWireGuardConfigCodec::buildSettings(const QVariantMap& form) {
        registerVpnDBusMetaTypes();

        const QString name = form.value(QStringLiteral("name")).toString().trimmed();
        if (name.isEmpty())
            return vpn_parse::makeParseError(QStringLiteral("emptyName"), QStringLiteral("Connection name is required."));

        const QString privateKey = form.value(QStringLiteral("privateKey")).toString().trimmed();
        if (!vpn_parse::isValidWireGuardKey(privateKey))
            return vpn_parse::makeParseError(QStringLiteral("invalidPrivateKey"), QStringLiteral("Private key must be a valid 32-byte Base64 WireGuard key."));

        const QStringList rawAddresses = vpn_parse::splitCsvTrimmed(form.value(QStringLiteral("addresses")).toString());
        QStringList       v4Addresses;
        QStringList       v6Addresses;
        for (const QString& cidr : rawAddresses) {
            bool isV6 = false;
            if (!vpn_parse::isValidCidr(cidr, &isV6))
                return vpn_parse::makeParseError(QStringLiteral("invalidAddress"), cidr);
            if (isV6)
                v6Addresses.append(cidr);
            else
                v4Addresses.append(cidr);
        }

        const QStringList rawDns = vpn_parse::splitCsvTrimmed(form.value(QStringLiteral("dns")).toString());
        QStringList       v4Dns;
        QStringList       v6Dns;
        for (const QString& dns : rawDns) {
            if (CNetworkSettingsCodec::isValidIpv4(dns))
                v4Dns.append(dns);
            else if (CNetworkSettingsCodec::isValidIpv6(dns))
                v6Dns.append(dns);
            else
                return vpn_parse::makeParseError(QStringLiteral("invalidDns"), dns);
        }

        const QVariantList peerList = form.value(QStringLiteral("peers")).toList();
        if (peerList.isEmpty())
            return vpn_parse::makeParseError(QStringLiteral("noPeers"), QStringLiteral("At least one WireGuard peer is required."));

        NmVariantMapList nmPeers;
        nmPeers.reserve(peerList.size());
        QStringList validatedAllowed;
        for (const QVariant& peerVar : peerList) {
            const QVariantMap peerMap   = peerVar.toMap();
            const QString     publicKey = peerMap.value(QStringLiteral("publicKey")).toString().trimmed();
            if (!vpn_parse::isValidWireGuardKey(publicKey))
                return vpn_parse::makeParseError(QStringLiteral("invalidPeerPublicKey"), publicKey);

            QVariantMap nmPeer;
            nmPeer.insert(QStringLiteral("public-key"), publicKey);

            const QString psk = peerMap.value(QStringLiteral("presharedKey")).toString().trimmed();
            if (!psk.isEmpty()) {
                if (!vpn_parse::isValidWireGuardKey(psk))
                    return vpn_parse::makeParseError(QStringLiteral("invalidPresharedKey"), psk);
                nmPeer.insert(QStringLiteral("preshared-key"), psk);
                nmPeer.insert(QStringLiteral("preshared-key-flags"), K_NM_SECRET_FLAG_NONE);
            }

            const QString endpoint = peerMap.value(QStringLiteral("endpoint")).toString().trimmed();
            if (!endpoint.isEmpty()) {
                if (!vpn_parse::isValidEndpoint(endpoint))
                    return vpn_parse::makeParseError(QStringLiteral("invalidEndpoint"), endpoint);
                nmPeer.insert(QStringLiteral("endpoint"), endpoint);
            }

            const QStringList allowedIps = vpn_parse::splitCsvTrimmed(peerMap.value(QStringLiteral("allowedIps")).toString());
            validatedAllowed.clear();
            validatedAllowed.reserve(allowedIps.size());
            for (const QString& cidr : allowedIps) {
                if (!vpn_parse::isValidCidr(cidr))
                    return vpn_parse::makeParseError(QStringLiteral("invalidAllowedIps"), cidr);
                validatedAllowed.append(cidr);
            }
            if (validatedAllowed.isEmpty())
                validatedAllowed.append(QStringLiteral("0.0.0.0/0"));
            nmPeer.insert(QStringLiteral("allowed-ips"), validatedAllowed);

            const QString keepaliveText = peerMap.value(QStringLiteral("persistentKeepalive")).toString().trimmed();
            if (!keepaliveText.isEmpty()) {
                bool       ok        = false;
                const uint keepalive = keepaliveText.toUInt(&ok);
                if (!ok || keepalive > 65535U)
                    return vpn_parse::makeParseError(QStringLiteral("invalidKeepalive"), keepaliveText);
                if (keepalive > 0U)
                    nmPeer.insert(QStringLiteral("persistent-keepalive"), static_cast<quint32>(keepalive));
            }

            nmPeers.append(nmPeer);
        }

        QVariantMap wgSection{
            {QStringLiteral("private-key"), privateKey},
            {QStringLiteral("private-key-flags"), K_NM_SECRET_FLAG_NONE},
            {QStringLiteral("peers"), QVariant::fromValue(nmPeers)},
        };

        const QString listenPortText = form.value(QStringLiteral("listenPort")).toString().trimmed();
        if (!listenPortText.isEmpty()) {
            bool       ok   = false;
            const uint port = listenPortText.toUInt(&ok);
            if (!ok || port > 65535U)
                return vpn_parse::makeParseError(QStringLiteral("invalidListenPort"), listenPortText);
            if (port > 0U)
                wgSection.insert(QStringLiteral("listen-port"), static_cast<quint32>(port));
        }

        const QString mtuText = form.value(QStringLiteral("mtu")).toString().trimmed();
        if (!mtuText.isEmpty()) {
            bool       ok  = false;
            const uint mtu = mtuText.toUInt(&ok);
            if (!ok || (mtu != 0U && (mtu < 576U || mtu > 9000U)))
                return vpn_parse::makeParseError(QStringLiteral("invalidMtu"), mtuText);
            if (mtu > 0U)
                wgSection.insert(QStringLiteral("mtu"), static_cast<quint32>(mtu));
        }

        const QString        rawIface  = form.value(QStringLiteral("interfaceName")).toString().trimmed();
        const QString        ifaceName = vpn_parse::sanitizeInterfaceName(rawIface.isEmpty() ? name : rawIface);
        const QString        uuid      = form.value(QStringLiteral("uuid")).toString().trimmed().isEmpty() ? QUuid::createUuid().toString(QUuid::WithoutBraces) :
                                                                                                             form.value(QStringLiteral("uuid")).toString().trimmed();

        NmConnectionSettings settings;
        settings.insert(QStringLiteral("connection"),
                        QVariantMap{
                            {QStringLiteral("id"), name},
                            {QStringLiteral("uuid"), uuid},
                            {QStringLiteral("type"), QStringLiteral("wireguard")},
                            {QStringLiteral("interface-name"), ifaceName},
                            {QStringLiteral("autoconnect"), form.value(QStringLiteral("autoconnect"), false).toBool()},
                        });
        settings.insert(QStringLiteral("wireguard"), wgSection);
        settings.insert(QStringLiteral("ipv4"), vpn_parse::buildIpSectionFromLists(v4Addresses, v4Dns, false));
        settings.insert(QStringLiteral("ipv6"), vpn_parse::buildIpSectionFromLists(v6Addresses, v6Dns, true));

        SVpnParseResult result;
        result.ok       = true;
        result.protocol = EVpnProtocol::WireGuard;
        result.name     = name;
        result.settings = std::move(settings);
        return result;
    }

    QVariantMap CWireGuardConfigCodec::readForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets) {
        const QVariantMap conn  = settings.value(QStringLiteral("connection"));
        const QVariantMap wg    = settings.value(QStringLiteral("wireguard"));
        const QVariantMap wgSec = secrets.value(QStringLiteral("wireguard"));
        const QVariantMap ipv4  = settings.value(QStringLiteral("ipv4"));
        const QVariantMap ipv6  = settings.value(QStringLiteral("ipv6"));

        QStringList       addresses;
        auto              appendAddresses = [&addresses](const QVariantMap& section) {
            const NmVariantMapList addrEntries = nm_dbus::extractVariantMapList(section.value(QStringLiteral("address-data")));
            addresses.reserve(addresses.size() + addrEntries.size());
            for (const QVariantMap& entry : addrEntries) {
                const QString addr = entry.value(QStringLiteral("address")).toString().trimmed();
                const uint    pref = entry.value(QStringLiteral("prefix")).toUInt();
                if (!addr.isEmpty())
                    addresses.append(QStringLiteral("%1/%2").arg(addr).arg(pref));
            }
        };
        appendAddresses(ipv4);
        appendAddresses(ipv6);

        QStringList dnsServers;
        appendDnsFromSection(ipv4, false, dnsServers);
        appendDnsFromSection(ipv6, true, dnsServers);

        QMap<QString, QString> pskByPubKey;
        const NmVariantMapList secPeers = nm_dbus::extractVariantMapList(wgSec.value(QStringLiteral("peers")));
        for (const QVariantMap& sp : secPeers) {
            const QString pk  = sp.value(QStringLiteral("public-key")).toString().trimmed();
            const QString psk = sp.value(QStringLiteral("preshared-key")).toString().trimmed();
            if (!pk.isEmpty() && !psk.isEmpty())
                pskByPubKey.insert(pk, psk);
        }

        QVariantList           peersOut;
        const NmVariantMapList rawPeers = nm_dbus::extractVariantMapList(wg.value(QStringLiteral("peers")));
        peersOut.reserve(rawPeers.size());
        for (const QVariantMap& nmPeer : rawPeers) {
            const QString pubKey = nmPeer.value(QStringLiteral("public-key")).toString().trimmed();
            const QString psk    = pskByPubKey.value(pubKey, nmPeer.value(QStringLiteral("preshared-key")).toString().trimmed());
            const uint    ka     = nmPeer.value(QStringLiteral("persistent-keepalive")).toUInt();
            peersOut.append(QVariantMap{
                {QStringLiteral("publicKey"), pubKey},
                {QStringLiteral("presharedKey"), psk},
                {QStringLiteral("endpoint"), nmPeer.value(QStringLiteral("endpoint")).toString().trimmed()},
                {QStringLiteral("allowedIps"), nmPeer.value(QStringLiteral("allowed-ips")).toStringList().join(QStringLiteral(", "))},
                {QStringLiteral("persistentKeepalive"), ka > 0U ? QString::number(ka) : QString{}},
            });
        }

        const QString privateKey = wgSec.value(QStringLiteral("private-key")).toString().trimmed().isEmpty() ? wg.value(QStringLiteral("private-key")).toString().trimmed() :
                                                                                                               wgSec.value(QStringLiteral("private-key")).toString().trimmed();
        const uint    listenPort = wg.value(QStringLiteral("listen-port")).toUInt();
        const uint    mtu        = wg.value(QStringLiteral("mtu")).toUInt();

        return QVariantMap{
            {QStringLiteral("protocol"), QStringLiteral("wireguard")},
            {QStringLiteral("name"), conn.value(QStringLiteral("id")).toString()},
            {QStringLiteral("uuid"), conn.value(QStringLiteral("uuid")).toString()},
            {QStringLiteral("interfaceName"), conn.value(QStringLiteral("interface-name")).toString()},
            {QStringLiteral("autoconnect"), conn.value(QStringLiteral("autoconnect"), false).toBool()},
            {QStringLiteral("privateKey"), privateKey},
            {QStringLiteral("listenPort"), listenPort > 0U ? QString::number(listenPort) : QString{}},
            {QStringLiteral("mtu"), mtu > 0U ? QString::number(mtu) : QString{}},
            {QStringLiteral("addresses"), addresses.join(QStringLiteral(", "))},
            {QStringLiteral("dns"), dnsServers.join(QStringLiteral(", "))},
            {QStringLiteral("peers"), peersOut},
        };
    }

} // namespace vast
