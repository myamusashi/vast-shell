#include "AsyncCliRunner.hpp"

#include <qtimer.h>

#include <memory>
#include <utility>

namespace vast {

    CAsyncCliRunner::CAsyncCliRunner(QObject* parent) : QObject(parent) {}

    CAsyncCliRunner::~CAsyncCliRunner() {
        const QList<QProcess*> remaining = mActiveProcesses.values();
        mActiveProcesses.clear();
        mSlotProcesses.clear();
        for (QProcess* proc : remaining) {
            proc->disconnect(this);
            proc->kill();
            proc->waitForFinished(500);
            proc->deleteLater();
        }
    }

    bool CAsyncCliRunner::runSingle(const QString& slotKey, const QString& executable, const QStringList& args, int timeoutMs, Callback callback) {
        if (mSlotProcesses.contains(slotKey))
            return false;
        startManaged(slotKey, executable, args, timeoutMs, std::move(callback));
        return true;
    }

    void CAsyncCliRunner::runOneShot(const QString& executable, const QStringList& args, int timeoutMs, Callback callback) {
        startManaged({}, executable, args, timeoutMs, std::move(callback));
    }

    void CAsyncCliRunner::releaseProcess(const QString& slotKey, QProcess* proc) {
        if (!slotKey.isEmpty() && mSlotProcesses.value(slotKey) == proc)
            mSlotProcesses.remove(slotKey);
        mActiveProcesses.remove(proc);
    }

    void CAsyncCliRunner::startManaged(const QString& slotKey, const QString& executable, const QStringList& args, int timeoutMs, Callback callback) {
        auto* proc = new QProcess(this);
        mActiveProcesses.insert(proc);
        if (!slotKey.isEmpty())
            mSlotProcesses.insert(slotKey, proc);

        auto  completed = std::make_shared<bool>(false);
        auto  cb        = std::make_shared<Callback>(std::move(callback));

        auto* timer = new QTimer(proc);
        timer->setSingleShot(true);

        connect(timer, &QTimer::timeout, this, [this, slotKey, proc, completed, cb]() {
            if (*completed)
                return;
            *completed = true;
            releaseProcess(slotKey, proc);
            proc->disconnect(this);
            proc->kill();
            proc->deleteLater();

            SCliResult result;
            result.timedOut     = true;
            result.processError = QStringLiteral("Timed out waiting for CLI command.");
            if (*cb)
                (*cb)(result);
        });

        connect(proc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished), this, [this, slotKey, proc, timer, completed, cb](int exitCode, QProcess::ExitStatus exitStatus) {
            if (*completed)
                return;
            *completed = true;
            timer->stop();
            releaseProcess(slotKey, proc);

            SCliResult result;
            result.exitCode   = exitCode;
            result.exitStatus = exitStatus;
            result.stdoutData = proc->readAllStandardOutput();
            result.stderrData = proc->readAllStandardError();
            proc->deleteLater();

            if (*cb)
                (*cb)(result);
        });

        connect(proc, &QProcess::errorOccurred, this, [this, slotKey, proc, timer, completed, cb](QProcess::ProcessError /*error*/) {
            if (*completed)
                return;
            *completed = true;
            timer->stop();
            releaseProcess(slotKey, proc);

            SCliResult result;
            result.failedToStart = true;
            result.processError  = proc->errorString();
            proc->deleteLater();

            if (*cb)
                (*cb)(result);
        });

        timer->start(timeoutMs);
        proc->start(executable, args);
    }

} // namespace vast
