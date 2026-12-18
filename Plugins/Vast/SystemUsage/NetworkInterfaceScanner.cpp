#include "NetworkInterfaceScanner.hpp"

#include <qdir.h>
#include <qfile.h>
#include <qstringview.h>

#include <algorithm>
#include <ranges>
#include <utility>

namespace vast {

    namespace {

        [[nodiscard]] QByteArray readAllTrimmed(const QString& filePath) {
            QFile file(filePath);
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
                return {};
            return file.readAll().trimmed();
        }

        [[nodiscard]] bool hasNumericSuffix(QStringView name, QStringView prefix) {
            if (!name.startsWith(prefix))
                return false;
            const auto suffix = name.mid(prefix.size());
            return !suffix.isEmpty() && std::ranges::all_of(suffix, [](QChar character) { return character.isDigit(); });
        }

        [[nodiscard]] bool isVpnName(QStringView interfaceName) {
            return hasNumericSuffix(interfaceName, u"tun") || hasNumericSuffix(interfaceName, u"tap") || interfaceName.startsWith(u"wg") ||
                interfaceName.contains(u"CloudflareWARP", Qt::CaseInsensitive);
        }

    } // namespace

    NetworkInterfaceScanner::NetworkInterfaceScanner(QString sysRoot) : mSysRoot(std::move(sysRoot)) {}

    void NetworkInterfaceScanner::updateInterfaces(const QList<QString>& names) {
        QList<QString> sortedNames = names;
        std::ranges::sort(sortedNames);
        if (sortedNames == mInterfaceNames)
            return;

        mInterfaceNames  = std::move(sortedNames);
        mWirelessScanned = false;
        mCachedWirelessInterface.clear();
        mVpnCandidates.clear();

        if (mInterfaceNames.isEmpty())
            return;

        refreshVpnCandidates();
    }

    QString NetworkInterfaceScanner::detectWirelessInterface() {
        if (!mWirelessScanned) {
            mCachedWirelessInterface = scanWirelessInterface();
            mWirelessScanned         = true;
        }
        return mCachedWirelessInterface;
    }

    QString NetworkInterfaceScanner::detectVpnStatus() {
        for (const auto& candidate : std::as_const(mVpnCandidates)) {
            const QString ifacePath = mSysRoot + u"/class/net/" + candidate;
            const QString operstate = QString::fromUtf8(readAllTrimmed(ifacePath + u"/operstate"));
            if (operstate == u"up" || operstate == u"unknown")
                return QStringLiteral("connected");
        }

        return QStringLiteral("disconnected");
    }

    void NetworkInterfaceScanner::refreshVpnCandidates() {
        mVpnCandidates.clear();
        for (const auto& candidate : std::as_const(mInterfaceNames)) {
            if (isVpnName(candidate)) {
                mVpnCandidates.append(candidate);
                continue;
            }
            const QByteArray uevent = readAllTrimmed(mSysRoot + u"/class/net/" + candidate + u"/uevent");
            if (uevent.contains("DEVTYPE=wireguard"))
                mVpnCandidates.append(candidate);
        }
    }

    QString NetworkInterfaceScanner::scanWirelessInterface() const {
        const QDir netDir(mSysRoot + u"/class/net");
        const auto interfaces = netDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);

        for (const auto& iface : interfaces) {
            if (QFile::exists(netDir.absoluteFilePath(iface) + u"/wireless"))
                return iface;
        }

        return {};
    }

} // namespace vast
