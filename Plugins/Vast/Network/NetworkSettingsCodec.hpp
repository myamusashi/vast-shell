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
        ~CNetworkSettingsCodec() override                                               = default;
        CNetworkSettingsCodec(const CNetworkSettingsCodec&)                             = delete;
        CNetworkSettingsCodec& operator=(const CNetworkSettingsCodec&)                  = delete;
        CNetworkSettingsCodec(CNetworkSettingsCodec&&)                                  = delete;
        CNetworkSettingsCodec&                       operator=(CNetworkSettingsCodec&&) = delete;

        [[nodiscard]] Q_INVOKABLE static bool        isValidIpv4(const QString& ipText);
        [[nodiscard]] Q_INVOKABLE static bool        isValidIpv6(const QString& ipText);
        [[nodiscard]] Q_INVOKABLE static quint32     encodeIpv4Uint32(const QString& ipText);
        [[nodiscard]] Q_INVOKABLE static QString     decodeIpv4Uint32(const QVariant& value);
        [[nodiscard]] Q_INVOKABLE static QByteArray  encodeIpv6Bytes(const QString& ipText);
        [[nodiscard]] Q_INVOKABLE static QString     decodeIpv6Bytes(const QVariant& value);
        [[nodiscard]] Q_INVOKABLE static QStringList parseCsvList(const QString& text);

        [[nodiscard]] Q_INVOKABLE static QVariantMap readFormState(const QVariantMap& rawSettings, const QString& fallbackId, const QString& fallbackUuid, bool wirelessMode);
        [[nodiscard]] Q_INVOKABLE static QVariantMap buildIpPatch(const QVariantMap& originalConfig, const QVariantMap& editedConfig, bool ipv6Mode);
        [[nodiscard]] Q_INVOKABLE static QVariantMap buildWritePatch(const QVariantMap& originalState, const QVariantMap& editedState, bool wirelessMode);
        [[nodiscard]] Q_INVOKABLE static bool        writePatch(QObject* nmSettings, const QVariantMap& originalState, const QVariantMap& editedState, bool wirelessMode);
        [[nodiscard]] Q_INVOKABLE static bool        statesEqual(const QVariantMap& firstState, const QVariantMap& secondState, bool wirelessMode);
        [[nodiscard]] Q_INVOKABLE static QVariantMap validateFormState(const QVariantMap& state, bool wirelessMode);
        [[nodiscard]] Q_INVOKABLE static QVariantMap validateIpSection(const QVariantMap& config, bool ipv6Mode);
    };

} // namespace vast
