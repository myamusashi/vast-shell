#include "ProcessModel.hpp"
#include "../Jobs/JobExecutor.hpp"

#include <qcoreapplication.h>
#include <qpointer.h>

#include <algorithm>
#include <csignal>

namespace vast {

    namespace {

        constexpr int                   MIN_POLL_INTERVAL_MS   = 500;
        constexpr int                   WARMUP_SAMPLE_DELAY_MS = 500;
        constexpr int                   POST_ACTION_REFRESH_MS = 200;

        [[nodiscard]] const QList<int>& changedProcessRoles() {
            static const QList<int> roles{
                ProcessModel::PidRole,         ProcessModel::ProgramNameRole,     ProcessModel::CommandRole,          ProcessModel::UserRole,
                ProcessModel::StateRole,       ProcessModel::ThreadsRole,         ProcessModel::CpuPercentRole,       ProcessModel::CpuFormattedRole,
                ProcessModel::MemoryBytesRole, ProcessModel::MemoryFormattedRole, ProcessModel::TimeCentisecondsRole, ProcessModel::TimePlusRole,
            };
            return roles;
        }

        [[nodiscard]] bool defaultDescendingFor(ProcessModel::SortColumn column) noexcept {
            switch (column) {
                case ProcessModel::SortColumn::SortByCpu:
                case ProcessModel::SortColumn::SortByMemory:
                case ProcessModel::SortColumn::SortByTimePlus: return true;
                case ProcessModel::SortColumn::SortByPid:
                case ProcessModel::SortColumn::SortByUser:
                case ProcessModel::SortColumn::SortByProgram:
                case ProcessModel::SortColumn::SortByCommand: return false;
            }
            return true;
        }

    } // namespace

    ProcessModel::ProcessModel(QObject* parent, QString procRoot) :
        QAbstractListModel(parent), mProcRoot(std::move(procRoot)), mTimer(new QTimer(this)), mWarmupTimer(new QTimer(this)), mPostActionRefreshTimer(new QTimer(this)) {
        mTimer->setInterval(mIntervalMs);
        connect(mTimer, &QTimer::timeout, this, &ProcessModel::refresh);

        mWarmupTimer->setSingleShot(true);
        mWarmupTimer->setInterval(WARMUP_SAMPLE_DELAY_MS);
        connect(mWarmupTimer, &QTimer::timeout, this, &ProcessModel::refresh);

        mPostActionRefreshTimer->setSingleShot(true);
        mPostActionRefreshTimer->setInterval(POST_ACTION_REFRESH_MS);
        connect(mPostActionRefreshTimer, &QTimer::timeout, this, &ProcessModel::refresh);
    }

    int ProcessModel::rowCount(const QModelIndex& parent) const {
        if (parent.isValid())
            return 0;
        return static_cast<int>(mVisibleProcesses.size());
    }

    QVariant ProcessModel::data(const QModelIndex& index, int role) const {
        if (!index.isValid() || index.row() < 0 || index.row() >= mVisibleProcesses.size())
            return {};

        const auto& entry = mVisibleProcesses.at(index.row());
        switch (role) {
            case PidRole: return entry.pid;
            case ProgramNameRole: return entry.programName;
            case CommandRole: return entry.command;
            case UserRole: return entry.user;
            case StateRole: return entry.state;
            case ThreadsRole: return entry.threads;
            case CpuPercentRole: return entry.cpuPercent;
            case CpuFormattedRole: return entry.cpuFormatted;
            case MemoryBytesRole: return entry.memoryBytes;
            case MemoryFormattedRole: return entry.memoryFormatted;
            case TimeCentisecondsRole: return entry.timeCentiseconds;
            case TimePlusRole: return entry.timePlus;
            default: return {};
        }
    }

