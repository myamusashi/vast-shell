#pragma once

#include <qbytearray.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <qvariant.h>

namespace vast {

    // Stateless QML singleton for NetworkManager IPv4/IPv6 binary encoding,
    // form state parsing, validation, and patch diffing. Owned by the QML engine.
    class CNetworkSettingsCodec final : public QObject {
        Q_OBJECT
        QML_NAMED_ELEMENT(NetworkSettingsCodec)
        QML_SINGLETON

      public:
        explicit CNetworkSettingsCodec(QObject* parent = nullptr);
        ~CNetworkSettingsCodec() override                                        = default;
        CNetworkSettingsCodec(const CNetworkSettingsCodec&)                      = delete;
        CNetworkSettingsCodec& operator=(const CNetworkSettingsCodec&)           = delete;
        CNetworkSettingsCodec(CNetworkSettingsCodec&&)                           = delete;
        CNetworkSettingsCodec&                operator=(CNetworkSettingsCodec&&) = delete;

        [[nodiscard]] Q_INVOKABLE bool        isValidIpv4(const QString& ipText) const;
        [[nodiscard]] Q_INVOKABLE bool        isValidIpv6(const QString& ipText) const;
        [[nodiscard]] Q_INVOKABLE quint32     encodeIpv4Uint32(const QString& ipText) const;
        [[nodiscard]] Q_INVOKABLE QString     decodeIpv4Uint32(const QVariant& value) const;
        [[nodiscard]] Q_INVOKABLE QByteArray  encodeIpv6Bytes(const QString& ipText) const;
        [[nodiscard]] Q_INVOKABLE QString     decodeIpv6Bytes(const QVariant& value) const;
        [[nodiscard]] Q_INVOKABLE QStringList parseCsvList(const QString& text) const;

        [[nodiscard]] Q_INVOKABLE QVariantMap readFormState(const QVariantMap& rawSettings, const QString& fallbackId, const QString& fallbackUuid, bool wirelessMode) const;
        [[nodiscard]] Q_INVOKABLE QVariantMap buildIpPatch(const QVariantMap& originalConfig, const QVariantMap& editedConfig, bool ipv6Mode) const;
        [[nodiscard]] Q_INVOKABLE QVariantMap buildWritePatch(const QVariantMap& originalState, const QVariantMap& editedState, bool wirelessMode) const;
        [[nodiscard]] Q_INVOKABLE bool        writePatch(QObject* nmSettings, const QVariantMap& originalState, const QVariantMap& editedState, bool wirelessMode) const;
        [[nodiscard]] Q_INVOKABLE bool        statesEqual(const QVariantMap& firstState, const QVariantMap& secondState, bool wirelessMode) const;
        [[nodiscard]] Q_INVOKABLE QVariantMap validateFormState(const QVariantMap& state, bool wirelessMode) const;
        [[nodiscard]] Q_INVOKABLE QVariantMap validateIpSection(const QVariantMap& config, bool ipv6Mode) const;
    };

} // namespace vast
