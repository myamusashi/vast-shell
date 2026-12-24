#include <qcoreapplication.h>
#include <qdbusabstractadaptor.h>
#include <qdbusconnection.h>
#include <qdbuscontext.h>
#include <qdbusextratypes.h>
#include <qdbusmetatype.h>
#include <qfile.h>
#include <qobject.h>
#include <qprocess.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qstringlist.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qvariant.h>

#include <memory>
#include <optional>

#include "../../Bluetooth/BluetoothInspector.hpp"

namespace {

    constexpr QLatin1StringView kBluezService = QLatin1StringView("org.bluez");
    constexpr QLatin1StringView kAdapterPath  = QLatin1StringView("/org/bluez/hci0");
    constexpr QLatin1StringView kDevicePath   = QLatin1StringView("/org/bluez/hci0/dev_AA_BB_CC_DD_EE_FF");
    constexpr int               kTimeoutMs    = 5000;

    const char* const           kBusConfigTemplate = "<busconfig>\n"
                                                     "  <type>session</type>\n"
                                                     "  <listen>%1</listen>\n"
                                                     "  <keep_umask/>\n"
                                                     "  <policy context=\"default\">\n"
                                                     "    <allow user=\"*\"/>\n"
                                                     "    <allow own=\"*\"/>\n"
                                                     "    <allow send_type=\"method_call\"/>\n"
                                                     "    <allow send_type=\"method_return\"/>\n"
                                                     "    <allow send_type=\"error\"/>\n"
                                                     "    <allow send_type=\"signal\"/>\n"
                                                     "    <allow receive_type=\"method_call\"/>\n"
                                                     "    <allow receive_type=\"method_return\"/>\n"
                                                     "    <allow receive_type=\"error\"/>\n"
                                                     "    <allow receive_type=\"signal\"/>\n"
                                                     "  </policy>\n"
                                                     "</busconfig>\n";

    class FakeObjectManager : public QObject {
        Q_OBJECT

      public:
        vast::BluezManagedObjects objects;
    };

    class FakeObjectManagerAdaptor : public QDBusAbstractAdaptor {
        Q_OBJECT
        Q_CLASSINFO("D-Bus Interface", "org.freedesktop.DBus.ObjectManager")

      public:
        explicit FakeObjectManagerAdaptor(FakeObjectManager* parent) : QDBusAbstractAdaptor(parent), mOwner(parent) {}

      public Q_SLOTS:
        // NOLINTNEXTLINE(readability-identifier-naming)
        vast::BluezManagedObjects GetManagedObjects() {
            return mOwner->objects;
        }

      private:
        FakeObjectManager* mOwner;
    };

    class FakeAdapter : public QObject {
        Q_OBJECT

      public:
        QString address;
        QString addressType;
        QString alias;
        QString name;
        QString modalias;
        QString lastSetAlias;
    };

    class FakeAdapterAdaptor : public QDBusAbstractAdaptor {
        Q_OBJECT
        Q_CLASSINFO("D-Bus Interface", "org.bluez.Adapter1")
        Q_PROPERTY(QString Address READ address)
        Q_PROPERTY(QString AddressType READ addressType)
        Q_PROPERTY(QString Alias READ alias WRITE setAlias)
        Q_PROPERTY(QString Name READ name)
        Q_PROPERTY(QString Modalias READ modalias)

      public:
        explicit FakeAdapterAdaptor(FakeAdapter* parent) : QDBusAbstractAdaptor(parent), mAdapter(parent) {}

        [[nodiscard]] QString address() const {
            return mAdapter->address;
        }
        [[nodiscard]] QString addressType() const {
            return mAdapter->addressType;
        }
        [[nodiscard]] QString alias() const {
            return mAdapter->alias;
        }
        void setAlias(const QString& value) {
            mAdapter->lastSetAlias = value;
            mAdapter->alias        = value.isEmpty() ? mAdapter->name : value;
        }
        [[nodiscard]] QString name() const {
            return mAdapter->name;
        }
        [[nodiscard]] QString modalias() const {
            return mAdapter->modalias;
        }

      private:
        FakeAdapter* mAdapter;
    };

    class FakeDevice : public QObject, public QDBusContext {
        Q_OBJECT

      public:
        int         connectCalls{0};
        int         disconnectCalls{0};
        int         pairCalls{0};
        QString     nextErrorName;
        QString     nextErrorMessage;
        int         rssi{-54};
        QString     addressType{QStringLiteral("public")};
        QStringList uuids;
        bool        legacyPairing{false};
    };

