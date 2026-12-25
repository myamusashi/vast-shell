#include "OpenVpnConfigCodec.hpp"

#include "NmDBusUtils.hpp"

#include <qdir.h>
#include <qfile.h>
#include <quuid.h>

#include <utility>

namespace vast {

    namespace {

        [[nodiscard]] QStringList tokenizeDirectiveLine(const QString& line) {
            QStringList tokens;
            QString     current;
            bool        inSingle = false;
            bool        inDouble = false;
            bool        escaped  = false;

            for (const QChar ch : line) {
                if (escaped) {
                    current.append(ch);
                    escaped = false;
                    continue;
                }
                if (ch == u'\\' && !inSingle) {
                    escaped = true;
                    continue;
                }
                if (ch == u'\'' && !inDouble) {
                    inSingle = !inSingle;
                    continue;
                }
                if (ch == u'"' && !inSingle) {
                    inDouble = !inDouble;
                    continue;
                }
                if (!inSingle && !inDouble && ch.isSpace()) {
                    if (!current.isEmpty()) {
                        tokens.append(current);
                        current.clear();
                    }
                    continue;
                }
                current.append(ch);
            }
            if (!current.isEmpty())
                tokens.append(current);
            return tokens;
        }

        [[nodiscard]] QString writeInlinePemFile(const QString& dirPath, const QString& fileName, const QString& content, QStringList& createdFiles) {
            QDir dir(dirPath);
            if (!dir.exists() && !dir.mkpath(QStringLiteral(".")))
                return {};
            QFile::setPermissions(dirPath, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);

            const QString targetPath = dir.filePath(fileName);
            QFile         file(targetPath);
            if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text))
                return {};
            file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
            file.write(content.trimmed().toUtf8());
            file.write("\n");
            file.close();

