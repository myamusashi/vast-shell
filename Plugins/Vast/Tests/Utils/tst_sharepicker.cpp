#include <qcoreapplication.h>
#include <qdbusconnection.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qdbuspendingreply.h>
#include <qfile.h>
#include <qprocess.h>
#include <qsignalspy.h>
#include <qstring.h>
#include <qtemporarydir.h>
#include <qtest.h>
#include <qvariant.h>

#include <memory>
#include <optional>

#include "../../Portal/SharePickerManager.hpp"
#include "../../Portal/SharePickerProtocol.hpp"

namespace {

    constexpr int         K_TIMEOUT_MS = 5000;

    const char* const     K_BUS_CONFIG_TEMPLATE = "<busconfig>\n"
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

    [[nodiscard]] QString describeBusFailure(QProcess& daemon, const QString& address, const QString& step) {
        if (daemon.state() == QProcess::NotRunning && daemon.error() != QProcess::UnknownError)
            return QStringLiteral("could not run dbus-daemon: %1").arg(daemon.errorString());
        if (address.isEmpty())
            return QStringLiteral("dbus-daemon printed no address, exit %1, stderr: %2").arg(daemon.exitStatus()).arg(QString::fromUtf8(daemon.readAllStandardError()).trimmed());
        return QStringLiteral("private bus setup failed at %1 on %2").arg(step, address);
    }

    [[nodiscard]] QDBusMessage makePickCall(const QVariantMap& request) {
        QDBusMessage msg = QDBusMessage::createMethodCall(QLatin1String(vast::K_SHARE_PICKER_SERVICE), QLatin1String(vast::K_SHARE_PICKER_PATH),
                                                          QLatin1String(vast::K_SHARE_PICKER_INTERFACE), QStringLiteral("Pick"));
        msg << request;
        return msg;
    }

} // namespace

class TestSharePicker : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void initTestCase();
    void cleanupTestCase();
    void cleanup();

    void parseWindowListParsesModernAndLegacyFormats();
    void parseOutputListHandlesColonsAndNegativeOffsets();
    void parseWorkspaceListsRespectsV3V2AndLegacyPrecedence();
    void formatSelectionStringsAndRejectsInvalidInputs();

    void pickAndSelectScreenReturnsFormattedSelection();
    void pickAndSelectWindowReturnsFormattedSelection();
    void pickAndSelectWorkspacePreserves64BitTrackerId();
    void pickAndSelectRegionReturnsFormattedSelection();
    void cancelReturnsCancelledErrorAndClearsState();
    void callerDisconnectAutoCancelsPendingRequest();
    void secondPickSupersedesFirstPendingRequest();

  private:
    QProcess                                   mDaemon;
    std::unique_ptr<QTemporaryDir>             mBusDir;
    std::optional<QDBusConnection>             mServiceBus;
    std::optional<QDBusConnection>             mClientBus;
    QString                                    mAddress;
    std::unique_ptr<vast::CSharePickerManager> mManager;
    QString                                    mBusFailure;
    bool                                       mHaveBus{false};
};

