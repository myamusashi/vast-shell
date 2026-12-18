#pragma once

#include <qlist.h>
#include <qstring.h>

namespace vast {

    class NetworkInterfaceScanner {
      public:
        explicit NetworkInterfaceScanner(QString sysRoot = QStringLiteral("/sys"));

        void                  updateInterfaces(const QList<QString>& names);
        [[nodiscard]] QString detectWirelessInterface();
        [[nodiscard]] QString detectVpnStatus();

      private:
        QString               mSysRoot;
        QList<QString>        mInterfaceNames;
        QList<QString>        mVpnCandidates;
        QString               mCachedWirelessInterface;
        bool                  mWirelessScanned{false};

        void                  refreshVpnCandidates();
        [[nodiscard]] QString scanWirelessInterface() const;
    };

} // namespace vast
