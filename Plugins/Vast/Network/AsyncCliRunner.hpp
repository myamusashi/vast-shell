#pragma once

#include <qbytearray.h>
#include <qhash.h>
#include <qobject.h>
#include <qprocess.h>
#include <qset.h>
#include <qstring.h>
#include <qstringlist.h>

#include <functional>

namespace vast {

    struct SCliResult {
        bool                 timedOut{false};
        bool                 failedToStart{false};
        int                  exitCode{-1};
        QProcess::ExitStatus exitStatus{QProcess::NormalExit};
        QByteArray           stdoutData;
        QByteArray           stderrData;
        QString              processError;

        [[nodiscard]] bool   succeeded() const noexcept {
            return !timedOut && !failedToStart && exitStatus == QProcess::NormalExit && exitCode == 0;
        }
    };

    // Non-blocking QProcess runner with per-invocation timeout guards and safe
    // teardown on owner destruction. Owned via Qt parent-child hierarchy.
    class CAsyncCliRunner final : public QObject {
        Q_OBJECT

      public:
        using Callback = std::function<void(const SCliResult&)>;

        explicit CAsyncCliRunner(QObject* parent = nullptr);
        ~CAsyncCliRunner() override;
        CAsyncCliRunner(const CAsyncCliRunner&)            = delete;
        CAsyncCliRunner& operator=(const CAsyncCliRunner&) = delete;
        CAsyncCliRunner(CAsyncCliRunner&&)                 = delete;
        CAsyncCliRunner& operator=(CAsyncCliRunner&&)      = delete;

        // Runs a named single-flight command; returns false without starting if slotKey is already active.
        bool runSingle(const QString& slotKey, const QString& executable, const QStringList& args, int timeoutMs, Callback callback);

        // Runs a one-shot command independently of single-flight slots.
        void runOneShot(const QString& executable, const QStringList& args, int timeoutMs, Callback callback);

      private:
        void                      startManaged(const QString& slotKey, const QString& executable, const QStringList& args, int timeoutMs, Callback callback);
        void                      releaseProcess(const QString& slotKey, QProcess* proc);

        QHash<QString, QProcess*> mSlotProcesses;
        QSet<QProcess*>           mActiveProcesses;
    };

} // namespace vast
