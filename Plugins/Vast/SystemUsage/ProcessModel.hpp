#pragma once

#include "ProcessCollector.hpp"

#include <qabstractitemmodel.h>
#include <qbytearray.h>
#include <qcontainerfwd.h>
#include <qhash.h>
#include <qlist.h>
#include <qnamespace.h>
#include <qobject.h>
#include <qqmlintegration.h>
#include <qstring.h>
#include <qtimer.h>
#include <qtmetamacros.h>
#include <qtypes.h>
#include <qvariant.h>

class tst_SystemUsage;

namespace vast {

    // Ownership: QML-parented when instantiated declaratively in QML; internal QTimers are Qt-parented to this.
    class ProcessModel : public QAbstractListModel {
        Q_OBJECT
        QML_NAMED_ELEMENT(ProcessModel)

        Q_PROPERTY(bool running READ isRunning WRITE setRunning NOTIFY runningChanged)
        Q_PROPERTY(bool paused READ isPaused WRITE setPaused NOTIFY pausedChanged)
        Q_PROPERTY(int intervalMs READ intervalMs WRITE setIntervalMs NOTIFY intervalMsChanged)
        Q_PROPERTY(qsizetype count READ count NOTIFY countChanged)
        Q_PROPERTY(int totalProcessCount READ totalProcessCount NOTIFY statsChanged)
        Q_PROPERTY(int runningProcessCount READ runningProcessCount NOTIFY statsChanged)
        Q_PROPERTY(int totalThreadCount READ totalThreadCount NOTIFY statsChanged)
        Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY searchQueryChanged)
        Q_PROPERTY(SearchScope searchScope READ searchScope WRITE setSearchScope NOTIFY searchScopeChanged)
        Q_PROPERTY(SortColumn sortColumn READ sortColumn WRITE setSortColumn NOTIFY sortColumnChanged)
        Q_PROPERTY(bool sortDescending READ sortDescending WRITE setSortDescending NOTIFY sortDescendingChanged)
        Q_PROPERTY(int selectedPid READ selectedPid WRITE setSelectedPid NOTIFY selectedProcessChanged)
        Q_PROPERTY(bool hasSelectedProcess READ hasSelectedProcess NOTIFY selectedProcessChanged)
        Q_PROPERTY(QVariantMap selectedProcess READ selectedProcess NOTIFY selectedProcessChanged)

      public:
        enum Roles : uint16_t {
            PidRole = Qt::UserRole + 1,
            ProgramNameRole,
            CommandRole,
            UserRole,
            StateRole,
            ThreadsRole,
            CpuPercentRole,
            CpuFormattedRole,
            MemoryBytesRole,
            MemoryFormattedRole,
            TimeCentisecondsRole,
            TimePlusRole,
        };
        Q_ENUM(Roles)

        enum class SortColumn : uint8_t {
            SortByCpu = 0,
            SortByMemory,
            SortByTimePlus,
            SortByPid,
            SortByUser,
            SortByProgram,
            SortByCommand,
        };
        Q_ENUM(SortColumn)

        enum class SearchScope : uint8_t {
            ScopeAll = 0,
            ScopeProgram,
            ScopeUser,
            ScopePid,
        };
        Q_ENUM(SearchScope)

        explicit ProcessModel(QObject* parent = nullptr, QString procRoot = QStringLiteral("/proc"));
        ~ProcessModel() override                                       = default;
        ProcessModel(const ProcessModel&)                              = delete;
        ProcessModel& operator=(const ProcessModel&)                   = delete;
        ProcessModel(ProcessModel&&)                                   = delete;
        ProcessModel&                        operator=(ProcessModel&&) = delete;

        [[nodiscard]] int                    rowCount(const QModelIndex& parent = {}) const override;
        [[nodiscard]] QVariant               data(const QModelIndex& index, int role = Qt::DisplayRole) const override;
        [[nodiscard]] QHash<int, QByteArray> roleNames() const override;

        [[nodiscard]] bool                   isRunning() const noexcept {
            return mRunning;
        }
        void               setRunning(bool running);

        [[nodiscard]] bool isPaused() const noexcept {
            return mPaused;
        }
        void              setPaused(bool paused);