    QHash<int, QByteArray> ProcessModel::roleNames() const {
        return {
            {PidRole, "pid"},
            {ProgramNameRole, "programName"},
            {CommandRole, "command"},
            {UserRole, "user"},
            {StateRole, "processState"},
            {ThreadsRole, "threads"},
            {CpuPercentRole, "cpuPercent"},
            {CpuFormattedRole, "cpuFormatted"},
            {MemoryBytesRole, "memoryBytes"},
            {MemoryFormattedRole, "memoryFormatted"},
            {TimeCentisecondsRole, "timeCentiseconds"},
            {TimePlusRole, "timePlus"},
        };
    }

    void ProcessModel::setRunning(bool running) {
        if (mRunning == running)
            return;

        mRunning = running;
        Q_EMIT runningChanged();

        if (mRunning) {
            if (!mPaused) {
                refresh();
                mWarmupTimer->start();
            }
            updateTimerState();
        } else {
            mTimer->stop();
            mWarmupTimer->stop();
            mPostActionRefreshTimer->stop();
            mCollectorState.previousTotalCpuTicks = 0;
            mCollectorState.previousTicksByPid.clear();
        }
    }

    void ProcessModel::setPaused(bool paused) {
        if (mPaused == paused)
            return;

        mPaused = paused;
        Q_EMIT pausedChanged();
        updateTimerState();

        if (mRunning && !mPaused)
            refresh();
    }

    void ProcessModel::setIntervalMs(int intervalMs) {
        const int clamped = std::max(MIN_POLL_INTERVAL_MS, intervalMs);
        if (mIntervalMs == clamped)
            return;

        mIntervalMs = clamped;
        mTimer->setInterval(mIntervalMs);
        Q_EMIT intervalMsChanged();
    }

    void ProcessModel::setSearchQuery(const QString& query) {
        if (mSearchQuery == query)
            return;

        mSearchQuery = query;
        Q_EMIT searchQueryChanged();
        rebuildVisibleRows();
    }

    void ProcessModel::setSearchScope(SearchScope scope) {
        if (mSearchScope == scope)
            return;

        mSearchScope = scope;
        Q_EMIT searchScopeChanged();
        rebuildVisibleRows();
    }

    void ProcessModel::setSortColumn(SortColumn column) {
        if (mSortColumn == column)
            return;

        mSortColumn = column;
        Q_EMIT sortColumnChanged();
        rebuildVisibleRows();
    }

    void ProcessModel::setSortDescending(bool descending) {
        if (mSortDescending == descending)
            return;

        mSortDescending = descending;
        Q_EMIT sortDescendingChanged();
        rebuildVisibleRows();
    }

    void ProcessModel::setSelectedPid(int pid) {
        const int normalizedPid = pid > 0 ? pid : 0;
        if (mSelectedPid == normalizedPid)
            return;

        mSelectedPid = normalizedPid;
        syncSelectedProcess();
    }

    void ProcessModel::clearSelection() {
        setSelectedPid(0);
    }

    void ProcessModel::toggleSort(SortColumn column) {
        if (mSortColumn == column) {
            setSortDescending(!mSortDescending);
            return;
        }

        mSortColumn     = column;
        mSortDescending = defaultDescendingFor(column);
        Q_EMIT sortColumnChanged();
        Q_EMIT sortDescendingChanged();
        rebuildVisibleRows();
    }

    QVariantMap ProcessModel::get(int row) const {
        if (row < 0 || row >= mVisibleProcesses.size())
            return {};
        return entryToVariantMap(mVisibleProcesses.at(row));
    }

    QVariantMap ProcessModel::findByPid(int pid) const {
        if (pid <= 0)
            return {};
        for (const auto& entry : std::as_const(mAllProcesses)) {
            if (entry.pid == pid)
                return entryToVariantMap(entry);
        }
        return {};
    }

    bool ProcessModel::terminateProcess(int pid) {
        return signalProcess(pid, SIGTERM, QStringLiteral("terminate"));
    }

    bool ProcessModel::killProcess(int pid) {
        return signalProcess(pid, SIGKILL, QStringLiteral("kill"));
    }

