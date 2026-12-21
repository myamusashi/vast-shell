#include "PinentryManager.hpp"
#include "PinentryProtocol.hpp"

#include <qdir.h>
#include <qelapsedtimer.h>
#include <qlocalsocket.h>
#include <qsignalspy.h>
#include <qtemporarydir.h>
#include <qtest.h>

#include <sys/stat.h>

using namespace vast::pinentry;

namespace {

    void sendJsonFrame(QLocalSocket& socket, const QJsonObject& obj) {
        auto frame = encodeFrame(obj);
        QVERIFY(frame.has_value());
        socket.write(*frame);
        socket.flush();
    }

    std::optional<QJsonObject> readNextJsonFrame(QLocalSocket& socket, CFrameDecoder& decoder, int timeoutMs = 2000) {
        QElapsedTimer timer;
        timer.start();
        while (timer.elapsed() < timeoutMs) {
            auto next = decoder.takeNextMessage();
            if (next && next->has_value())
                return **next;

            QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
            if (socket.bytesAvailable() > 0 || socket.waitForReadyRead(20)) {
                decoder.append(socket.readAll());
                auto afterRead = decoder.takeNextMessage();
                if (afterRead && afterRead->has_value())
                    return **afterRead;
            }
        }
        return std::nullopt;
    }

} // namespace

