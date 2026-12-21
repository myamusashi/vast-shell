#include "AskpassAdapter.hpp"
#include "AssuanSession.hpp"
#include "PinentryProtocol.hpp"

#include <qlist.h>
#include <qtest.h>

#include <deque>
#include <functional>

using namespace vast::pinentry;

namespace {

    class CFakePromptBackend final : public IAssuanPromptBackend {
      public:
        using Handler = std::function<SPinentryResult(const SPinentryRequest&, const QualityCallback&, const GenPinCallback&)>;

        explicit CFakePromptBackend(Handler handler) : mHandler(std::move(handler)) {}

        SPinentryResult runPrompt(const SPinentryRequest& request, const QualityCallback& onQualityQuery, const GenPinCallback& onGenPinQuery) override {
            mRequests.push_back(request);
            return mHandler(request, onQualityQuery, onGenPinQuery);
        }

        QList<SPinentryRequest> mRequests;

      private:
        Handler mHandler;
    };

    QList<QByteArray> runAssuanScript(const QList<QByteArray>& inputLines, IAssuanPromptBackend& backend, pid_t fakePid = 4242) {
        std::deque<QByteArray> queue(inputLines.begin(), inputLines.end());
        QList<QByteArray>      output;

        CAssuanSession         session(
            backend, [&output](QByteArrayView line) { output.append(line.toByteArray()); },
            [&queue]() -> std::optional<QByteArray> {
                if (queue.empty())
                    return std::nullopt;
                QByteArray next = std::move(queue.front());
                queue.pop_front();
                return next;
            },
            fakePid);
        session.run();
        return output;
    }

} // namespace

class CTestPinentryProtocol : public QObject {
    Q_OBJECT

  private Q_SLOTS:
    void sanitizeAndMnemonics() {
        QCOMPARE(sanitizeDisplayText(QStringLiteral("Line1\n\tLine2\r\x07\x1B[31mRed")), QStringLiteral("Line1\n\tLine2[31mRed"));
        QCOMPARE(stripAcceleratorMnemonic(QStringLiteral("_OK")), QStringLiteral("OK"));
        QCOMPARE(stripAcceleratorMnemonic(QStringLiteral("_Cancel")), QStringLiteral("Cancel"));
        QCOMPARE(stripAcceleratorMnemonic(QStringLiteral("Keep__Underscore")), QStringLiteral("Keep_Underscore"));
    }

    void percentCodecRoundTrip() {
        QCOMPARE(percentDecodeAssuan("Hello%0AWorld%2520"), QByteArray("Hello\nWorld%20"));
        QCOMPARE(percentEncodeAssuanData(" leading%line\r\n"), QByteArray("%20leading%25line%0D%0A"));
        QCOMPARE(percentDecodeAssuan(percentEncodeAssuanData(" p@ss%w\nord\r")), QByteArray(" p@ss%w\nord\r"));
    }

    void frameCodecRoundTrip() {
        SPinentryRequest req;
        req.requestId      = QStringLiteral("gpg-1-1");
        req.source         = EPromptSource::Gpg;
        req.mode           = EPromptMode::Pin;
        req.title          = QStringLiteral("Unlock Key");
        req.description    = QStringLiteral("Line1\nLine2");
        req.prompt         = QStringLiteral("Passphrase:");
        req.okLabel        = QStringLiteral("_Unlock");
        req.cancelLabel    = QStringLiteral("_Cancel");
        req.repeatPrompt   = QStringLiteral("Repeat:");
        req.qualityBar     = true;
        req.genpinLabel    = QStringLiteral("_Generate");
        req.timeoutSeconds = 30;

        auto encoded = encodeFrame(serializeOpenMessage(req));
        QVERIFY(encoded.has_value());

        CFrameDecoder decoder;
        decoder.append(QByteArrayView(*encoded).first(3));
        auto partial = decoder.takeNextMessage();
        QVERIFY(partial.has_value());
        QVERIFY(!partial->has_value());

        decoder.append(QByteArrayView(*encoded).sliced(3));
        auto complete = decoder.takeNextMessage();
        QVERIFY(complete.has_value());
        QVERIFY(complete->has_value());

        auto decoded = deserializeOpenMessage(**complete);
        QVERIFY(decoded.has_value());
        QCOMPARE(decoded->requestId, req.requestId);
        QCOMPARE(decoded->okLabel, QStringLiteral("Unlock"));
        QCOMPARE(decoded->cancelLabel, QStringLiteral("Cancel"));
        QCOMPARE(decoded->genpinLabel, QStringLiteral("Generate"));
        QCOMPARE(decoded->timeoutSeconds, 30);
        QVERIFY(decoded->qualityBar);
    }

