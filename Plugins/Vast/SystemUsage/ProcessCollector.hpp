#pragma once

#include <qbytearrayview.h>
#include <qhash.h>
#include <qlist.h>
#include <qstring.h>
#include <qtypes.h>

#include <optional>
#include <utility>

namespace vast::sysusage {

    struct SProcessRawStat {
        bool    valid{false};
        QString programName;
        char    state{'?'};
        int     parentPid{0};
        quint64 utimeTicks{0};
        quint64 stimeTicks{0};
        int     threadCount{0};
        quint64 startTimeTicks{0};
        quint64 rssPages{0};
    };

    struct SProcessEntry {
        int                pid{0};
        QString            programName;
        QString            command;
        QString            user;
        QString            state;
        int                threads{0};
        double             cpuPercent{0.0};
        QString            cpuFormatted;
        quint64            memoryBytes{0};
        QString            memoryFormatted;
        quint64            timeCentiseconds{0};
        QString            timePlus;

        [[nodiscard]] bool operator==(const SProcessEntry& other) const noexcept;
    };

    struct SProcessCollectorState {
        quint64                                 previousTotalCpuTicks{0};
        QHash<int, std::pair<quint64, quint64>> previousTicksByPid;
        QHash<quint32, QString>                 usernameCache;
    };

    struct SProcessSnapshot {
        QList<SProcessEntry>   processes;
        int                    totalProcesses{0};
        int                    runningProcesses{0};
        int                    totalThreads{0};
        SProcessCollectorState nextState;
    };

    struct SProcessSignalResult {
        int     pid{0};
        bool    success{false};
        QString errorMessage;
    };

    [[nodiscard]] SProcessRawStat        parseProcPidStat(QByteArrayView content);
    [[nodiscard]] QString                parseProcPidCmdline(QByteArrayView content, const QString& fallbackProgramName);
    [[nodiscard]] std::optional<quint32> parseProcPidUid(QByteArrayView statusContent) noexcept;
    [[nodiscard]] QString                resolveUsername(quint32 uid, QHash<quint32, QString>& cache);
    [[nodiscard]] SProcessSnapshot       collectProcesses(const SProcessCollectorState& previousState, const QString& procRoot = QStringLiteral("/proc"), quint64 pageSizeBytes = 0,
                                                          quint64 clockTicksPerSecond = 0);
    [[nodiscard]] SProcessSignalResult   sendSignalToProcess(int pid, int signalNumber);

} // namespace vast::sysusage