    class FakeDeviceAdaptor : public QDBusAbstractAdaptor {
        Q_OBJECT
        Q_CLASSINFO("D-Bus Interface", "org.bluez.Device1")
        Q_PROPERTY(short RSSI READ rssi)
        Q_PROPERTY(QString AddressType READ addressType)
        Q_PROPERTY(QStringList UUIDs READ uuids)
        Q_PROPERTY(bool LegacyPairing READ legacyPairing)

      public:
        explicit FakeDeviceAdaptor(FakeDevice* parent) : QDBusAbstractAdaptor(parent), mDevice(parent) {}

        [[nodiscard]] short rssi() const {
            return static_cast<short>(mDevice->rssi);
        }
        [[nodiscard]] QString addressType() const {
            return mDevice->addressType;
        }
        [[nodiscard]] QStringList uuids() const {
            return mDevice->uuids;
        }
        [[nodiscard]] bool legacyPairing() const {
            return mDevice->legacyPairing;
        }

      public Q_SLOTS:
        // NOLINTNEXTLINE(readability-identifier-naming)
        void Connect() {
            ++mDevice->connectCalls;
            if (!mDevice->nextErrorName.isEmpty()) {
                const QString name = mDevice->nextErrorName;
                const QString msg  = mDevice->nextErrorMessage;
                mDevice->nextErrorName.clear();
                mDevice->nextErrorMessage.clear();
                mDevice->sendErrorReply(name, msg);
            }
        }

        // NOLINTNEXTLINE(readability-identifier-naming)
        void Disconnect() {
            ++mDevice->disconnectCalls;
        }

        // NOLINTNEXTLINE(readability-identifier-naming)
        void Pair() {
            ++mDevice->pairCalls;
            if (!mDevice->nextErrorName.isEmpty()) {
                const QString name = mDevice->nextErrorName;
                const QString msg  = mDevice->nextErrorMessage;
                mDevice->nextErrorName.clear();
                mDevice->nextErrorMessage.clear();
                mDevice->sendErrorReply(name, msg);
            }
        }

      private:
        FakeDevice* mDevice;
    };

// NOLINTNEXTLINE(cppcoreguidelines-macro-usage)
#define REQUIRE_BUS()                                                                                                                                                              \
    do {                                                                                                                                                                           \
        if (haveBus)                                                                                                                                                               \
            break;                                                                                                                                                                 \
        if (!qEnvironmentVariableIsSet("CI"))                                                                                                                                      \
            QSKIP("no private bus");                                                                                                                                               \
        QFAIL("dbus-daemon failed to start");                                                                                                                                      \
    } while (false)

} // namespace

class TestBluetoothInspector : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanupTestCase();

    void profileNameForUuidMapsStandardProfiles();
    void formatBluezErrorTranslatesKnownFailures();
    void refreshAdapterPopulatesAdapterAndDeviceMetadata();
    void setAdapterAliasUpdatesBluezAndLocalState();
    void pairWithAutoConnectChainsConnect();
    void connectFailureEmitsTranslatedActionFailed();

  private:
    std::optional<QDBusConnection> bus;
    QProcess                       daemon;
    std::unique_ptr<QTemporaryDir> busDir;
    FakeObjectManager              objectManager;
    FakeObjectManagerAdaptor*      objectManagerAdaptor{nullptr};
    FakeAdapter                    adapter;
    FakeAdapterAdaptor*            adapterAdaptor{nullptr};
    FakeDevice                     device;
    FakeDeviceAdaptor*             deviceAdaptor{nullptr};
    QString                        address;
    bool                           haveBus{false};
};