            createdFiles.append(targetPath);
            return targetPath;
        }

        void cleanupFiles(const QStringList& files) {
            for (const QString& path : files)
                QFile::remove(path);
        }

    } // namespace

    SVpnParseResult COpenVpnConfigCodec::parseConfig(const QString& content, const QString& fallbackName, const QString& certOutputDir) {
        QString           remoteHost;
        QString           remotePort;
        QString           proto = QStringLiteral("udp");
        QString           devType;
        QString           cipher;
        QString           authDigest;
        QString           caPath;
        QString           certPath;
        QString           keyPath;
        QString           taPath;
        QString           taDir;
        QString           tlsCryptPath;
        QString           compress;
        bool              authUserPass = false;

        QString           inlineTag;
        QString           inlineBuffer;
        QStringList       createdFiles;
        const QString     uuid       = QUuid::createUuid().toString(QUuid::WithoutBraces);
        const QString     certSubDir = certOutputDir.isEmpty() ? QString() : QDir(certOutputDir).filePath(uuid);

        const QStringList lines = content.split(u'\n');
        for (const QString& rawLine : lines) {
            const QString trimmed = rawLine.trimmed();

            if (!inlineTag.isEmpty()) {
                if (trimmed == QStringLiteral("</%1>").arg(inlineTag)) {
                    if (!certSubDir.isEmpty()) {
                        const QString written = writeInlinePemFile(certSubDir, inlineTag + QStringLiteral(".pem"), inlineBuffer, createdFiles);
                        if (written.isEmpty()) {
                            cleanupFiles(createdFiles);
                            return vpn_parse::makeParseError(QStringLiteral("certWriteFailed"), inlineTag);
                        }
                        if (inlineTag == u"ca")
                            caPath = written;
                        else if (inlineTag == u"cert")
                            certPath = written;
                        else if (inlineTag == u"key")
                            keyPath = written;
                        else if (inlineTag == u"tls-auth")
                            taPath = written;
                        else if (inlineTag == u"tls-crypt")
                            tlsCryptPath = written;
                    }
                    inlineTag.clear();
                    inlineBuffer.clear();
                } else {
                    inlineBuffer.append(rawLine);
                    inlineBuffer.append(u'\n');
                }
                continue;
            }

            if (trimmed.isEmpty() || trimmed.startsWith(u'#') || trimmed.startsWith(u';'))
                continue;

            if (trimmed.startsWith(u'<') && trimmed.endsWith(u'>') && !trimmed.startsWith(QStringLiteral("</"))) {
                inlineTag = trimmed.mid(1, trimmed.size() - 2).trimmed().toLower();
                inlineBuffer.clear();
                continue;
            }

            const QStringList tokens = tokenizeDirectiveLine(vpn_parse::stripInlineComment(trimmed));
            if (tokens.isEmpty())
                continue;

            const QString directive = tokens.first().toLower();
            if (directive == u"remote" && tokens.size() >= 2 && remoteHost.isEmpty()) {
                remoteHost = tokens[1];
                if (tokens.size() >= 3)
                    remotePort = tokens[2];
                if (tokens.size() >= 4)
                    proto = tokens[3].toLower();
            } else if (directive == u"port" && tokens.size() >= 2 && remotePort.isEmpty()) {
                remotePort = tokens[1];
            } else if (directive == u"proto" && tokens.size() >= 2) {
                proto = tokens[1].toLower();
            } else if (directive == u"dev" && tokens.size() >= 2) {
                const QString d = tokens[1].toLower();
                devType         = d.startsWith(u"tap") ? QStringLiteral("tap") : QStringLiteral("tun");
            } else if (directive == u"dev-type" && tokens.size() >= 2) {
                devType = tokens[1].toLower();
            } else if (directive == u"cipher" && tokens.size() >= 2) {
                cipher = tokens[1];
            } else if (directive == u"data-ciphers" && tokens.size() >= 2 && cipher.isEmpty()) {
                cipher = tokens[1].split(u':').first();
            } else if (directive == u"auth" && tokens.size() >= 2) {
                authDigest = tokens[1];
            } else if (directive == u"auth-user-pass") {
                authUserPass = true;
            } else if (directive == u"ca" && tokens.size() >= 2) {
                caPath = tokens[1];
            } else if (directive == u"cert" && tokens.size() >= 2) {
                certPath = tokens[1];
            } else if (directive == u"key" && tokens.size() >= 2) {
                keyPath = tokens[1];
            } else if (directive == u"tls-auth" && tokens.size() >= 2) {
                taPath = tokens[1];
                if (tokens.size() >= 3)
                    taDir = tokens[2];
            } else if (directive == u"tls-crypt" && tokens.size() >= 2) {
                tlsCryptPath = tokens[1];
            } else if (directive == u"key-direction" && tokens.size() >= 2) {
                taDir = tokens[1];
            } else if (directive == u"comp-lzo") {
                compress = QStringLiteral("lzo");
            } else if (directive == u"compress" && tokens.size() >= 2) {
                compress = tokens[1].toLower();
            }
        }

        if (remoteHost.isEmpty()) {
            cleanupFiles(createdFiles);
            return vpn_parse::makeParseError(QStringLiteral("missingRemote"), QStringLiteral("OpenVPN config has no remote directive."));
        }

        QString connectionType = QStringLiteral("tls");
        if (authUserPass && !certPath.isEmpty() && !keyPath.isEmpty())
            connectionType = QStringLiteral("password-tls");
        else if (authUserPass)
            connectionType = QStringLiteral("password");

        const QString name = fallbackName.trimmed().isEmpty() ? remoteHost : fallbackName.trimmed();
        QVariantMap   form{
              {QStringLiteral("name"), name},
              {QStringLiteral("uuid"), uuid},
              {QStringLiteral("autoconnect"), false},
              {QStringLiteral("remote"), remoteHost},
              {QStringLiteral("port"), remotePort.isEmpty() ? QStringLiteral("1194") : remotePort},
              {QStringLiteral("protocol"), proto.startsWith(u"tcp") ? QStringLiteral("tcp") : QStringLiteral("udp")},
              {QStringLiteral("connectionType"), connectionType},
              {QStringLiteral("devType"), devType},
              {QStringLiteral("cipher"), cipher},
              {QStringLiteral("auth"), authDigest},
              {QStringLiteral("ca"), caPath},
              {QStringLiteral("cert"), certPath},
              {QStringLiteral("key"), keyPath},
              {QStringLiteral("ta"), taPath},
              {QStringLiteral("taDir"), taDir},
              {QStringLiteral("tlsCrypt"), tlsCryptPath},
              {QStringLiteral("compress"), compress},
        };

        SVpnParseResult res = buildSettings(form);
        if (!res.ok)
            cleanupFiles(createdFiles);
        else
            res.createdFiles = createdFiles;
        return res;
    }

    SVpnParseResult COpenVpnConfigCodec::buildSettings(const QVariantMap& form) {
        registerVpnDBusMetaTypes();

        const QString name = form.value(QStringLiteral("name")).toString().trimmed();
        if (name.isEmpty())
            return vpn_parse::makeParseError(QStringLiteral("emptyName"), QStringLiteral("Connection name is required."));

        const QString remote = form.value(QStringLiteral("remote")).toString().trimmed();
        if (remote.isEmpty() || remote.contains(u' '))
            return vpn_parse::makeParseError(QStringLiteral("missingRemote"), QStringLiteral("Remote server address is required."));

        const QString portText = form.value(QStringLiteral("port")).toString().trimmed();
        if (!portText.isEmpty()) {
            bool       ok   = false;
            const uint port = portText.toUInt(&ok);
            if (!ok || port < 1U || port > 65535U)
                return vpn_parse::makeParseError(QStringLiteral("invalidPort"), portText);
        }

        const QString connType = form.value(QStringLiteral("connectionType"), QStringLiteral("tls")).toString().trimmed();
        if (connType != u"tls" && connType != u"password" && connType != u"password-tls" && connType != u"static-key")
            return vpn_parse::makeParseError(QStringLiteral("unsupportedAuthType"), connType);

        NmStringMap data;
        NmStringMap secrets;

        data.insert(QStringLiteral("connection-type"), connType);
        data.insert(QStringLiteral("remote"), remote);
        if (!portText.isEmpty())
            data.insert(QStringLiteral("port"), portText);

        const QString proto = form.value(QStringLiteral("protocol"), QStringLiteral("udp")).toString().trimmed().toLower();
        data.insert(QStringLiteral("proto-tcp"), proto == u"tcp" ? QStringLiteral("yes") : QStringLiteral("no"));

        auto putIfNonEmpty = [&data, &form](const QString& formKey, const QString& nmKey) {
            const QString val = form.value(formKey).toString().trimmed();
            if (!val.isEmpty())
                data.insert(nmKey, val);
        };

        putIfNonEmpty(QStringLiteral("devType"), QStringLiteral("dev-type"));
        putIfNonEmpty(QStringLiteral("cipher"), QStringLiteral("cipher"));
        putIfNonEmpty(QStringLiteral("auth"), QStringLiteral("auth"));
        putIfNonEmpty(QStringLiteral("ca"), QStringLiteral("ca"));
        putIfNonEmpty(QStringLiteral("cert"), QStringLiteral("cert"));
        putIfNonEmpty(QStringLiteral("key"), QStringLiteral("key"));
        putIfNonEmpty(QStringLiteral("ta"), QStringLiteral("ta"));
        putIfNonEmpty(QStringLiteral("taDir"), QStringLiteral("ta-dir"));
        putIfNonEmpty(QStringLiteral("tlsCrypt"), QStringLiteral("tls-crypt"));
        putIfNonEmpty(QStringLiteral("compress"), QStringLiteral("compress"));
        putIfNonEmpty(QStringLiteral("username"), QStringLiteral("username"));

        const QString password = form.value(QStringLiteral("password")).toString();
        if (connType == u"password" || connType == u"password-tls") {
            data.insert(QStringLiteral("password-flags"), password.isEmpty() ? QStringLiteral("1") : QStringLiteral("0"));
            if (!password.isEmpty())
                secrets.insert(QStringLiteral("password"), password);
        }

        const QString certPass = form.value(QStringLiteral("certPassword")).toString();
        if (!certPass.isEmpty()) {
            data.insert(QStringLiteral("cert-pass-flags"), QStringLiteral("0"));
            secrets.insert(QStringLiteral("cert-pass"), certPass);
        }

        QVariantMap vpnSection{
            {QStringLiteral("service-type"), QStringLiteral("org.freedesktop.NetworkManager.openvpn")},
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
        result.protocol = EVpnProtocol::OpenVpn;
        result.name     = name;
        result.settings = std::move(settings);
        return result;
    }

    QVariantMap COpenVpnConfigCodec::readForm(const NmConnectionSettings& settings, const NmConnectionSettings& secrets) {
        const QVariantMap conn    = settings.value(QStringLiteral("connection"));
        const QVariantMap vpn     = settings.value(QStringLiteral("vpn"));
        const QVariantMap vpnSec  = secrets.value(QStringLiteral("vpn"));
        const NmStringMap data    = nm_dbus::extractStringMap(vpn.value(QStringLiteral("data")));
        const NmStringMap secData = nm_dbus::extractStringMap(vpnSec.value(QStringLiteral("secrets")));

        return QVariantMap{
            {QStringLiteral("protocol"), QStringLiteral("openvpn")},
            {QStringLiteral("name"), conn.value(QStringLiteral("id")).toString()},
            {QStringLiteral("uuid"), conn.value(QStringLiteral("uuid")).toString()},
            {QStringLiteral("autoconnect"), conn.value(QStringLiteral("autoconnect"), false).toBool()},
            {QStringLiteral("remote"), data.value(QStringLiteral("remote"))},
            {QStringLiteral("port"), data.value(QStringLiteral("port"), QStringLiteral("1194"))},
            {QStringLiteral("protocolMode"), data.value(QStringLiteral("proto-tcp")) == u"yes" ? QStringLiteral("tcp") : QStringLiteral("udp")},
            {QStringLiteral("connectionType"), data.value(QStringLiteral("connection-type"), QStringLiteral("tls"))},
            {QStringLiteral("devType"), data.value(QStringLiteral("dev-type"))},
            {QStringLiteral("cipher"), data.value(QStringLiteral("cipher"))},
            {QStringLiteral("auth"), data.value(QStringLiteral("auth"))},
            {QStringLiteral("ca"), data.value(QStringLiteral("ca"))},
            {QStringLiteral("cert"), data.value(QStringLiteral("cert"))},
            {QStringLiteral("key"), data.value(QStringLiteral("key"))},
            {QStringLiteral("ta"), data.value(QStringLiteral("ta"))},
            {QStringLiteral("taDir"), data.value(QStringLiteral("ta-dir"))},
            {QStringLiteral("tlsCrypt"), data.value(QStringLiteral("tls-crypt"))},
            {QStringLiteral("compress"), data.value(QStringLiteral("compress"))},
            {QStringLiteral("username"), data.value(QStringLiteral("username"))},
            {QStringLiteral("password"), secData.value(QStringLiteral("password"))},
            {QStringLiteral("certPassword"), secData.value(QStringLiteral("cert-pass"))},
        };
    }

} // namespace vast
