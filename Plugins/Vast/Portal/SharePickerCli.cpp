#include "SharePickerProtocol.hpp"

#include <qcoreapplication.h>
#include <qdbusconnection.h>
#include <qdbusconnectioninterface.h>
#include <qdbuserror.h>
#include <qdbusmessage.h>
#include <qdbuspendingcall.h>
#include <qdbuspendingreply.h>
#include <qsocketnotifier.h>
#include <qstring.h>
#include <qvariant.h>

#include <algorithm>
#include <array>
#include <csignal>
#include <cstdio>
#include <span>
#include <sys/socket.h>
#include <unistd.h>

namespace {

    constexpr int       K_PICK_TIMEOUT_MS = 600000;

    std::array<int, 2>& signalPipeFds() noexcept {
        static std::array<int, 2> fds{-1, -1};
        return fds;
    }

    void handlePosixSignal(int signalNumber) {
        const int writeFd = signalPipeFds()[0];
        if (writeFd < 0)
            return;
        const auto byte = static_cast<unsigned char>(signalNumber & 0xFF);
        const auto res  = ::write(writeFd, &byte, sizeof(byte));
        (void)res;
    }

    [[nodiscard]] bool installSignalPipe() {
        auto& fds = signalPipeFds();
        if (::socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0, fds.data()) != 0)
            return false;

        struct sigaction action{};
        action.sa_handler = handlePosixSignal;
        sigemptyset(&action.sa_mask);
        action.sa_flags = SA_RESTART;

        if (::sigaction(SIGINT, &action, nullptr) != 0 || ::sigaction(SIGTERM, &action, nullptr) != 0) {
            ::close(fds[0]);
            ::close(fds[1]);
            fds[0] = -1;
            fds[1] = -1;
            return false;
        }
        return true;
    }

    void closeSignalPipe() {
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

    [[nodiscard]] int tryFallbackPicker(char** argv) {
        if (qEnvironmentVariableIsSet("VAST_SHARE_PICKER_FALLBACK"))
            return 1;

        qputenv("VAST_SHARE_PICKER_FALLBACK", "1");
        ::execvp("hyprland-share-picker", argv);
        return 1;
    }

    [[nodiscard]] QVariantMap buildRequestMap(std::span<char* const> args) {
        bool allowTokenByDefault = false;
        for (std::size_t i = 1; i < args.size(); ++i) {
            if (QString::fromLocal8Bit(args[i]) == QLatin1String("--allow-token"))
                allowTokenByDefault = true;
        }

        QVariantMap request;
        request.insert(QStringLiteral("allowTokenByDefault"), allowTokenByDefault);
        request.insert(QStringLiteral("windowList"), qEnvironmentVariable("XDPH_WINDOW_SHARING_LIST"));
        request.insert(QStringLiteral("outputList"), qEnvironmentVariable("XDPH_OUTPUT_SHARING_LIST"));
        request.insert(QStringLiteral("workspaceListV3"), qEnvironmentVariable("XDPH_WORKSPACE_SHARING_LIST_V3"));
        request.insert(QStringLiteral("workspaceListV2"), qEnvironmentVariable("XDPH_WORKSPACE_SHARING_LIST_V2"));
        request.insert(QStringLiteral("workspaceListLegacy"), qEnvironmentVariable("XDPH_WORKSPACE_SHARING_LIST"));
        return request;
    }

} // namespace

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QDBusConnection  bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return tryFallbackPicker(argv);

    const QDBusConnectionInterface* iface = bus.interface();
    if (iface == nullptr || !iface->isServiceRegistered(QLatin1String(vast::K_SHARE_PICKER_SERVICE)))
        return tryFallbackPicker(argv);

    const bool       hasSignalPipe = installSignalPipe();
    QSocketNotifier* notifier      = nullptr;
    if (hasSignalPipe) {
        const int signalReadFd = signalPipeFds()[1];
        notifier               = new QSocketNotifier(signalReadFd, QSocketNotifier::Read, &app);
        QObject::connect(notifier, &QSocketNotifier::activated, &app, [&bus, signalReadFd]() {
            unsigned char sigByte = 0;
            const auto    res     = ::read(signalReadFd, &sigByte, sizeof(sigByte));
            (void)res;

            const QDBusMessage cancelMsg = QDBusMessage::createMethodCall(QLatin1String(vast::K_SHARE_PICKER_SERVICE), QLatin1String(vast::K_SHARE_PICKER_PATH),
                                                                          QLatin1String(vast::K_SHARE_PICKER_INTERFACE), QStringLiteral("Cancel"));
            bus.send(cancelMsg);
            QCoreApplication::exit(128 + static_cast<int>(sigByte));
        });
    }

    QDBusMessage callMsg = QDBusMessage::createMethodCall(QLatin1String(vast::K_SHARE_PICKER_SERVICE), QLatin1String(vast::K_SHARE_PICKER_PATH),
                                                          QLatin1String(vast::K_SHARE_PICKER_INTERFACE), QStringLiteral("Pick"));
    callMsg << buildRequestMap(std::span<char* const>(argv, static_cast<std::size_t>(std::max(0, argc))));

    auto* watcher = new QDBusPendingCallWatcher(bus.asyncCall(callMsg, K_PICK_TIMEOUT_MS), &app);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, &app, [watcher]() {
        const QDBusPendingReply<QString> reply(*watcher);
        watcher->deleteLater();

        if (reply.isError()) {
            QCoreApplication::exit(1);
            return;
        }

        const QString selection = reply.value();
        if (!selection.startsWith(QLatin1String("[SELECTION]"))) {
            QCoreApplication::exit(1);
            return;
        }

        const QByteArray utf8 = selection.toUtf8();
        std::fwrite(utf8.constData(), 1, static_cast<std::size_t>(utf8.size()), stdout);
        std::fputc('\n', stdout);
        std::fflush(stdout);
        QCoreApplication::exit(0);
    });

    const int exitCode = QCoreApplication::exec();
    closeSignalPipe();
    return exitCode;
}