    void ProcessModel::refresh() {
        if (mCollectionInFlight) {
            mRefreshQueued = true;
            return;
        }

        mCollectionInFlight = true;
        const QPointer<ProcessModel> self(this);
        auto                         stateCopy = mCollectorState;
        const QString                procRoot  = mProcRoot;

        JobExecutor::instance().post([self, stateCopy = std::move(stateCopy), procRoot]() {
            auto  snapshot = sysusage::collectProcesses(stateCopy, procRoot);
            auto* app      = QCoreApplication::instance();
            if (!app)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, snapshot = std::move(snapshot)]() mutable {
                    if (self.isNull())
                        return;
                    self->applySnapshot(std::move(snapshot));
                },
                Qt::QueuedConnection);
        });
    }

    void ProcessModel::updateTimerState() {
        if (mRunning && !mPaused) {
            if (!mTimer->isActive())
                mTimer->start();
        } else {
            mTimer->stop();
            mWarmupTimer->stop();
        }
    }

    void ProcessModel::applySnapshot(sysusage::SProcessSnapshot snapshot) {
        mCollectionInFlight = false;
        mCollectorState     = std::move(snapshot.nextState);
        mAllProcesses       = std::move(snapshot.processes);

        const bool statsUpdated =
            (mTotalProcessCount != snapshot.totalProcesses) || (mRunningProcessCount != snapshot.runningProcesses) || (mTotalThreadCount != snapshot.totalThreads);
        mTotalProcessCount   = snapshot.totalProcesses;
        mRunningProcessCount = snapshot.runningProcesses;
        mTotalThreadCount    = snapshot.totalThreads;

        if (statsUpdated)
            Q_EMIT statsChanged();

        rebuildVisibleRows();
        syncSelectedProcess();

        if (mRefreshQueued) {
            mRefreshQueued = false;
            refresh();
        }
    }

    bool ProcessModel::matchesFilter(const sysusage::SProcessEntry& entry, const QString& trimmedQuery) const {
        if (trimmedQuery.isEmpty())
            return true;

        switch (mSearchScope) {
            case SearchScope::ScopeProgram: return entry.programName.contains(trimmedQuery, Qt::CaseInsensitive) || entry.command.contains(trimmedQuery, Qt::CaseInsensitive);
            case SearchScope::ScopeUser: return entry.user.contains(trimmedQuery, Qt::CaseInsensitive);
            case SearchScope::ScopePid: return QString::number(entry.pid).contains(trimmedQuery);
            case SearchScope::ScopeAll:
                return entry.programName.contains(trimmedQuery, Qt::CaseInsensitive) || entry.command.contains(trimmedQuery, Qt::CaseInsensitive) ||
                    entry.user.contains(trimmedQuery, Qt::CaseInsensitive) || QString::number(entry.pid).contains(trimmedQuery);
        }
        return true;
    }

    void ProcessModel::rebuildVisibleRows() {
        const QString                  trimmedQuery = mSearchQuery.trimmed();

        QList<sysusage::SProcessEntry> nextVisible;
        nextVisible.reserve(mAllProcesses.size());
        for (const auto& entry : std::as_const(mAllProcesses)) {
            if (matchesFilter(entry, trimmedQuery))
                nextVisible.append(entry);
        }

        const SortColumn column     = mSortColumn;
        const bool       descending = mSortDescending;

        std::ranges::sort(nextVisible, [column, descending](const sysusage::SProcessEntry& lhs, const sysusage::SProcessEntry& rhs) {
            int cmp = 0;
            switch (column) {
                case SortColumn::SortByCpu:
                    if (lhs.cpuPercent < rhs.cpuPercent)
                        cmp = -1;
                    else if (lhs.cpuPercent > rhs.cpuPercent)
                        cmp = 1;
                    break;
                case SortColumn::SortByMemory:
                    if (lhs.memoryBytes < rhs.memoryBytes)
                        cmp = -1;
                    else if (lhs.memoryBytes > rhs.memoryBytes)
                        cmp = 1;
                    break;
                case SortColumn::SortByTimePlus:
                    if (lhs.timeCentiseconds < rhs.timeCentiseconds)
                        cmp = -1;
                    else if (lhs.timeCentiseconds > rhs.timeCentiseconds)
                        cmp = 1;
                    break;
                case SortColumn::SortByPid:
                    if (lhs.pid < rhs.pid)
                        cmp = -1;
                    else if (lhs.pid > rhs.pid)
                        cmp = 1;
                    break;
                case SortColumn::SortByUser: cmp = lhs.user.compare(rhs.user, Qt::CaseInsensitive); break;
                case SortColumn::SortByProgram: cmp = lhs.programName.compare(rhs.programName, Qt::CaseInsensitive); break;
                case SortColumn::SortByCommand: cmp = lhs.command.compare(rhs.command, Qt::CaseInsensitive); break;
            }

            if (cmp != 0)
                return descending ? (cmp > 0) : (cmp < 0);
            return lhs.pid < rhs.pid;
        });

        const qsizetype oldSize = mVisibleProcesses.size();
        const qsizetype newSize = nextVisible.size();
        const qsizetype common  = std::min(oldSize, newSize);

        for (qsizetype row = 0; row < common; ++row) {
            if (mVisibleProcesses.at(row) == nextVisible.at(row))
                continue;
            mVisibleProcesses[row] = nextVisible.at(row);
            const auto modelIndex  = index(static_cast<int>(row));
            Q_EMIT dataChanged(modelIndex, modelIndex, changedProcessRoles());
        }

        if (newSize > oldSize) {
            beginInsertRows({}, static_cast<int>(oldSize), static_cast<int>(newSize - 1));
            for (qsizetype row = oldSize; row < newSize; ++row)
                mVisibleProcesses.append(nextVisible.at(row));
            endInsertRows();
            Q_EMIT countChanged();
        } else if (newSize < oldSize) {
            beginRemoveRows({}, static_cast<int>(newSize), static_cast<int>(oldSize - 1));
            mVisibleProcesses.resize(newSize);
            endRemoveRows();
            Q_EMIT countChanged();
        }
    }

    void ProcessModel::syncSelectedProcess() {
        const int   previousPid = mSelectedPid;
        QVariantMap updated;
        if (mSelectedPid > 0) {
            updated = findByPid(mSelectedPid);
            if (updated.isEmpty())
                mSelectedPid = 0;
        }

        if (updated != mSelectedProcess || previousPid != mSelectedPid) {
            mSelectedProcess = std::move(updated);
            Q_EMIT selectedProcessChanged();
        }
    }

    QVariantMap ProcessModel::entryToVariantMap(const sysusage::SProcessEntry& entry) {
        return {
            {QStringLiteral("pid"), entry.pid},
            {QStringLiteral("programName"), entry.programName},
            {QStringLiteral("command"), entry.command},
            {QStringLiteral("user"), entry.user},
            {QStringLiteral("processState"), entry.state},
            {QStringLiteral("threads"), entry.threads},
            {QStringLiteral("cpuPercent"), entry.cpuPercent},
            {QStringLiteral("cpuFormatted"), entry.cpuFormatted},
            {QStringLiteral("memoryBytes"), entry.memoryBytes},
            {QStringLiteral("memoryFormatted"), entry.memoryFormatted},
            {QStringLiteral("timeCentiseconds"), entry.timeCentiseconds},
            {QStringLiteral("timePlus"), entry.timePlus},
        };
    }

    bool ProcessModel::signalProcess(int pid, int signalNumber, const QString& actionName) {
        const auto result = sysusage::sendSignalToProcess(pid, signalNumber);
        Q_EMIT processActionFinished(result.pid, actionName, result.success, result.errorMessage);
        if (result.success)
            mPostActionRefreshTimer->start();
        return result.success;
    }

} // namespace vast