    void assuanGetPinRetryAndRepeat() {
        int                     callCount = 0;
        CFakePromptBackend      backend([&callCount](const SPinentryRequest& req, const auto&, const auto&) {
            ++callCount;
            SPinentryResult res;
            res.requestId = req.requestId;
            res.status    = EPromptStatus::Ok;
            if (callCount == 1) {
                res.pinUtf8 = QByteArray("bad%pass\n");
            } else {
                res.pinUtf8  = QByteArray("good-pass");
                res.repeated = !req.repeatPrompt.isEmpty();
            }
            return res;
        });

        const QList<QByteArray> out = runAssuanScript(
            {
                "SETTITLE GPG%20Title",
                "SETDESC Enter%0APassphrase",
                "SETPROMPT PIN:",
                "SETOK _Unlock",
                "SETCANCEL _Cancel",
                "GETPIN",
                "SETERROR Bad%20passphrase",
                "SETREPEAT Repeat%20PIN:",
                "GETPIN",
                "RESET",
                "GETPIN",
                "BYE",
            },
            backend);

        QCOMPARE(backend.mRequests.size(), 3);
        QCOMPARE(backend.mRequests[0].title, QStringLiteral("GPG Title"));
        QCOMPARE(backend.mRequests[0].description, QStringLiteral("Enter\nPassphrase"));
        QCOMPARE(backend.mRequests[0].okLabel, QStringLiteral("Unlock"));
        QCOMPARE(backend.mRequests[0].error, QString());

        // Retry preserves title/desc and applies SETERROR + SETREPEAT.
        QCOMPARE(backend.mRequests[1].title, QStringLiteral("GPG Title"));
        QCOMPARE(backend.mRequests[1].error, QStringLiteral("Bad passphrase"));
        QCOMPARE(backend.mRequests[1].repeatPrompt, QStringLiteral("Repeat PIN:"));

        // RESET clears title/desc/error.
        QCOMPARE(backend.mRequests[2].title, QString());
        QCOMPARE(backend.mRequests[2].description, QString());
        QCOMPARE(backend.mRequests[2].error, QString());

        QVERIFY(out.contains(QByteArray("D bad%25pass%0A")));
        QVERIFY(out.contains(QByteArray("S PIN_REPEATED")));
        QVERIFY(out.contains(QByteArray("D good-pass")));
        QCOMPARE(out.first(), QByteArray("OK Pleased to meet you"));
        QCOMPARE(out.last(), QByteArray("OK closing connection"));
    }

    void assuanInquireQualityAndGenPin() {
        std::optional<int>        observedScore;
        std::optional<QByteArray> observedGenerated;

        CFakePromptBackend        backend([&](const SPinentryRequest& req, const auto& qualityFn, const auto& genPinFn) {
            observedScore     = qualityFn(QByteArray("s3cr%t"));
            observedGenerated = genPinFn();

            SPinentryResult res;
            res.requestId = req.requestId;
            res.status    = EPromptStatus::Ok;
            res.pinUtf8   = observedGenerated.value_or(QByteArray());
            return res;
        });

        const QList<QByteArray>   out = runAssuanScript(
            {
                "SETQUALITYBAR",
                "SETGENPIN _Generate",
                "GETPIN",
                // Reply to INQUIRE QUALITY
                "D 82",
                "END",
                // Reply to INQUIRE GENPIN
                "D gen%25pin",
                "END",
                "BYE",
            },
            backend);

        QVERIFY(observedScore.has_value());
        QCOMPARE(*observedScore, 82);
        QVERIFY(observedGenerated.has_value());
        QCOMPARE(*observedGenerated, QByteArray("gen%pin"));

        QVERIFY(out.contains(QByteArray("INQUIRE QUALITY s3cr%25t")));
        QVERIFY(out.contains(QByteArray("INQUIRE GENPIN")));
        QVERIFY(out.contains(QByteArray("D gen%25pin")));
    }

