#pragma once

#include "VpnTypes.hpp"

#include <qabstractitemmodel.h>
#include <qhash.h>
#include <qlist.h>
#include <qobject.h>
#include <qstring.h>
#include <qvariant.h>

#include <cstdint>

namespace vast {

    // Reactive list model of all discovered VPN profiles across NetworkManager,
    // systemd (NixOS declarative WireGuard/OpenVPN), Cloudflare WARP, and Tailscale.
    // QObject-derived; owned by CVpnManager via Qt parent-child hierarchy.
    class CVpnProfileModel final : public QAbstractListModel {
        Q_OBJECT

      public:
        enum ERoles : std::uint16_t {
            IdRole = Qt::UserRole + 1,
            NameRole,
            BackendRole,
            BackendLabelRole,
            ProtocolRole,
            ProtocolLabelRole,
            StateRole,
            ConnectedRole,
            BusyRole,
            InterfaceNameRole,
            EndpointRole,
            Ipv4AddressRole,
            Ipv6AddressRole,
            DnsServersRole,
            AutostartRole,
            AutostartModeRole,
            CanToggleAutostartRole,
            CanMaskRuntimeRole,
            CanEditRole,
            CanDeleteRole,
            ReadOnlyReasonRole,
            LastErrorRole,
            ServiceTypeRole,
            WarpModeRole,
            UnitNameRole,
        };
        Q_ENUM(ERoles)

        explicit CVpnProfileModel(QObject* parent = nullptr);
        ~CVpnProfileModel() override                                          = default;
        CVpnProfileModel(const CVpnProfileModel&)                             = delete;
        CVpnProfileModel& operator=(const CVpnProfileModel&)                  = delete;
        CVpnProfileModel(CVpnProfileModel&&)                                  = delete;
        CVpnProfileModel&                       operator=(CVpnProfileModel&&) = delete;

        [[nodiscard]] int                       rowCount(const QModelIndex& parent = QModelIndex()) const override;
        [[nodiscard]] QVariant                  data(const QModelIndex& index, int role = Qt::DisplayRole) const override;
        [[nodiscard]] QHash<int, QByteArray>    roleNames() const override;

        void                                    setProfiles(QList<SVpnProfile> profiles);
        [[nodiscard]] const QList<SVpnProfile>& profiles() const noexcept;
        [[nodiscard]] const SVpnProfile*        findById(const QString& id) const;

      private:
        QList<SVpnProfile> mProfiles;
    };

} // namespace vast
