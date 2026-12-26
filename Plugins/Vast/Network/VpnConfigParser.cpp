#include "VpnConfigParser.hpp"

#include "NmDBusUtils.hpp"
#include "OpenVpnConfigCodec.hpp"
#include "WireGuardConfigCodec.hpp"

#include <qfile.h>
#include <qfileinfo.h>
#include <quuid.h>

#include <utility>

namespace vast {

    bool CVpnConfigParser::isValidWireGuardKey(const QString& keyText) {
        return vpn_parse::isValidWireGuardKey(keyText);
    }

    bool CVpnConfigParser::isValidCidr(const QString& cidrText, bool* isIpv6Out) {
        return vpn_parse::isValidCidr(cidrText, isIpv6Out);
    }

    bool CVpnConfigParser::isValidEndpoint(const QString& endpointText) {
        return vpn_parse::isValidEndpoint(endpointText);
    }

    QString CVpnConfigParser::sanitizeInterfaceName(const QString& rawName) {
        return vpn_parse::sanitizeInterfaceName(rawName);
    }

    SVpnParseResult CVpnConfigParser::parseWireGuardConfig(const QString& content, const QString& fallbackName) {
        return CWireGuardConfigCodec::parseConfig(content, fallbackName);
    }

    SVpnParseResult CVpnConfigParser::parseOpenVpnConfig(const QString& content, const QString& fallbackName, const QString& certOutputDir) {
        return COpenVpnConfigCodec::parseConfig(content, fallbackName, certOutputDir);
    }

    SVpnParseResult CVpnConfigParser::buildWireGuardSettings(const QVariantMap& form) {
        return CWireGuardConfigCodec::buildSettings(form);
    }

    SVpnParseResult CVpnConfigParser::buildOpenVpnSettings(const QVariantMap& form) {
        return COpenVpnConfigCodec::buildSettings(form);
    }

