#include "AskpassAdapter.hpp"
#include "AssuanSession.hpp"
#include "PinentryProtocol.hpp"
#include "SecureWipe.hpp"

#include <qcoreapplication.h>
#include <qeventloop.h>
#include <qfileinfo.h>
#include <qlocalsocket.h>
#include <qsocketnotifier.h>
#include <qstringlist.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <csignal>
#include <cstdio>
#include <poll.h>
#include <span>
#include <string>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <unistd.h>

namespace {

    constexpr int       K_CONNECT_TIMEOUT_MS = 1500;

    std::array<int, 2>& signalPipeFds() noexcept {
        static std::array<int, 2> fds{-1, -1};
        return fds;
    }

    std::atomic<int>& signalWriteFd() noexcept {
        static std::atomic<int> fd{-1};
        return fd;
    }

    std::atomic<int>& lastSignal() noexcept {
        static std::atomic<int> sig{0};
        return sig;
    }

    void handlePosixSignal(int signalNumber) {
        lastSignal().store(signalNumber, std::memory_order_release);
        const int fd = signalWriteFd().load(std::memory_order_relaxed);
        if (fd < 0)
            return;
        const auto byte = static_cast<unsigned char>(signalNumber & 0xFF);
        const auto res  = ::write(fd, &byte, sizeof(byte));
        (void)res;
    }

    [[nodiscard]] bool installSignalPipe() {
        auto& fds = signalPipeFds();
        (void)signalWriteFd();
        (void)lastSignal();

        if (::socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0, fds.data()) != 0)
            return false;

        signalWriteFd().store(fds[0], std::memory_order_release);

        struct sigaction action{};
        action.sa_handler = handlePosixSignal;
        sigemptyset(&action.sa_mask);
        action.sa_flags = SA_RESTART;