void TestSharePicker::initTestCase() {
    qputenv("DBUS_SESSION_BUS_ADDRESS", "unix:path=/nonexistent-session-bus");

    mBusDir = std::make_unique<QTemporaryDir>();
    if (!mBusDir->isValid()) {
        mBusFailure = QStringLiteral("no temporary dir");
        return;
    }

    const QString socketPath = mBusDir->filePath(QStringLiteral("bus"));
    const QString configPath = mBusDir->filePath(QStringLiteral("session.conf"));
    {
        QFile config(configPath);
        if (!config.open(QIODeviceBase::WriteOnly | QIODeviceBase::Text)) {
            mBusFailure = QStringLiteral("wrote no config at %1").arg(configPath);
            return;
        }
        config.write(QString::fromLatin1(K_BUS_CONFIG_TEMPLATE).arg(QStringLiteral("unix:path=%1").arg(socketPath)).toLatin1());
        config.close();
    }

    mDaemon.start(QStringLiteral("dbus-daemon"), {QStringLiteral("--config-file=%1").arg(configPath), QStringLiteral("--print-address"), QStringLiteral("--nofork")});
    if (!mDaemon.waitForStarted(K_TIMEOUT_MS)) {
        mBusFailure = describeBusFailure(mDaemon, mAddress, QStringLiteral("waitForStarted"));
        return;
    }

    if (mDaemon.waitForReadyRead(K_TIMEOUT_MS))
        mAddress = QString::fromUtf8(mDaemon.readLine()).trimmed();
    if (mAddress.isEmpty()) {
        mBusFailure = describeBusFailure(mDaemon, mAddress, QStringLiteral("print-address"));
        return;
    }

    mServiceBus.emplace(QDBusConnection::connectToBus(mAddress, QStringLiteral("tst-sharepicker-service")));
    if (!mServiceBus->isConnected()) {
        mBusFailure = describeBusFailure(mDaemon, mAddress, QStringLiteral("connectToBus(service)"));
        return;
    }

    mManager = std::make_unique<vast::CSharePickerManager>(nullptr, *mServiceBus);
    if (!mManager->active()) {
        mBusFailure = describeBusFailure(mDaemon, mAddress, QStringLiteral("CSharePickerManager::active"));
        return;
    }

    mClientBus.emplace(QDBusConnection::connectToBus(mAddress, QStringLiteral("tst-sharepicker-client")));
    if (!mClientBus->isConnected()) {
        mBusFailure = describeBusFailure(mDaemon, mAddress, QStringLiteral("connectToBus(client)"));
        return;
    }

    mHaveBus = true;
}

void TestSharePicker::cleanupTestCase() {
    mManager.reset();
    QDBusConnection::disconnectFromBus(QStringLiteral("tst-sharepicker-client"));
    QDBusConnection::disconnectFromBus(QStringLiteral("tst-sharepicker-service"));
    if (mDaemon.state() != QProcess::NotRunning) {
        mDaemon.kill();
        mDaemon.waitForFinished(K_TIMEOUT_MS);
    }
}

void TestSharePicker::cleanup() {
    if (mManager && mManager->hasPendingRequest())
        mManager->cancel();
}

void TestSharePicker::parseWindowListParsesModernAndLegacyFormats() {
    const QString raw = QStringLiteral("4294967290[HC>]firefox[HT>]Mozilla Firefox[HE>]94153087145184[HA>]"
                                       "1024[HC>]foot[HT>]Terminal[HE>]"
                                       "notanumber[HC>]bad[HT>]Bad[HE>]0[HA>]"
                                       "2048[HC>]code[HT>]VS Code[HE>]0[HA>]");

    const auto    windows = vast::parseWindowSharingList(raw);
    QCOMPARE(windows.size(), 3);

    QCOMPARE(windows.at(0).handleLo, 4294967290U);
    QCOMPARE(windows.at(0).windowClass, QStringLiteral("firefox"));
    QCOMPARE(windows.at(0).title, QStringLiteral("Mozilla Firefox"));
    QCOMPARE(windows.at(0).hyprlandAddress, 94153087145184ULL);
    QCOMPARE(windows.at(0).addressHex, QString::number(94153087145184ULL, 16));

    QCOMPARE(windows.at(1).handleLo, 1024U);
    QCOMPARE(windows.at(1).windowClass, QStringLiteral("foot"));
    QCOMPARE(windows.at(1).title, QStringLiteral("Terminal"));
    QCOMPARE(windows.at(1).hyprlandAddress, 0ULL);
    QVERIFY(windows.at(1).addressHex.isEmpty());

    QCOMPARE(windows.at(2).handleLo, 2048U);
    QCOMPARE(windows.at(2).windowClass, QStringLiteral("code"));
    QCOMPARE(windows.at(2).title, QStringLiteral("VS Code"));
    QVERIFY(windows.at(2).addressHex.isEmpty());
}

