#include "VpnProfileModel.hpp"

#include <qhash.h>

#include <algorithm>
#include <utility>

namespace vast {

    namespace {

        [[nodiscard]] bool profileLessThan(const SVpnProfile& a, const SVpnProfile& b) {
            const bool aActive = (a.state == EVpnState::Connected || a.state == EVpnState::Connecting);
            const bool bActive = (b.state == EVpnState::Connected || b.state == EVpnState::Connecting);
            if (aActive != bActive)
                return aActive;
            if (a.backend != b.backend)
                return static_cast<int>(a.backend) < static_cast<int>(b.backend);
            const int cmp = QString::compare(a.name, b.name, Qt::CaseInsensitive);
            if (cmp != 0)
                return cmp < 0;
            return a.id < b.id;
        }

    } // namespace

    CVpnProfileModel::CVpnProfileModel(QObject* parent) : QAbstractListModel(parent) {}

    int CVpnProfileModel::rowCount(const QModelIndex& parent) const {
        if (parent.isValid())
            return 0;
        return static_cast<int>(mProfiles.size());
    }

    QVariant CVpnProfileModel::data(const QModelIndex& index, int role) const {
        if (!index.isValid() || index.row() < 0 || index.row() >= mProfiles.size())
            return {};

        const SVpnProfile& profile = mProfiles.at(index.row());
        switch (role) {
            case IdRole: return profile.id;
            case NameRole: return profile.name;
            case BackendRole: return vpnBackendKey(profile.backend);
            case BackendLabelRole: return vpnBackendLabel(profile.backend);
            case ProtocolRole: return vpnProtocolKey(profile.protocol);
            case ProtocolLabelRole: return profile.protocolLabel.isEmpty() ? vpnProtocolLabel(profile.protocol) : profile.protocolLabel;
            case StateRole: return vpnStateKey(profile.state);
            case ConnectedRole: return profile.state == EVpnState::Connected;
            case BusyRole: return profile.busy || profile.state == EVpnState::Connecting || profile.state == EVpnState::Disconnecting;
            case InterfaceNameRole: return profile.interfaceName;
            case EndpointRole: return profile.endpoint;
            case Ipv4AddressRole: return profile.ipv4Address;
            case Ipv6AddressRole: return profile.ipv6Address;
            case DnsServersRole: return profile.dnsServers;
            case AutostartRole: return profile.autostart;
            case AutostartModeRole: return vpnAutostartModeKey(profile.autostartMode);
            case CanToggleAutostartRole: return profile.canToggleAutostart;
            case CanMaskRuntimeRole: return profile.canMaskRuntime;
            case CanEditRole: return profile.canEdit;
            case CanDeleteRole: return profile.canDelete;
            case ReadOnlyReasonRole: return profile.readOnlyReason;
            case LastErrorRole: return profile.lastError;
            case ServiceTypeRole: return profile.serviceType;
            case WarpModeRole: return profile.warpMode;
            case UnitNameRole: return profile.unitName;
            default: return {};
        }
    }

    QHash<int, QByteArray> CVpnProfileModel::roleNames() const {
        return {
            {IdRole, "profileId"},
            {NameRole, "name"},
            {BackendRole, "backend"},
            {BackendLabelRole, "backendLabel"},
            {ProtocolRole, "protocol"},
            {ProtocolLabelRole, "protocolLabel"},
            {StateRole, "connectionState"},
            {ConnectedRole, "connected"},
            {BusyRole, "busy"},
            {InterfaceNameRole, "interfaceName"},
            {EndpointRole, "endpoint"},
            {Ipv4AddressRole, "ipv4Address"},
            {Ipv6AddressRole, "ipv6Address"},
            {DnsServersRole, "dnsServers"},
            {AutostartRole, "autostart"},
            {AutostartModeRole, "autostartMode"},
            {CanToggleAutostartRole, "canToggleAutostart"},
            {CanMaskRuntimeRole, "canMaskRuntime"},
            {CanEditRole, "canEdit"},
            {CanDeleteRole, "canDelete"},
            {ReadOnlyReasonRole, "readOnlyReason"},
            {LastErrorRole, "lastError"},
            {ServiceTypeRole, "serviceType"},
            {WarpModeRole, "warpMode"},
            {UnitNameRole, "unitName"},
        };
    }

    void CVpnProfileModel::setProfiles(QList<SVpnProfile> profiles) {
        std::sort(profiles.begin(), profiles.end(), profileLessThan);
        if (profiles == mProfiles)
            return;

        // Fast path: same ordered IDs -> emit targeted dataChanged only for modified rows.
        if (profiles.size() == mProfiles.size()) {
            bool sameOrder = true;
            for (qsizetype i = 0; i < profiles.size(); ++i) {
                if (profiles[i].id != mProfiles[i].id) {
                    sameOrder = false;
                    break;
                }
            }
            if (sameOrder) {
                for (qsizetype i = 0; i < profiles.size(); ++i) {
                    if (profiles[i] != mProfiles[i]) {
                        mProfiles[i]      = profiles[i];
                        const auto rowIdx = index(static_cast<int>(i));
                        Q_EMIT dataChanged(rowIdx, rowIdx);
                    }
                }
                return;
            }
        }

        beginResetModel();
        mProfiles = std::move(profiles);
        endResetModel();
    }

    const QList<SVpnProfile>& CVpnProfileModel::profiles() const noexcept {
        return mProfiles;
    }

    const SVpnProfile* CVpnProfileModel::findById(const QString& id) const {
        for (const SVpnProfile& profile : mProfiles) {
            if (profile.id == id)
                return &profile;
        }
        return nullptr;
    }

} // namespace vast