void TestBluetoothInspector::initTestCase() {
    qDBusRegisterMetaType<vast::BluezInterfaceMap>();
    qDBusRegisterMetaType<vast::BluezManagedObjects>();
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=/nonexistent-system-bus");

    objectManagerAdaptor = new FakeObjectManagerAdaptor(&objectManager);
    adapterAdaptor       = new FakeAdapterAdaptor(&adapter);
    deviceAdaptor        = new FakeDeviceAdaptor(&device);

    busDir = std::make_unique<QTemporaryDir>();
    if (!busDir->isValid())
        return;

    const QString socketPath = busDir->filePath(QStringLiteral("bus"));
    const QString configPath = busDir->filePath(QStringLiteral("session.conf"));
    {
        QFile config(configPath);
        if (!config.open(QIODeviceBase::WriteOnly | QIODeviceBase::Text))
            return;
        config.write(QString::fromLatin1(kBusConfigTemplate).arg(QStringLiteral("unix:path=%1").arg(socketPath)).toLatin1());
        config.close();
    }

    daemon.start(QStringLiteral("dbus-daemon"), {QStringLiteral("--config-file=%1").arg(configPath), QStringLiteral("--print-address"), QStringLiteral("--nofork")});
    if (!daemon.waitForStarted(kTimeoutMs))
        return;

    if (daemon.waitForReadyRead(kTimeoutMs))
        address = QString::fromUtf8(daemon.readLine()).trimmed();
    if (address.isEmpty())
        return;

    bus.emplace(QDBusConnection::connectToBus(address, QStringLiteral("tst-bluetoothinspector")));
    if (!bus->isConnected())
        return;

    if (!bus->registerObject(QStringLiteral("/"), &objectManager, QDBusConnection::ExportAdaptors))
        return;
    if (!bus->registerObject(QString(kAdapterPath), &adapter, QDBusConnection::ExportAdaptors))
        return;
    if (!bus->registerObject(QString(kDevicePath), &device, QDBusConnection::ExportAdaptors))
        return;
    if (!bus->registerService(QString(kBluezService)))
        return;

    haveBus = true;
}

void TestBluetoothInspector::init() {
    adapter.address     = QStringLiteral("10:20:30:40:50:60");
    adapter.addressType = QStringLiteral("public");
    adapter.alias       = QStringLiteral("My Workstation");
    adapter.name        = QStringLiteral("nixos");
    adapter.modalias    = QStringLiteral("usb:v1D6Bp0246d054B");
    adapter.lastSetAlias.clear();

    device.connectCalls    = 0;
    device.disconnectCalls = 0;
    device.pairCalls       = 0;
    device.nextErrorName.clear();
    device.nextErrorMessage.clear();
    device.rssi          = -54;
    device.addressType   = QStringLiteral("public");
    device.uuids         = QStringList{QStringLiteral("0000110b-0000-1000-8000-00805f9b34fb"), QStringLiteral("0000180f-0000-1000-8000-00805f9b34fb")};
    device.legacyPairing = false;

    objectManager.objects.clear();
    vast::BluezInterfaceMap devIfaces;
    devIfaces.insert(QStringLiteral("org.bluez.Device1"),
                     QVariantMap{
                         {QStringLiteral("RSSI"), -54},
                         {QStringLiteral("AddressType"), QStringLiteral("public")},
                         {QStringLiteral("UUIDs"), device.uuids},
                         {QStringLiteral("LegacyPairing"), false},
                     });
    objectManager.objects.insert(QDBusObjectPath(QString(kDevicePath)), devIfaces);
}

void TestBluetoothInspector::cleanupTestCase() {
    if (bus) {
        bus->unregisterService(QString(kBluezService));
        bus->unregisterObject(QString(kDevicePath));
        bus->unregisterObject(QString(kAdapterPath));
        bus->unregisterObject(QStringLiteral("/"));
    }
    QDBusConnection::disconnectFromBus(QStringLiteral("tst-bluetoothinspector"));
    if (daemon.state() != QProcess::NotRunning) {
        daemon.kill();
        daemon.waitForFinished(kTimeoutMs);
    }
}

void TestBluetoothInspector::profileNameForUuidMapsStandardProfiles() {
    QCOMPARE(vast::CBluetoothInspector::profileNameForUuid(QStringLiteral("0000110b-0000-1000-8000-00805f9b34fb")), QStringLiteral("Audio Sink (A2DP)"));
    QCOMPARE(vast::CBluetoothInspector::profileNameForUuid(QStringLiteral("0000111e-0000-1000-8000-00805f9b34fb")), QStringLiteral("Handsfree (HFP)"));
    QCOMPARE(vast::CBluetoothInspector::profileNameForUuid(QStringLiteral("00001812-0000-1000-8000-00805f9b34fb")), QStringLiteral("Input Device (HID)"));
    QCOMPARE(vast::CBluetoothInspector::profileNameForUuid(QStringLiteral("180f")), QStringLiteral("Battery Service"));
    QVERIFY(vast::CBluetoothInspector::profileNameForUuid(QStringLiteral("deadbeef-0000-1000-8000-00805f9b34fb")).isEmpty());
}