void TestSharePicker::parseOutputListHandlesColonsAndNegativeOffsets() {
    const QString raw = QStringLiteral("4:DP-1:0:0:2560:1440;6:HDMI:1:-1920:100:1920:1080;3:BAD:0:0:0:100;");

    const auto    outputs = vast::parseOutputSharingList(raw);
    QCOMPARE(outputs.size(), 2);

    QCOMPARE(outputs.at(0).name, QStringLiteral("DP-1"));
    QCOMPARE(outputs.at(0).x, 0);
    QCOMPARE(outputs.at(0).y, 0);
    QCOMPARE(outputs.at(0).width, 2560);
    QCOMPARE(outputs.at(0).height, 1440);

    QCOMPARE(outputs.at(1).name, QStringLiteral("HDMI:1"));
    QCOMPARE(outputs.at(1).x, -1920);
    QCOMPARE(outputs.at(1).y, 100);
    QCOMPARE(outputs.at(1).width, 1920);
    QCOMPARE(outputs.at(1).height, 1080);
}

void TestSharePicker::parseWorkspaceListsRespectsV3V2AndLegacyPrecedence() {
    const QString v3     = QStringLiteral("9007199254740995[HN>]1:1[HM>]2:4:DP-1:6:HDMI-1[HE>]"
                                              "42[HN>]4:code[HM>]1:4:DP-1[HE>]"
                                              "99[HN>]5:empty[HM>]0:[HE>]");
    const QString v2     = QStringLiteral("1:2:77;");
    const QString legacy = QStringLiteral("legacy1[HN>]legacy2[HN>]");

    const auto    fromV3 = vast::parseWorkspaceSharingLists(v3, v2, legacy);
    QCOMPARE(fromV3.size(), 3);
    QCOMPARE(fromV3.at(0).trackerId, 9007199254740995ULL);
    QCOMPARE(fromV3.at(0).name, QStringLiteral("1"));
    QCOMPARE(fromV3.at(0).outputs, QStringList({QStringLiteral("DP-1"), QStringLiteral("HDMI-1")}));
    QCOMPARE(fromV3.at(1).trackerId, 42ULL);
    QCOMPARE(fromV3.at(1).name, QStringLiteral("code"));
    QCOMPARE(fromV3.at(1).outputs, QStringList({QStringLiteral("DP-1")}));
    QCOMPARE(fromV3.at(2).trackerId, 99ULL);
    QVERIFY(fromV3.at(2).outputs.isEmpty());

    const auto fromV2 = vast::parseWorkspaceSharingLists(QString(), v2, legacy);
    QCOMPARE(fromV2.size(), 1);
    QCOMPARE(fromV2.at(0).trackerId, 77ULL);
    QCOMPARE(fromV2.at(0).name, QStringLiteral("2"));

    const auto fromLegacy = vast::parseWorkspaceSharingLists(QString(), QString(), legacy);
    QCOMPARE(fromLegacy.size(), 2);
    QCOMPARE(fromLegacy.at(0).trackerId, 0ULL);
    QCOMPARE(fromLegacy.at(0).name, QStringLiteral("legacy1"));
    QCOMPARE(fromLegacy.at(1).name, QStringLiteral("legacy2"));
}

void TestSharePicker::formatSelectionStringsAndRejectsInvalidInputs() {
    QCOMPARE(vast::formatScreenSelection(QStringLiteral("DP-1"), false), QStringLiteral("[SELECTION]/screen:DP-1"));
    QCOMPARE(vast::formatScreenSelection(QStringLiteral("DP-1"), true), QStringLiteral("[SELECTION]r/screen:DP-1"));
    QVERIFY(vast::formatScreenSelection(QStringLiteral("DP-1\nscreen:HDMI-1"), false).isEmpty());
    QVERIFY(vast::formatScreenSelection(QStringLiteral("   "), false).isEmpty());

    QCOMPARE(vast::formatWindowSelection(123456U, false), QStringLiteral("[SELECTION]/window:123456"));
    QCOMPARE(vast::formatWindowSelection(123456U, true), QStringLiteral("[SELECTION]r/window:123456"));

    QCOMPARE(vast::formatWorkspaceSelection(9007199254740995ULL, QStringLiteral("1"), true), QStringLiteral("[SELECTION]r/workspace-id:9007199254740995"));
    QCOMPARE(vast::formatWorkspaceSelection(0ULL, QStringLiteral("main"), false), QStringLiteral("[SELECTION]/workspace:main"));
    QVERIFY(vast::formatWorkspaceSelection(0ULL, QStringLiteral("bad\r\nname"), false).isEmpty());

    QCOMPARE(vast::formatRegionSelection(QStringLiteral("DP-1"), 100, 200, 800, 600, false), QStringLiteral("[SELECTION]/region:DP-1@100,200,800,600"));
    QCOMPARE(vast::formatRegionSelection(QStringLiteral("DP-1"), 0, 0, 1920, 1080, true), QStringLiteral("[SELECTION]r/region:DP-1@0,0,1920,1080"));
    QVERIFY(vast::formatRegionSelection(QStringLiteral("DP-1"), -1, 0, 100, 100, false).isEmpty());
    QVERIFY(vast::formatRegionSelection(QStringLiteral("DP-1"), 0, 0, 0, 100, false).isEmpty());
    QVERIFY(vast::formatRegionSelection(QStringLiteral("DP-1"), 0, 0, 100, -5, false).isEmpty());
}

