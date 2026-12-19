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

#include <csignal>
#include <cstdio>
#include <sys/socket.h>
#include <unistd.h>

namespace {

    constexpr int K_PICK_TIMEOUT_MS = 600000;

    int           gSignalPipe[2] = {-1, -1};

    void          handlePosixSignal(int signalNumber) {
        if (gSignalPipe[0] < 0)
            return;
        const auto byte = static_cast<unsigned char>(signalNumber & 0xFF);
        const auto res  = ::write(gSignalPipe[0], &byte, sizeof(byte));
        (void)res;
    }

    [[nodiscard]] bool installSignalPipe() {
        if (::socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0, gSignalPipe) != 0)
            return false;

        struct sigaction action{};
        action.sa_handler = handlePosixSignal;
        sigemptyset(&action.sa_mask);
        action.sa_flags = SA_RESTART;

        if (::sigaction(SIGINT, &action, nullptr) != 0 || ::sigaction(SIGTERM, &action, nullptr) != 0) {
            ::close(gSignalPipe[0]);
            ::close(gSignalPipe[1]);
            gSignalPipe[0] = -1;
            gSignalPipe[1] = -1;
            return false;
        }
        return true;
    }

    void closeSignalPipe() {
        if (gSignalPipe[0] >= 0) {
            ::close(gSignalPipe[0]);
            gSignalPipe[0] = -1;
        }
        if (gSignalPipe[1] >= 0) {
            ::close(gSignalPipe[1]);
            gSignalPipe[1] = -1;
        }
    }

    [[nodiscard]] int tryFallbackPicker(char** argv) {
        if (qEnvironmentVariableIsSet("VAST_SHARE_PICKER_FALLBACK"))
            return 1;

        qputenv("VAST_SHARE_PICKER_FALLBACK", "1");
        ::execvp("hyprland-share-picker", argv);
        return 1;
    }

    [[nodiscard]] QVariantMap buildRequestMap(int argc, char** argv) {
        bool allowTokenByDefault = false;
        for (int i = 1; i < argc; ++i) {
            if (QString::fromLocal8Bit(argv[i]) == QLatin1String("--allow-token"))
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
        notifier = new QSocketNotifier(gSignalPipe[1], QSocketNotifier::Read, &app);
        QObject::connect(notifier, &QSocketNotifier::activated, &app, [&app, &bus]() {
            unsigned char sigByte = 0;
            const auto    res     = ::read(gSignalPipe[1], &sigByte, sizeof(sigByte));
            (void)res;

            QDBusMessage cancelMsg = QDBusMessage::createMethodCall(QLatin1String(vast::K_SHARE_PICKER_SERVICE), QLatin1String(vast::K_SHARE_PICKER_PATH),
                                                                    QLatin1String(vast::K_SHARE_PICKER_INTERFACE), QStringLiteral("Cancel"));
            bus.send(cancelMsg);
            app.exit(128 + static_cast<int>(sigByte));
        });
    }

    QDBusMessage callMsg = QDBusMessage::createMethodCall(QLatin1String(vast::K_SHARE_PICKER_SERVICE), QLatin1String(vast::K_SHARE_PICKER_PATH),
                                                          QLatin1String(vast::K_SHARE_PICKER_INTERFACE), QStringLiteral("Pick"));
    callMsg << buildRequestMap(argc, argv);

    auto* watcher = new QDBusPendingCallWatcher(bus.asyncCall(callMsg, K_PICK_TIMEOUT_MS), &app);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, &app, [&app, watcher]() {
        const QDBusPendingReply<QString> reply(*watcher);
        watcher->deleteLater();

        if (reply.isError()) {
            app.exit(1);
            return;
        }

        const QString selection = reply.value();
        if (!selection.startsWith(QLatin1String("[SELECTION]"))) {
            app.exit(1);
            return;
        }

        const QByteArray utf8 = selection.toUtf8();
        std::fwrite(utf8.constData(), 1, static_cast<std::size_t>(utf8.size()), stdout);
        std::fputc('\n', stdout);
        std::fflush(stdout);
        app.exit(0);
    });

    const int exitCode = app.exec();
    closeSignalPipe();
    return exitCode;
}