void TestBluetoothInspector::formatBluezErrorTranslatesKnownFailures() {
    QVERIFY(vast::CBluetoothInspector::formatBluezError(QStringLiteral("org.bluez.Error.Failed"), QStringLiteral("br-connection-page-timeout"))
                .contains(QStringLiteral("did not respond")));
    QVERIFY(vast::CBluetoothInspector::formatBluezError(QStringLiteral("org.bluez.Error.Failed"), QStringLiteral("br-connection-profile-unavailable"))
                .contains(QStringLiteral("profile")));
    QVERIFY(vast::CBluetoothInspector::formatBluezError(QStringLiteral("org.bluez.Error.AuthenticationFailed"), QString()).contains(QStringLiteral("Authentication failed")));
    QCOMPARE(vast::CBluetoothInspector::formatBluezError(QStringLiteral("org.bluez.Error.Failed"), QStringLiteral("Custom reason")), QStringLiteral("Custom reason"));
}

void TestBluetoothInspector::refreshAdapterPopulatesAdapterAndDeviceMetadata() {
    REQUIRE_BUS();

    vast::CBluetoothInspector inspector(nullptr, *bus, QString(kBluezService));
    inspector.refreshAdapter(QString(kAdapterPath));

    QTRY_VERIFY_WITH_TIMEOUT(!inspector.refreshing() && !inspector.adapterAddress().isEmpty(), kTimeoutMs);
    QCOMPARE(inspector.adapterAddress(), QStringLiteral("10:20:30:40:50:60"));
    QCOMPARE(inspector.adapterAddressType(), QStringLiteral("public"));
    QCOMPARE(inspector.adapterAlias(), QStringLiteral("My Workstation"));
    QCOMPARE(inspector.adapterSystemName(), QStringLiteral("nixos"));

    QVERIFY(inspector.hasDeviceRssi(QString(kDevicePath)));
    QCOMPARE(inspector.deviceRssi(QString(kDevicePath)), -54);
    const QStringList profiles = inspector.deviceProfiles(QString(kDevicePath));
    QVERIFY(profiles.contains(QStringLiteral("Audio Sink (A2DP)")));
    QVERIFY(profiles.contains(QStringLiteral("Battery Service")));
}

void TestBluetoothInspector::setAdapterAliasUpdatesBluezAndLocalState() {
    REQUIRE_BUS();

    vast::CBluetoothInspector inspector(nullptr, *bus, QString(kBluezService));
    inspector.refreshAdapter(QString(kAdapterPath));
    QTRY_VERIFY_WITH_TIMEOUT(!inspector.refreshing() && !inspector.adapterAddress().isEmpty(), kTimeoutMs);

    QSignalSpy updatedSpy(&inspector, &vast::CBluetoothInspector::adapterAliasUpdated);
    inspector.setAdapterAlias(QString(kAdapterPath), QStringLiteral("Studio Desktop"));
    QTRY_COMPARE_WITH_TIMEOUT(updatedSpy.count(), 1, kTimeoutMs);
    QCOMPARE(adapter.lastSetAlias, QStringLiteral("Studio Desktop"));
    QCOMPARE(inspector.adapterAlias(), QStringLiteral("Studio Desktop"));
}

void TestBluetoothInspector::pairWithAutoConnectChainsConnect() {
    REQUIRE_BUS();

    vast::CBluetoothInspector inspector(nullptr, *bus, QString(kBluezService));
    QSignalSpy                succeededSpy(&inspector, &vast::CBluetoothInspector::actionSucceeded);

    inspector.pairDevice(QString(kDevicePath), true);

    QTRY_COMPARE_WITH_TIMEOUT(succeededSpy.count(), 2, kTimeoutMs);
    QCOMPARE(device.pairCalls, 1);
    QCOMPARE(device.connectCalls, 1);
    QVERIFY(inspector.busyAction(QString(kDevicePath)).isEmpty());
}

void TestBluetoothInspector::connectFailureEmitsTranslatedActionFailed() {
    REQUIRE_BUS();

    device.nextErrorName    = QStringLiteral("org.bluez.Error.Failed");
    device.nextErrorMessage = QStringLiteral("br-connection-page-timeout");

    vast::CBluetoothInspector inspector(nullptr, *bus, QString(kBluezService));
    QSignalSpy                failedSpy(&inspector, &vast::CBluetoothInspector::actionFailed);

    inspector.connectDevice(QString(kDevicePath));

    QTRY_COMPARE_WITH_TIMEOUT(failedSpy.count(), 1, kTimeoutMs);
    QCOMPARE(failedSpy.at(0).at(0).toString(), QString(kDevicePath));
    QCOMPARE(failedSpy.at(0).at(1).toString(), QStringLiteral("connecting"));
    QVERIFY(failedSpy.at(0).at(2).toString().contains(QStringLiteral("did not respond")));
    QVERIFY(inspector.busyAction(QString(kDevicePath)).isEmpty());
}

QTEST_GUILESS_MAIN(TestBluetoothInspector)
#include "tst_bluetoothinspector.moc"