class CTestPinentryManager : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void socketPermissionsAndPinSubmit() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());
        const QString    sockPath = QDir(tempDir.path()).filePath(QStringLiteral("sub/pinentry.sock"));

        CPinentryManager manager(sockPath, true);
        QVERIFY(manager.active());

        struct stat st{};
        QCOMPARE(::stat(QFile::encodeName(sockPath).constData(), &st), 0);
        QCOMPARE(st.st_mode & 0777U, 0600U);

        QLocalSocket client;
        client.connectToServer(sockPath);
        QVERIFY(client.waitForConnected(1000));

        SPinentryRequest req;
        req.requestId      = QStringLiteral("req-1");
        req.source         = EPromptSource::Gpg;
        req.mode           = EPromptMode::Pin;
        req.title          = QStringLiteral("Unlock GPG");
        req.description    = QStringLiteral("Key ABC");
        req.prompt         = QStringLiteral("PIN:");
        req.repeatPrompt   = QStringLiteral("Repeat:");
        req.qualityBar     = true;
        req.genpinLabel    = QStringLiteral("Generate");
        req.timeoutSeconds = 10;

        QSignalSpy openedSpy(&manager, &CPinentryManager::promptOpened);
        sendJsonFrame(client, serializeOpenMessage(req));
        QTRY_COMPARE(openedSpy.count(), 1);

        QVERIFY(manager.hasPendingPrompt());
        QCOMPARE(manager.requestId(), QStringLiteral("req-1"));
        QCOMPARE(manager.title(), QStringLiteral("Unlock GPG"));
        QCOMPARE(manager.timeoutMs(), 10000);

        // Round-trip quality inquiry.
        CFrameDecoder decoder;
        manager.requestQuality(QStringLiteral("hunter2"));
        auto qMsg = readNextJsonFrame(client, decoder);
        QVERIFY(qMsg.has_value());
        QCOMPARE(qMsg->value(QStringLiteral("type")).toString(), QStringLiteral("quality_query"));
        QCOMPARE(qMsg->value(QStringLiteral("pin")).toString(), QStringLiteral("hunter2"));

        QSignalSpy scoreSpy(&manager, &CPinentryManager::qualityScoreChanged);
        sendJsonFrame(client, serializeQualityResult(req.requestId, 64));
        QTRY_COMPARE(scoreSpy.count(), 1);
        QCOMPARE(manager.qualityScore(), 64);

        // Round-trip generate PIN inquiry.
        QSignalSpy genSpy(&manager, &CPinentryManager::generatedPinReceived);
        manager.requestGeneratePin();
        auto genMsg = readNextJsonFrame(client, decoder);
        QVERIFY(genMsg.has_value());
        QCOMPARE(genMsg->value(QStringLiteral("type")).toString(), QStringLiteral("genpin_query"));
        sendJsonFrame(client, serializeGenPinResult(req.requestId, QStringLiteral("rand-999")));
        QTRY_COMPARE(genSpy.count(), 1);
        QCOMPARE(genSpy.first().first().toString(), QStringLiteral("rand-999"));

        // Submit PIN and verify response.
        manager.submitPin(QStringLiteral("rand-999"), true);
        auto resMsg = readNextJsonFrame(client, decoder);
        QVERIFY(resMsg.has_value());
        auto parsedRes = deserializeResultMessage(*resMsg);
        QVERIFY(parsedRes.has_value());
        QCOMPARE(parsedRes->status, EPromptStatus::Ok);
        QCOMPARE(parsedRes->pinUtf8, QByteArray("rand-999"));
        QVERIFY(parsedRes->repeated);
        QVERIFY(!manager.hasPendingPrompt());
    }

    void fifoQueueAndClientDisconnectDismiss() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());
        const QString    sockPath = QDir(tempDir.path()).filePath(QStringLiteral("pinentry.sock"));

        CPinentryManager manager(sockPath, true);
        QVERIFY(manager.active());

        QLocalSocket c1;
        QLocalSocket c2;
        c1.connectToServer(sockPath);
        c2.connectToServer(sockPath);
        QVERIFY(c1.waitForConnected(1000));
        QVERIFY(c2.waitForConnected(1000));

        SPinentryRequest r1;
        r1.requestId = QStringLiteral("first");
        r1.mode      = EPromptMode::Confirm;
        r1.title     = QStringLiteral("First");

        SPinentryRequest r2;
        r2.requestId = QStringLiteral("second");
        r2.mode      = EPromptMode::Confirm;
        r2.title     = QStringLiteral("Second");

        sendJsonFrame(c1, serializeOpenMessage(r1));
        QTRY_COMPARE(manager.requestId(), QStringLiteral("first"));

        sendJsonFrame(c2, serializeOpenMessage(r2));
        QCoreApplication::processEvents();
        QCOMPARE(manager.requestId(), QStringLiteral("first"));

        // Client 1 aborts mid-prompt -> dialog switches immediately to client 2.
        c1.abort();
        QTRY_COMPARE(manager.requestId(), QStringLiteral("second"));

        CFrameDecoder d2;
        manager.confirmNotOk();
        auto resMsg = readNextJsonFrame(c2, d2);
        QVERIFY(resMsg.has_value());
        auto parsed = deserializeResultMessage(*resMsg);
        QVERIFY(parsed.has_value());
        QCOMPARE(parsed->status, EPromptStatus::NotConfirmed);
        QVERIFY(!manager.hasPendingPrompt());
    }

    void lockscreenRejectsAndAbortsActivePrompt() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());
        const QString    sockPath = QDir(tempDir.path()).filePath(QStringLiteral("pinentry.sock"));

        CPinentryManager manager(sockPath, true);
        QVERIFY(manager.active());

        QLocalSocket client;
        client.connectToServer(sockPath);
        QVERIFY(client.waitForConnected(1000));

        SPinentryRequest req;
        req.requestId = QStringLiteral("lock-1");
        req.mode      = EPromptMode::Pin;
        sendJsonFrame(client, serializeOpenMessage(req));
        QTRY_VERIFY(manager.hasPendingPrompt());

        CFrameDecoder decoder;
        manager.setScreenLocked(true);
        QVERIFY(!manager.hasPendingPrompt());

        auto abortedMsg = readNextJsonFrame(client, decoder);
        QVERIFY(abortedMsg.has_value());
        auto abortedRes = deserializeResultMessage(*abortedMsg);
        QVERIFY(abortedRes.has_value());
        QCOMPARE(abortedRes->status, EPromptStatus::Locked);

        // New prompt while locked is immediately rejected.
        QLocalSocket client2;
        client2.connectToServer(sockPath);
        QVERIFY(client2.waitForConnected(1000));

        CFrameDecoder decoder2;
        req.requestId = QStringLiteral("lock-2");
        sendJsonFrame(client2, serializeOpenMessage(req));
        auto rejectedMsg = readNextJsonFrame(client2, decoder2);
        QVERIFY(rejectedMsg.has_value());
        auto rejectedRes = deserializeResultMessage(*rejectedMsg);
        QVERIFY(rejectedRes.has_value());
        QCOMPARE(rejectedRes->status, EPromptStatus::Locked);
        QVERIFY(!manager.hasPendingPrompt());
    }

    void timeoutCompletesWithTimeoutStatus() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());
        const QString    sockPath = QDir(tempDir.path()).filePath(QStringLiteral("pinentry.sock"));

        CPinentryManager manager(sockPath, true);
        QVERIFY(manager.active());

        QLocalSocket client;
        client.connectToServer(sockPath);
        QVERIFY(client.waitForConnected(1000));

        SPinentryRequest req;
        req.requestId      = QStringLiteral("timeout-1");
        req.mode           = EPromptMode::Message;
        req.timeoutSeconds = 1;
        sendJsonFrame(client, serializeOpenMessage(req));
        QTRY_VERIFY(manager.hasPendingPrompt());

        CFrameDecoder decoder;
        auto          msg = readNextJsonFrame(client, decoder, 3000);
        QVERIFY(msg.has_value());
        auto parsed = deserializeResultMessage(*msg);
        QVERIFY(parsed.has_value());
        QCOMPARE(parsed->status, EPromptStatus::Timeout);
        QVERIFY(!manager.hasPendingPrompt());
    }
};

QTEST_MAIN(CTestPinentryManager)
#include "tst_pinentry_manager.moc"