void TestSharePicker::pickAndSelectScreenReturnsFormattedSelection() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    QVariantMap request;
    request.insert(QStringLiteral("allowTokenByDefault"), true);
    request.insert(QStringLiteral("outputList"), QStringLiteral("4:DP-1:0:0:2560:1440;"));

    QSignalSpy       openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QSignalSpy       closedSpy(mManager.get(), &vast::CSharePickerManager::requestClosed);

    QDBusPendingCall call = mClientBus->asyncCall(makePickCall(request), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));
    QVERIFY(mManager->hasPendingRequest());
    QVERIFY(mManager->allowTokenByDefault());
    QVERIFY(!mManager->workspacesSupported());
    QCOMPARE(mManager->outputs().size(), 1);

    mManager->selectScreen(QStringLiteral("DP-1"), true);
    QVERIFY(!mManager->hasPendingRequest());
    QCOMPARE(closedSpy.size(), 1);

    call.waitForFinished();
    const QDBusPendingReply<QString> reply(call);
    QVERIFY2(!reply.isError(), qPrintable(reply.error().message()));
    QCOMPARE(reply.value(), QStringLiteral("[SELECTION]r/screen:DP-1"));
}

void TestSharePicker::pickAndSelectWindowReturnsFormattedSelection() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    QVariantMap request;
    request.insert(QStringLiteral("allowTokenByDefault"), false);
    request.insert(QStringLiteral("windowList"), QStringLiteral("7777[HC>]foot[HT>]Shell[HE>]255[HA>]"));

    QSignalSpy       openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QDBusPendingCall call = mClientBus->asyncCall(makePickCall(request), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));
    QCOMPARE(mManager->windows().size(), 1);
    QCOMPARE(mManager->windows().constFirst().toMap().value(QStringLiteral("addressHex")).toString(), QStringLiteral("ff"));

    mManager->selectWindow(7777U, false);
    call.waitForFinished();
    const QDBusPendingReply<QString> reply(call);
    QVERIFY2(!reply.isError(), qPrintable(reply.error().message()));
    QCOMPARE(reply.value(), QStringLiteral("[SELECTION]/window:7777"));
}

void TestSharePicker::pickAndSelectWorkspacePreserves64BitTrackerId() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    QVariantMap request;
    request.insert(QStringLiteral("workspaceListV3"), QStringLiteral("9007199254740995[HN>]4:work[HM>]1:4:DP-1[HE>]"));

    QSignalSpy       openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QDBusPendingCall call = mClientBus->asyncCall(makePickCall(request), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));
    QVERIFY(mManager->workspacesSupported());
    QCOMPARE(mManager->workspaces().size(), 1);

    const QVariantMap ws = mManager->workspaces().constFirst().toMap();
    mManager->selectWorkspace(ws.value(QStringLiteral("trackerId")).toString(), ws.value(QStringLiteral("name")).toString(), true);

    call.waitForFinished();
    const QDBusPendingReply<QString> reply(call);
    QVERIFY2(!reply.isError(), qPrintable(reply.error().message()));
    QCOMPARE(reply.value(), QStringLiteral("[SELECTION]r/workspace-id:9007199254740995"));
}