        [[nodiscard]] int intervalMs() const noexcept {
            return mIntervalMs;
        }
        void                    setIntervalMs(int intervalMs);

        [[nodiscard]] qsizetype count() const noexcept {
            return mVisibleProcesses.size();
        }
        [[nodiscard]] int totalProcessCount() const noexcept {
            return mTotalProcessCount;
        }
        [[nodiscard]] int runningProcessCount() const noexcept {
            return mRunningProcessCount;
        }
        [[nodiscard]] int totalThreadCount() const noexcept {
            return mTotalThreadCount;
        }

        [[nodiscard]] const QString& searchQuery() const noexcept {
            return mSearchQuery;
        }
        void                      setSearchQuery(const QString& query);

        [[nodiscard]] SearchScope searchScope() const noexcept {
            return mSearchScope;
        }
        void                     setSearchScope(SearchScope scope);

        [[nodiscard]] SortColumn sortColumn() const noexcept {
            return mSortColumn;
        }
        void               setSortColumn(SortColumn column);

        [[nodiscard]] bool sortDescending() const noexcept {
            return mSortDescending;
        }
        void              setSortDescending(bool descending);

        [[nodiscard]] int selectedPid() const noexcept {
            return mSelectedPid;
        }
        void               setSelectedPid(int pid);

        [[nodiscard]] bool hasSelectedProcess() const noexcept {
            return mSelectedPid > 0 && !mSelectedProcess.isEmpty();
        }
        [[nodiscard]] const QVariantMap& selectedProcess() const noexcept {
            return mSelectedProcess;
        }

        Q_INVOKABLE void                      refresh();
        Q_INVOKABLE void                      toggleSort(vast::ProcessModel::SortColumn column);
        Q_INVOKABLE void                      clearSelection();
        [[nodiscard]] Q_INVOKABLE QVariantMap get(int row) const;
        [[nodiscard]] Q_INVOKABLE QVariantMap findByPid(int pid) const;
        Q_INVOKABLE bool                      terminateProcess(int pid);
        Q_INVOKABLE bool                      killProcess(int pid);

      Q_SIGNALS:
        void runningChanged();
        void pausedChanged();
        void intervalMsChanged();
        void countChanged();
        void statsChanged();
        void searchQueryChanged();
        void searchScopeChanged();
        void sortColumnChanged();
        void sortDescendingChanged();
        void selectedProcessChanged();
        void processActionFinished(int pid, const QString& action, bool success, const QString& errorMessage);

      private:
        QString                          mProcRoot;
        QTimer*                          mTimer{nullptr};
        QTimer*                          mWarmupTimer{nullptr};
        QTimer*                          mPostActionRefreshTimer{nullptr};
        bool                             mRunning{false};
        bool                             mPaused{false};
        bool                             mCollectionInFlight{false};
        bool                             mRefreshQueued{false};
        int                              mIntervalMs{2000};

        int                              mTotalProcessCount{0};
        int                              mRunningProcessCount{0};
        int                              mTotalThreadCount{0};

        QString                          mSearchQuery;
        SearchScope                      mSearchScope{SearchScope::ScopeAll};
        SortColumn                       mSortColumn{SortColumn::SortByCpu};
        bool                             mSortDescending{true};

        int                              mSelectedPid{0};
        QVariantMap                      mSelectedProcess;

        sysusage::SProcessCollectorState mCollectorState;
        QList<sysusage::SProcessEntry>   mAllProcesses;
        QList<sysusage::SProcessEntry>   mVisibleProcesses;

        void                             updateTimerState();
        void                             applySnapshot(sysusage::SProcessSnapshot snapshot);
        void                             rebuildVisibleRows();
        void                             syncSelectedProcess();
        [[nodiscard]] bool               matchesFilter(const sysusage::SProcessEntry& entry, const QString& trimmedQuery) const;
        [[nodiscard]] static QVariantMap entryToVariantMap(const sysusage::SProcessEntry& entry);
        bool                             signalProcess(int pid, int signalNumber, const QString& actionName);

        friend class ::tst_SystemUsage;
    };

} // namespace vast