        if (::sigaction(SIGINT, &action, nullptr) != 0 || ::sigaction(SIGTERM, &action, nullptr) != 0 || ::sigaction(SIGHUP, &action, nullptr) != 0) {
            signalWriteFd().store(-1, std::memory_order_release);
            ::close(fds[0]);
            ::close(fds[1]);
            fds[0] = -1;
            fds[1] = -1;
            return false;
        }
        return true;
    }

    void closeSignalPipe() {
        struct sigaction dfl{};
        dfl.sa_handler = SIG_DFL;
        sigemptyset(&dfl.sa_mask);
        (void)::sigaction(SIGINT, &dfl, nullptr);
        (void)::sigaction(SIGTERM, &dfl, nullptr);
        (void)::sigaction(SIGHUP, &dfl, nullptr);
        signalWriteFd().store(-1, std::memory_order_release);

        auto& fds = signalPipeFds();
        if (fds[0] >= 0) {
            ::close(fds[0]);
            fds[0] = -1;
        }
        if (fds[1] >= 0) {
            ::close(fds[1]);
            fds[1] = -1;
        }
    }

    [[nodiscard]] bool envUserDataContains(QStringView token) {
        const QString userData = qEnvironmentVariable("PINENTRY_USER_DATA").toLower();
        return userData.contains(token);
    }

    [[nodiscard]] bool shouldForceFallbackFromEnv() {
        if (envUserDataContains(u"curses") || envUserDataContains(u"tty"))
            return true;
        if (envUserDataContains(u"gui") || envUserDataContains(u"vast"))
            return false;
        return qEnvironmentVariableIsSet("SSH_CONNECTION") || qEnvironmentVariableIsSet("SSH_TTY");
    }

    [[nodiscard]] bool probeSocketReachable(const QString& socketPath) {
        if (socketPath.isEmpty())
            return false;
        QLocalSocket probe;
        probe.connectToServer(socketPath);
        if (!probe.waitForConnected(K_CONNECT_TIMEOUT_MS))
            return false;
        probe.disconnectFromServer();
        return true;
    }

    [[nodiscard]] int tryFallbackPinentry(char** argv) {
        if (qEnvironmentVariableIsSet("VAST_PINENTRY_FALLBACK"))
            return 1;

        qputenv("VAST_PINENTRY_FALLBACK", "1");
        ::execvp("pinentry-curses", argv);
        ::execvp("pinentry-tty", argv);
        return 1;
    }

    [[nodiscard]] bool isStdinClosedOrEof() {
        pollfd descriptor{.fd = STDIN_FILENO, .events = POLLIN | POLLHUP | POLLERR, .revents = 0};
        if (::poll(&descriptor, 1, 0) <= 0)
            return false;
        if ((descriptor.revents & (POLLHUP | POLLERR | POLLNVAL)) != 0)
            return true;
        if ((descriptor.revents & POLLIN) != 0) {
            int available = 0;
            if (::ioctl(STDIN_FILENO, FIONREAD, &available) == 0 && available == 0)
                return true;
        }
        return false;
    }

    void writeFrameAndWipe(QLocalSocket& socket, const QJsonObject& object) {
        auto frame = vast::pinentry::encodeFrame(object);
        if (!frame)
            return;
        const vast::pinentry::CScopedByteArrayWipe frameWipe(*frame);
        socket.write(*frame);
        socket.flush();
    }

    class CSocketPromptBackend final : public vast::pinentry::IAssuanPromptBackend {
      public:
        explicit CSocketPromptBackend(QString socketPath, bool watchStdinEof) : mSocketPath(std::move(socketPath)), mWatchStdinEof(watchStdinEof) {}

        vast::pinentry::SPinentryResult runPrompt(const vast::pinentry::SPinentryRequest& request, const QualityCallback& onQualityQuery,
                                                  const GenPinCallback& onGenPinQuery) override {
            vast::pinentry::SPinentryResult outcome;
            outcome.requestId = request.requestId;
            outcome.status    = vast::pinentry::EPromptStatus::Canceled;

            if (lastSignal().load(std::memory_order_acquire) != 0)
                return outcome;

            QLocalSocket socket;
            socket.connectToServer(mSocketPath);
            if (!socket.waitForConnected(K_CONNECT_TIMEOUT_MS)) {
                outcome.status = vast::pinentry::EPromptStatus::Error;
                return outcome;
            }

            writeFrameAndWipe(socket, vast::pinentry::serializeOpenMessage(request));

            QEventLoop                    loop;
            vast::pinentry::CFrameDecoder decoder;
            bool                          finished = false;

            auto                          finishWith = [&](vast::pinentry::SPinentryResult&& res) {
                if (finished)
                    return;
                finished = true;
                outcome  = std::move(res);
                loop.quit();
            };

            QSocketNotifier* signalNotifier = nullptr;
            const int        signalReadFd   = signalPipeFds()[1];
            if (signalReadFd >= 0) {
                signalNotifier = new QSocketNotifier(signalReadFd, QSocketNotifier::Read, &loop);
                QObject::connect(signalNotifier, &QSocketNotifier::activated, &loop, [&, signalReadFd]() {
                    unsigned char sigByte = 0;
                    const auto    res     = ::read(signalReadFd, &sigByte, sizeof(sigByte));
                    (void)res;
                    socket.abort();
                    vast::pinentry::SPinentryResult canceled;
                    canceled.requestId = request.requestId;
                    canceled.status    = vast::pinentry::EPromptStatus::Canceled;
                    finishWith(std::move(canceled));
                });
            }

            QSocketNotifier* stdinNotifier = nullptr;
            if (mWatchStdinEof) {
                stdinNotifier = new QSocketNotifier(STDIN_FILENO, QSocketNotifier::Read, &loop);
                QObject::connect(stdinNotifier, &QSocketNotifier::activated, &loop, [&]() {
                    if (!isStdinClosedOrEof()) {
                        // Avoid busy-spinning on unread bytes belonging to the next Assuan command.
                        stdinNotifier->setEnabled(false);
                        return;
                    }
                    socket.abort();
                    vast::pinentry::SPinentryResult canceled;
                    canceled.requestId = request.requestId;
                    canceled.status    = vast::pinentry::EPromptStatus::Canceled;
                    finishWith(std::move(canceled));
                });
            }

            QObject::connect(&socket, &QLocalSocket::readyRead, &loop, [&]() {
                QByteArray incoming = socket.readAll();
                decoder.append(incoming);
                vast::pinentry::cleanseByteArray(incoming);

                while (!finished) {
                    auto next = decoder.takeNextMessage();
                    if (!next) {
                        socket.abort();
                        vast::pinentry::SPinentryResult err;
                        err.requestId = request.requestId;
                        err.status    = vast::pinentry::EPromptStatus::Error;
                        finishWith(std::move(err));
                        return;
                    }
                    if (!next->has_value())
                        return;

                    const QJsonObject& msg  = **next;
                    const QString      type = msg.value(QStringLiteral("type")).toString();
                    if (type == QLatin1StringView("result")) {
                        auto parsed = vast::pinentry::deserializeResultMessage(msg);
                        if (parsed) {
                            finishWith(std::move(*parsed));
                        } else {
                            vast::pinentry::SPinentryResult err;
                            err.requestId = request.requestId;
                            err.status    = vast::pinentry::EPromptStatus::Error;
                            finishWith(std::move(err));
                        }
                        return;
                    }

                    if (type == QLatin1StringView("quality_query") && onQualityQuery) {
                        if (stdinNotifier != nullptr)
                            stdinNotifier->setEnabled(false);
                        QString    pinText = msg.value(QStringLiteral("pin")).toString();
                        QByteArray pinUtf8 = pinText.toUtf8();
                        vast::pinentry::cleanseQString(pinText);
                        const vast::pinentry::CScopedByteArrayWipe pinWipe(pinUtf8);

                        const auto                                 score = onQualityQuery(pinUtf8);
                        if (stdinNotifier != nullptr)
                            stdinNotifier->setEnabled(true);
                        if (score)
                            writeFrameAndWipe(socket, vast::pinentry::serializeQualityResult(request.requestId, *score));
                        continue;
                    }

                    if (type == QLatin1StringView("genpin_query") && onGenPinQuery) {
                        if (stdinNotifier != nullptr)
                            stdinNotifier->setEnabled(false);
                        auto generated = onGenPinQuery();
                        if (stdinNotifier != nullptr)
                            stdinNotifier->setEnabled(true);
                        if (generated) {
                            const vast::pinentry::CScopedByteArrayWipe genWipe(*generated);
                            QString                                    pinText = QString::fromUtf8(*generated);
                            writeFrameAndWipe(socket, vast::pinentry::serializeGenPinResult(request.requestId, pinText));
                            vast::pinentry::cleanseQString(pinText);
                        }
                        continue;
                    }
                }
            });

            QObject::connect(&socket, &QLocalSocket::disconnected, &loop, [&]() {
                if (finished)
                    return;
                vast::pinentry::SPinentryResult canceled;
                canceled.requestId = request.requestId;
                canceled.status    = vast::pinentry::EPromptStatus::Canceled;
                finishWith(std::move(canceled));
            });

            loop.exec();
            if (socket.state() == QLocalSocket::ConnectedState) {
                socket.disconnectFromServer();
                socket.waitForDisconnected(100);
            }
            return outcome;
        }

      private:
        QString mSocketPath;
        bool    mWatchStdinEof = false;
    };

    [[nodiscard]] std::optional<QByteArray> readStdInLine() {
        QByteArray line;
        int        ch = 0;
        while ((ch = std::fgetc(stdin)) != EOF) {
            line.append(static_cast<char>(ch));
            if (ch == '\n')
                return line;
        }
        if (!line.isEmpty())
            return line;
        return std::nullopt;
    }

    void writeStdOutLine(QByteArrayView line) {
        if (!line.isEmpty())
            (void)std::fwrite(line.data(), 1, static_cast<std::size_t>(line.size()), stdout);
        (void)std::fputc('\n', stdout);
        (void)std::fflush(stdout);
    }

    [[nodiscard]] bool isAskpassMode(std::span<char* const> args) {
        if (!args.empty() && args[0] != nullptr) {
            const QString exeName = QFileInfo(QString::fromLocal8Bit(args[0])).fileName();
            if (exeName == QLatin1StringView("vast-askpass"))
                return true;
        }
        for (std::size_t i = 1; i < args.size(); ++i) {
            if (QString::fromLocal8Bit(args[i]) == QLatin1StringView("--askpass"))
                return true;
        }
        return false;
    }

    [[nodiscard]] QString resolveSocketPathFromArgs(std::span<char* const> args) {
        for (std::size_t i = 1; i + 1 < args.size(); ++i) {
            if (QString::fromLocal8Bit(args[i]) == QLatin1StringView("--socket"))
                return QString::fromLocal8Bit(args[i + 1]);
        }
        QString envOverride = qEnvironmentVariable("VAST_PINENTRY_SOCKET");
        if (!envOverride.isEmpty())
            return envOverride;
        return vast::pinentry::defaultSocketPath();
    }

    [[nodiscard]] int runAskpass(std::span<char* const> args, const QString& socketPath) {
        QStringList promptParts;
        for (std::size_t i = 1; i < args.size(); ++i) {
            const QString arg = QString::fromLocal8Bit(args[i]);
            if (arg == QLatin1StringView("--askpass"))
                continue;
            if (arg == QLatin1StringView("--socket") && i + 1 < args.size()) {
                ++i;
                continue;
            }
            promptParts.append(arg);
        }

        const QString askpassRequire = qEnvironmentVariable("SSH_ASKPASS_REQUIRE").trimmed().toLower();
        if (askpassRequire != QLatin1StringView("force") && shouldForceFallbackFromEnv())
            return 1;

        if (!probeSocketReachable(socketPath))
            return 1;

        const QString        requestId = QStringLiteral("ssh-%1").arg(static_cast<qint64>(::getpid()));
        const auto           parsed    = vast::pinentry::buildAskpassRequest(promptParts.join(u' '), qEnvironmentVariable("SSH_ASKPASS_PROMPT"), requestId);

        CSocketPromptBackend backend(socketPath, false);
        const auto           result  = backend.runPrompt(parsed.request, {}, {});
        auto                 outcome = vast::pinentry::formatAskpassOutcome(result, parsed);

        if (!outcome.stdoutBytes.isEmpty()) {
            (void)std::fwrite(outcome.stdoutBytes.constData(), 1, static_cast<std::size_t>(outcome.stdoutBytes.size()), stdout);
            (void)std::fflush(stdout);
        }

        const int sig = lastSignal().load(std::memory_order_acquire);
        if (sig != 0)
            return 128 + sig;
        return outcome.exitCode;
    }

    [[nodiscard]] int runAssuan(std::span<char* const> args, char** rawArgv, const QString& socketPath) {
        for (std::size_t i = 1; i < args.size(); ++i) {
            const QString arg = QString::fromLocal8Bit(args[i]);
            if (arg == QLatin1StringView("--version")) {
                std::puts("pinentry-vast 0.1.0");
                return 0;
            }
            if (arg == QLatin1StringView("--help")) {
                std::puts("Usage: pinentry-vast [--askpass [PROMPT]] [--socket PATH] [--version]");
                return 0;
            }
        }

        if (shouldForceFallbackFromEnv() || !probeSocketReachable(socketPath))
            return tryFallbackPinentry(rawArgv);

        CSocketPromptBackend           backend(socketPath, true);
        vast::pinentry::CAssuanSession session(backend, writeStdOutLine, readStdInLine, ::getpid());
        session.run();
        return 0;
    }

} // namespace

int main(int argc, char** argv) {
    const QCoreApplication app(argc, argv);
    const bool             hasSignalPipe = installSignalPipe();
    (void)hasSignalPipe;

    const std::span<char* const> args(argv, static_cast<std::size_t>(std::max(0, argc)));
    const QString                socketPath = resolveSocketPathFromArgs(args);
    const int                    exitCode   = isAskpassMode(args) ? runAskpass(args, socketPath) : runAssuan(args, argv, socketPath);

    closeSignalPipe();
    return exitCode;
}