void TestSharePicker::pickAndSelectRegionReturnsFormattedSelection() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    QSignalSpy       openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QDBusPendingCall call = mClientBus->asyncCall(makePickCall({}), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));

    mManager->selectRegion(QStringLiteral("DP-1"), 120, 80, 1280, 720, false);

    call.waitForFinished();
    const QDBusPendingReply<QString> reply(call);
    QVERIFY2(!reply.isError(), qPrintable(reply.error().message()));
    QCOMPARE(reply.value(), QStringLiteral("[SELECTION]/region:DP-1@120,80,1280,720"));
}

void TestSharePicker::cancelReturnsCancelledErrorAndClearsState() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    QSignalSpy       openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QSignalSpy       closedSpy(mManager.get(), &vast::CSharePickerManager::requestClosed);

    QDBusPendingCall call = mClientBus->asyncCall(makePickCall({}), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));
    QVERIFY(mManager->hasPendingRequest());

    mManager->cancel();
    QVERIFY(!mManager->hasPendingRequest());
    QCOMPARE(closedSpy.size(), 1);

    call.waitForFinished();
    const QDBusPendingReply<QString> reply(call);
    QVERIFY(reply.isError());
    QCOMPARE(reply.error().name(), QLatin1String(vast::K_SHARE_PICKER_CANCELLED));
}

void TestSharePicker::callerDisconnectAutoCancelsPendingRequest() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    const QString                  ephemeralName = QStringLiteral("tst-sharepicker-ephemeral");
    std::optional<QDBusConnection> ephemeralBus(QDBusConnection::connectToBus(mAddress, ephemeralName));
    QVERIFY(ephemeralBus->isConnected());

    QSignalSpy openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QSignalSpy closedSpy(mManager.get(), &vast::CSharePickerManager::requestClosed);

    (void)ephemeralBus->asyncCall(makePickCall({}), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));
    QVERIFY(mManager->hasPendingRequest());

    // Release our local ref before disconnectFromBus so Qt closes the socket immediately.
    ephemeralBus.reset();
    QDBusConnection::disconnectFromBus(ephemeralName);
    QVERIFY(closedSpy.wait(K_TIMEOUT_MS));
    QVERIFY(!mManager->hasPendingRequest());
}

void TestSharePicker::secondPickSupersedesFirstPendingRequest() {
    if (!mHaveBus)
        QSKIP(qPrintable(QStringLiteral("no private bus: %1").arg(mBusFailure)));

    QSignalSpy       openedSpy(mManager.get(), &vast::CSharePickerManager::requestOpened);
    QDBusPendingCall firstCall = mClientBus->asyncCall(makePickCall({}), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));

    QVariantMap secondReq;
    secondReq.insert(QStringLiteral("outputList"), QStringLiteral("6:HDMI-1:0:0:1920:1080;"));
    QDBusPendingCall secondCall = mClientBus->asyncCall(makePickCall(secondReq), K_TIMEOUT_MS);
    QVERIFY(openedSpy.wait(K_TIMEOUT_MS));

    firstCall.waitForFinished();
    const QDBusPendingReply<QString> firstReply(firstCall);
    QVERIFY(firstReply.isError());
    QCOMPARE(firstReply.error().name(), QLatin1String(vast::K_SHARE_PICKER_CANCELLED));

    QVERIFY(mManager->hasPendingRequest());
    QCOMPARE(mManager->outputs().size(), 1);
    mManager->selectScreen(QStringLiteral("HDMI-1"), false);

    secondCall.waitForFinished();
    const QDBusPendingReply<QString> secondReply(secondCall);
    QVERIFY2(!secondReply.isError(), qPrintable(secondReply.error().message()));
    QCOMPARE(secondReply.value(), QStringLiteral("[SELECTION]/screen:HDMI-1"));
}

QTEST_GUILESS_MAIN(TestSharePicker)
#include "tst_sharepicker.moc"