    QVariantMap CVpnConfigParser::readWireGuardForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets) {
        return CWireGuardConfigCodec::readForm(settings, secrets);
    }

    QVariantMap CVpnConfigParser::readOpenVpnForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets) {
        return COpenVpnConfigCodec::readForm(settings, secrets);
    }

    SVpnParseResult CVpnConfigParser::buildGenericNmVpnSettings(const QVariantMap& form) {
        registerVpnDBusMetaTypes();

        const QString name = form.value(QStringLiteral("name")).toString().trimmed();
        if (name.isEmpty())
            return vpn_parse::makeParseError(QStringLiteral("emptyName"), QStringLiteral("Connection name is required."));

        QString serviceType = form.value(QStringLiteral("serviceType")).toString().trimmed();
        if (serviceType.isEmpty())
            serviceType = nmServiceTypeFromProtocolKey(form.value(QStringLiteral("protocolKey")).toString());
        if (serviceType.isEmpty())
            return vpn_parse::makeParseError(QStringLiteral("missingServiceType"), QStringLiteral("VPN service type is required."));

        NmStringMap       data;
        const QVariantMap rawData = form.value(QStringLiteral("data")).toMap();
        for (auto it = rawData.constBegin(); it != rawData.constEnd(); ++it) {
            const QString k = it.key().trimmed();
            const QString v = it.value().toString().trimmed();
            if (!k.isEmpty() && !v.isEmpty())
                data.insert(k, v);
        }

        const QString gateway = form.value(QStringLiteral("gateway")).toString().trimmed();
        if (!gateway.isEmpty() && !data.contains(QStringLiteral("gateway")) && !data.contains(QStringLiteral("address"))) {
            const EVpnProtocol proto = vpnProtocolFromNmServiceType(serviceType);
            data.insert(proto == EVpnProtocol::StrongSwan ? QStringLiteral("address") : QStringLiteral("gateway"), gateway);
        }

        const QString username = form.value(QStringLiteral("username")).toString().trimmed();
        if (!username.isEmpty() && !data.contains(QStringLiteral("user")) && !data.contains(QStringLiteral("username")))
            data.insert(QStringLiteral("user"), username);

        NmStringMap       secrets;
        const QVariantMap rawSecrets = form.value(QStringLiteral("secrets")).toMap();
        for (auto it = rawSecrets.constBegin(); it != rawSecrets.constEnd(); ++it) {
            const QString k = it.key().trimmed();
            const QString v = it.value().toString();
            if (!k.isEmpty() && !v.isEmpty())
                secrets.insert(k, v);
        }

        const QString password = form.value(QStringLiteral("password")).toString();
        if (!password.isEmpty() && !secrets.contains(QStringLiteral("password"))) {
            secrets.insert(QStringLiteral("password"), password);
            data.insert(QStringLiteral("password-flags"), QStringLiteral("0"));
        }

        QVariantMap vpnSection{
            {QStringLiteral("service-type"), serviceType},
            {QStringLiteral("data"), QVariant::fromValue(data)},
        };
        if (!secrets.isEmpty())
            vpnSection.insert(QStringLiteral("secrets"), QVariant::fromValue(secrets));

        const QString        uuid = form.value(QStringLiteral("uuid")).toString().trimmed().isEmpty() ? QUuid::createUuid().toString(QUuid::WithoutBraces) :
                                                                                                        form.value(QStringLiteral("uuid")).toString().trimmed();

        NmConnectionSettings settings;
        settings.insert(QStringLiteral("connection"),
                        QVariantMap{
                            {QStringLiteral("id"), name},
                            {QStringLiteral("uuid"), uuid},
                            {QStringLiteral("type"), QStringLiteral("vpn")},
                            {QStringLiteral("autoconnect"), form.value(QStringLiteral("autoconnect"), false).toBool()},
                        });
        settings.insert(QStringLiteral("vpn"), vpnSection);
        settings.insert(QStringLiteral("ipv4"), QVariantMap{{QStringLiteral("method"), QStringLiteral("auto")}});
        settings.insert(QStringLiteral("ipv6"), QVariantMap{{QStringLiteral("method"), QStringLiteral("auto")}});

        SVpnParseResult result;
        result.ok       = true;
        result.protocol = vpnProtocolFromNmServiceType(serviceType);
        result.name     = name;
        result.settings = std::move(settings);
        return result;
    }

    QVariantMap CVpnConfigParser::readGenericNmVpnForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets) {
        const QVariantMap conn        = settings.value(QStringLiteral("connection"));
        const QVariantMap vpn         = settings.value(QStringLiteral("vpn"));
        const QVariantMap vpnSec      = secrets.value(QStringLiteral("vpn"));
        const QString     serviceType = vpn.value(QStringLiteral("service-type")).toString();
        const NmStringMap data        = nm_dbus::extractStringMap(vpn.value(QStringLiteral("data")));
        const NmStringMap secData     = nm_dbus::extractStringMap(vpnSec.value(QStringLiteral("secrets")));

        QVariantMap       dataMap;
        for (auto it = data.constBegin(); it != data.constEnd(); ++it)
            dataMap.insert(it.key(), it.value());

        const QString gateway  = data.contains(QStringLiteral("gateway")) ? data.value(QStringLiteral("gateway")) : data.value(QStringLiteral("address"));
        const QString username = data.contains(QStringLiteral("user")) ? data.value(QStringLiteral("user")) : data.value(QStringLiteral("username"));

        return QVariantMap{
            {QStringLiteral("protocol"), vpnProtocolKey(vpnProtocolFromNmServiceType(serviceType))},
            {QStringLiteral("serviceType"), serviceType},
            {QStringLiteral("name"), conn.value(QStringLiteral("id")).toString()},
            {QStringLiteral("uuid"), conn.value(QStringLiteral("uuid")).toString()},
            {QStringLiteral("autoconnect"), conn.value(QStringLiteral("autoconnect"), false).toBool()},
            {QStringLiteral("gateway"), gateway},
            {QStringLiteral("username"), username},
            {QStringLiteral("password"), secData.value(QStringLiteral("password"))},
            {QStringLiteral("data"), dataMap},
        };
    }

    SVpnParseResult CVpnConfigParser::parseConfigFile(const QString& filePath, const QString& preferredType, const QString& certOutputDir) {
        const QFileInfo info(filePath);
        if (!info.exists() || !info.isFile())
            return vpn_parse::makeParseError(QStringLiteral("fileNotFound"), filePath);

        if (info.size() > qint64{1024} * 1024)
            return vpn_parse::makeParseError(QStringLiteral("fileTooLarge"), filePath);

        QFile file(filePath);
        if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
            return vpn_parse::makeParseError(QStringLiteral("fileReadFailed"), file.errorString());

        const QString content      = QString::fromUtf8(file.readAll());
        const QString fallbackName = info.completeBaseName();
        const QString ext          = info.suffix().toLower();
        const QString pref         = preferredType.trimmed().toLower();

        if (pref == u"wireguard" || (pref.isEmpty() && ext == u"conf"))
            return CWireGuardConfigCodec::parseConfig(content, fallbackName);

        if (pref == u"openvpn" || (pref.isEmpty() && (ext == u"ovpn" || ext == u"openvpn")))
            return COpenVpnConfigCodec::parseConfig(content, fallbackName, certOutputDir);

        if (content.contains(QStringLiteral("[Interface]"), Qt::CaseInsensitive) && content.contains(QStringLiteral("[Peer]"), Qt::CaseInsensitive))
            return CWireGuardConfigCodec::parseConfig(content, fallbackName);

        if (content.contains(QStringLiteral("remote "), Qt::CaseInsensitive))
            return COpenVpnConfigCodec::parseConfig(content, fallbackName, certOutputDir);

        return vpn_parse::makeParseError(QStringLiteral("unknownConfigFormat"), filePath);
    }

} // namespace vast