    void assuanConfirmAndErrorCodes() {
        QList<EPromptStatus>    statuses = {EPromptStatus::Ok, EPromptStatus::NotConfirmed, EPromptStatus::Canceled, EPromptStatus::Timeout};
        int                     idx      = 0;

        CFakePromptBackend      backend([&](const SPinentryRequest& req, const auto&, const auto&) {
            SPinentryResult res;
            res.requestId = req.requestId;
            res.status    = statuses[idx++];
            return res;
        });

        const QList<QByteArray> out = runAssuanScript(
            {
                "CONFIRM --one-button",
                "SETNOTOK _No",
                "CONFIRM",
                "CONFIRM",
                "SETTIMEOUT 5",
                "MESSAGE",
                "GETINFO flavor",
                "GETINFO pid",
                "BOGUSCMD",
                "BYE",
            },
            backend, 7777);

        QCOMPARE(backend.mRequests.size(), 4);
        QVERIFY(backend.mRequests[0].oneButton);
        QCOMPARE(backend.mRequests[1].notOkLabel, QStringLiteral("No"));
        QCOMPARE(backend.mRequests[3].mode, EPromptMode::Message);
        QCOMPARE(backend.mRequests[3].timeoutSeconds, 5);

        QVERIFY(out.contains(QByteArray("ERR 83886194 Not confirmed")));
        QVERIFY(out.contains(QByteArray("ERR 83886179 Operation cancelled")));
        QVERIFY(out.contains(QByteArray("ERR 83886142 Timeout")));
        QVERIFY(out.contains(QByteArray("D vast")));
        QVERIFY(out.contains(QByteArray("D 7777")));
        QVERIFY(out.contains(QByteArray("ERR 536871187 Unknown command")));
    }

    void askpassMapping() {
        const auto pinParsed = buildAskpassRequest(QStringLiteral("Enter passphrase for key '/home/u/.ssh/id_ed25519':"), QString(), QStringLiteral("ssh-1"));
        QCOMPARE(pinParsed.request.source, EPromptSource::Ssh);
        QCOMPARE(pinParsed.request.mode, EPromptMode::Pin);
        QCOMPARE(pinParsed.request.prompt, QStringLiteral("Passphrase:"));

        SPinentryResult pinRes;
        pinRes.status     = EPromptStatus::Ok;
        pinRes.pinUtf8    = QByteArray("top-secret");
        const auto pinOut = formatAskpassOutcome(pinRes, pinParsed);
        QCOMPARE(pinOut.exitCode, 0);
        QCOMPARE(pinOut.stdoutBytes, QByteArray("top-secret\n"));

        const auto confirmParsed = buildAskpassRequest(QStringLiteral("Allow use of key?"), QStringLiteral("confirm"), QStringLiteral("ssh-2"));
        QCOMPARE(confirmParsed.request.mode, EPromptMode::Confirm);
        SPinentryResult okRes;
        okRes.status          = EPromptStatus::Ok;
        const auto confirmOut = formatAskpassOutcome(okRes, confirmParsed);
        QCOMPARE(confirmOut.exitCode, 0);
        QCOMPARE(confirmOut.stdoutBytes, QByteArray());

        const auto legacyParsed = buildAskpassRequest(QStringLiteral("Are you sure you want to continue connecting (yes/no/[fingerprint])?"), QString(), QStringLiteral("ssh-3"));
        QVERIFY(legacyParsed.legacyConfirmPrompt);
        QCOMPARE(legacyParsed.request.mode, EPromptMode::Confirm);
        const auto legacyOut = formatAskpassOutcome(okRes, legacyParsed);
        QCOMPARE(legacyOut.exitCode, 0);
        QCOMPARE(legacyOut.stdoutBytes, QByteArray("yes\n"));

        const auto noticeParsed = buildAskpassRequest(QStringLiteral("Confirm user presence for key ED25519-SK"), QStringLiteral("none"), QStringLiteral("ssh-4"));
        QCOMPARE(noticeParsed.request.mode, EPromptMode::Notice);

        SPinentryResult cancelRes;
        cancelRes.status = EPromptStatus::Canceled;
        QCOMPARE(formatAskpassOutcome(cancelRes, pinParsed).exitCode, 1);
    }
};

QTEST_MAIN(CTestPinentryProtocol)
#include "tst_pinentry_protocol.moc"
