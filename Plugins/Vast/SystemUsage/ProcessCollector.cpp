#include "ProcessCollector.hpp"
#include "SystemFormatters.hpp"
#include "SystemStatParsers.hpp"

#include <qdir.h>
#include <qfile.h>

#include <pwd.h>
#include <sys/stat.h>
#include <unistd.h>

#include <algorithm>
#include <cctype>
#include <cerrno>
#include <charconv>
#include <cmath>
#include <csignal>
#include <iterator>
#include <string_view>
#include <vector>

namespace vast::sysusage {

    namespace {

        constexpr quint64              DEFAULT_PAGE_SIZE_BYTES        = 4096;
        constexpr quint64              DEFAULT_CLOCK_TICKS_PER_SECOND = 100;
        constexpr size_t               INITIAL_PASSWD_BUFFER_SIZE     = 1024;
        constexpr size_t               MAX_PASSWD_BUFFER_SIZE         = 65536;

        [[nodiscard]] std::string_view toStringView(QByteArrayView byteView) noexcept {
            return {byteView.data(), static_cast<size_t>(byteView.size())};
        }

        [[nodiscard]] QByteArray readProcFile(const QString& path) {
            QFile file(path);
            if (!file.open(QIODevice::ReadOnly))
                return {};
            return file.readAll();
        }

        [[nodiscard]] std::optional<std::string_view> consumeToken(std::string_view& text) noexcept {
            size_t offset = 0;
            while (offset < text.size() && std::isspace(static_cast<unsigned char>(text[offset])))
                ++offset;
            text.remove_prefix(offset);
            if (text.empty())
                return std::nullopt;

            size_t end = 0;
            while (end < text.size() && !std::isspace(static_cast<unsigned char>(text[end])))
                ++end;

            const std::string_view token = text.substr(0, end);
            text.remove_prefix(end);
            return token;
        }

        [[nodiscard]] std::optional<quint64> parseUnsignedToken(std::string_view token) noexcept {
            quint64 value = 0;
            // NOLINTNEXTLINE(cppcoreguidelines-pro-bounds-pointer-arithmetic,bugprone-suspicious-stringview-data-usage)
            const auto result = std::from_chars(token.data(), token.data() + token.size(), value);
            // NOLINTNEXTLINE(cppcoreguidelines-pro-bounds-pointer-arithmetic,bugprone-suspicious-stringview-data-usage)
            if (result.ec != std::errc{} || result.ptr != token.data() + token.size())
                return std::nullopt;
            return value;
        }

        [[nodiscard]] std::optional<qint64> parseSignedToken(std::string_view token) noexcept {
            qint64 value = 0;
            // NOLINTNEXTLINE(cppcoreguidelines-pro-bounds-pointer-arithmetic,bugprone-suspicious-stringview-data-usage)
            const auto result = std::from_chars(token.data(), token.data() + token.size(), value);
            // NOLINTNEXTLINE(cppcoreguidelines-pro-bounds-pointer-arithmetic,bugprone-suspicious-stringview-data-usage)
            if (result.ec != std::errc{} || result.ptr != token.data() + token.size())
                return std::nullopt;
            return value;
        }

        [[nodiscard]] std::optional<int> parsePidDirectoryName(const QString& name) noexcept {
            if (name.isEmpty())
                return std::nullopt;

            int pid = 0;
            for (const QChar ch : name) {
                const ushort code = ch.unicode();
                if (code < u'0' || code > u'9')
                    return std::nullopt;
                const int digit = static_cast<int>(code - u'0');
                if (pid > (std::numeric_limits<int>::max() - digit) / 10)
                    return std::nullopt;
                pid = pid * 10 + digit;
            }
            return pid > 0 ? std::optional<int>{pid} : std::nullopt;
        }

        [[nodiscard]] std::optional<quint32> readDirectoryOwnerUid(const QString& directoryPath) noexcept {
            const QByteArray encodedPath = QFile::encodeName(directoryPath);
            struct stat      statBuf{};
            if (::stat(encodedPath.constData(), &statBuf) != 0)
                return std::nullopt;
            return static_cast<quint32>(statBuf.st_uid);
        }

        [[nodiscard]] quint64 detectPageSizeBytes() noexcept {
            const auto raw = static_cast<qint64>(::sysconf(_SC_PAGESIZE));
            return raw > 0 ? static_cast<quint64>(raw) : DEFAULT_PAGE_SIZE_BYTES;
        }

        [[nodiscard]] quint64 detectClockTicksPerSecond() noexcept {
            const auto raw = static_cast<qint64>(::sysconf(_SC_CLK_TCK));
            return raw > 0 ? static_cast<quint64>(raw) : DEFAULT_CLOCK_TICKS_PER_SECOND;
        }

        [[nodiscard]] QString describeProcessState(char stateChar) {
            switch (stateChar) {
                case 'R': return QStringLiteral("Running");
                case 'S': return QStringLiteral("Sleeping");
                case 'D': return QStringLiteral("Disk Sleep");
                case 'Z': return QStringLiteral("Zombie");
                case 'T': return QStringLiteral("Stopped");
                case 't': return QStringLiteral("Tracing");
                case 'I': return QStringLiteral("Idle");
                default: return QString(QChar::fromLatin1(stateChar));
            }
        }

    } // namespace

    bool SProcessEntry::operator==(const SProcessEntry& other) const noexcept {
        return pid == other.pid && programName == other.programName && command == other.command && user == other.user && state == other.state && threads == other.threads &&
            std::abs(cpuPercent - other.cpuPercent) < 0.05 && cpuFormatted == other.cpuFormatted && memoryBytes == other.memoryBytes && memoryFormatted == other.memoryFormatted &&
            timeCentiseconds == other.timeCentiseconds && timePlus == other.timePlus;
    }

    SProcessRawStat parseProcPidStat(QByteArrayView content) {
        SProcessRawStat        parsed;
        const std::string_view text       = toStringView(content);
        const size_t           openParen  = text.find('(');
        const size_t           closeParen = text.rfind(')');
        if (openParen == std::string_view::npos || closeParen == std::string_view::npos || closeParen <= openParen)
            return parsed;

        const std::string_view commView = text.substr(openParen + 1, closeParen - openParen - 1);
        parsed.programName              = QString::fromUtf8(commView.data(), static_cast<qsizetype>(commView.size()));

        std::string_view remainder = text.substr(closeParen + 1);

        // Fields after (comm) are 0-indexed starting at /proc/<pid>/stat field 3 (state).
        for (int fieldIndex = 0; fieldIndex <= 21; ++fieldIndex) {
            const auto token = consumeToken(remainder);
            if (!token)
                return parsed;

            switch (fieldIndex) {
                case 0: // state
                    parsed.state = token->empty() ? '?' : token->front();
                    break;
                case 1: { // ppid
                    const auto ppid = parseSignedToken(*token);
                    if (!ppid)
                        return parsed;
                    parsed.parentPid = static_cast<int>(*ppid);
                    break;
                }
                case 11: { // utime
                    const auto utime = parseUnsignedToken(*token);
                    if (!utime)
                        return parsed;
                    parsed.utimeTicks = *utime;
                    break;
                }
                case 12: { // stime
                    const auto stime = parseUnsignedToken(*token);
                    if (!stime)
                        return parsed;
                    parsed.stimeTicks = *stime;
                    break;
                }
                case 17: { // num_threads
                    const auto threads = parseSignedToken(*token);
                    if (!threads)
                        return parsed;
                    parsed.threadCount = static_cast<int>(std::max<qint64>(0, *threads));
                    break;
                }
                case 19: { // starttime
                    const auto startTime = parseUnsignedToken(*token);
                    if (!startTime)
                        return parsed;
                    parsed.startTimeTicks = *startTime;
                    break;
                }
                case 21: { // rss (pages)
                    const auto rss = parseSignedToken(*token);
                    if (!rss)
                        return parsed;
                    parsed.rssPages = static_cast<quint64>(std::max<qint64>(0, *rss));
                    break;
                }
                default: break;
            }
        }

        parsed.valid = true;
        return parsed;
    }

    QString parseProcPidCmdline(QByteArrayView content, const QString& fallbackProgramName) {
        if (!content.isEmpty()) {
            QByteArray cleaned;
            cleaned.reserve(content.size());

            bool previousWasSpace = true;
            for (const char ch : content) {
                const bool isDelimiter = (ch == '\0' || ch == '\n' || ch == '\r' || ch == '\t');
                if (isDelimiter) {
                    if (!previousWasSpace) {
                        cleaned.append(' ');
                        previousWasSpace = true;
                    }
                } else {
                    cleaned.append(ch);
                    previousWasSpace = (ch == ' ');
                }
            }

            const QString result = QString::fromUtf8(cleaned).trimmed();
            if (!result.isEmpty())
                return result;
        }

        if (fallbackProgramName.isEmpty())
            return {};
        return u'[' + fallbackProgramName + u']';
    }

    std::optional<quint32> parseProcPidUid(QByteArrayView statusContent) noexcept {
        const std::string_view text      = toStringView(statusContent);
        size_t                 lineStart = 0;

        while (lineStart < text.size()) {
            size_t lineEnd = text.find('\n', lineStart);
            if (lineEnd == std::string_view::npos)
                lineEnd = text.size();

            const std::string_view line = text.substr(lineStart, lineEnd - lineStart);
            lineStart                   = lineEnd + 1;

            if (!line.starts_with("Uid:"))
                continue;

            std::string_view values  = line.substr(4);
            const auto       realTok = consumeToken(values);
            if (!realTok)
                return std::nullopt;
            const auto effectiveTok = consumeToken(values);
            const auto selectedTok  = effectiveTok ? *effectiveTok : *realTok;
            const auto parsedUid    = parseUnsignedToken(selectedTok);
            if (!parsedUid || *parsedUid > std::numeric_limits<quint32>::max())
                return std::nullopt;
            return static_cast<quint32>(*parsedUid);
        }

        return std::nullopt;
    }

    QString resolveUsername(quint32 uid, QHash<quint32, QString>& cache) {
        const auto cached = cache.constFind(uid);
        if (cached != cache.constEnd())
            return cached.value();

        struct passwd     pwd{};
        struct passwd*    result = nullptr;
        std::vector<char> buffer(INITIAL_PASSWD_BUFFER_SIZE);

        int               rc = 0;
        while ((rc = ::getpwuid_r(static_cast<uid_t>(uid), &pwd, buffer.data(), buffer.size(), &result)) == ERANGE && buffer.size() < MAX_PASSWD_BUFFER_SIZE) {
            buffer.resize(buffer.size() * 2);
        }

        QString username;
        if (rc == 0 && result != nullptr && result->pw_name != nullptr) {
            username = QString::fromUtf8(result->pw_name);
        } else {
            username = QString::number(uid);
        }

        cache.insert(uid, username);
        return username;
    }

    SProcessSnapshot collectProcesses(const SProcessCollectorState& previousState, const QString& procRoot, quint64 pageSizeBytes, quint64 clockTicksPerSecond) {
        SProcessSnapshot snapshot;
        snapshot.nextState.usernameCache = previousState.usernameCache;

        const quint64    effectivePageSize   = pageSizeBytes > 0 ? pageSizeBytes : detectPageSizeBytes();
        const quint64    effectiveClockTicks = clockTicksPerSecond > 0 ? clockTicksPerSecond : detectClockTicksPerSecond();

        const QByteArray statContent             = readProcFile(procRoot + QStringLiteral("/stat"));
        const auto       cpuStat                 = parseCpuStat(statContent);
        const quint64    currentCpu              = cpuStat.valid ? cpuStat.aggregate.total() : 0;
        snapshot.nextState.previousTotalCpuTicks = currentCpu;

        const quint64 totalCpuDelta =
            (previousState.previousTotalCpuTicks > 0 && currentCpu > previousState.previousTotalCpuTicks) ? (currentCpu - previousState.previousTotalCpuTicks) : 0;

        const QDir procDir(procRoot);
        const auto entries = procDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::NoSort);
        snapshot.processes.reserve(entries.size());
        snapshot.nextState.previousTicksByPid.reserve(entries.size());

        for (const QString& entryName : entries) {
            const auto pidOpt = parsePidDirectoryName(entryName);
            if (!pidOpt)
                continue;

            const int        pid     = *pidOpt;
            const QString    pidPath = procRoot + u'/' + entryName;

            const QByteArray pidStatContent = readProcFile(pidPath + QStringLiteral("/stat"));
            if (pidStatContent.isEmpty())
                continue;

            const SProcessRawStat rawStat = parseProcPidStat(pidStatContent);
            if (!rawStat.valid)
                continue;

            const QByteArray cmdlineContent = readProcFile(pidPath + QStringLiteral("/cmdline"));
            const QString    command        = parseProcPidCmdline(cmdlineContent, rawStat.programName);

            const QByteArray statusContent = readProcFile(pidPath + QStringLiteral("/status"));
            auto             uidOpt        = parseProcPidUid(statusContent);
            if (!uidOpt)
                uidOpt = readDirectoryOwnerUid(pidPath);
            const QString username = uidOpt ? resolveUsername(*uidOpt, snapshot.nextState.usernameCache) : QStringLiteral("?");

            const quint64 procCpuTicks     = rawStat.utimeTicks + rawStat.stimeTicks;
            const quint64 memoryBytes      = rawStat.rssPages * effectivePageSize;
            const quint64 timeCentiseconds = (procCpuTicks * 100ULL) / effectiveClockTicks;

            double        cpuPercent = 0.0;
            if (totalCpuDelta > 0) {
                const auto prevIt = previousState.previousTicksByPid.constFind(pid);
                if (prevIt != previousState.previousTicksByPid.constEnd() && prevIt.value().first == rawStat.startTimeTicks && procCpuTicks >= prevIt.value().second) {
                    const quint64 procDelta = procCpuTicks - prevIt.value().second;
                    cpuPercent              = std::clamp((static_cast<double>(procDelta) * 100.0) / static_cast<double>(totalCpuDelta), 0.0, 100.0);
                }
            }

            snapshot.nextState.previousTicksByPid.insert(pid, {rawStat.startTimeTicks, procCpuTicks});

            ++snapshot.totalProcesses;
            if (rawStat.state == 'R')
                ++snapshot.runningProcesses;
            snapshot.totalThreads += rawStat.threadCount;

            snapshot.processes.append(SProcessEntry{
                .pid              = pid,
                .programName      = rawStat.programName,
                .command          = command,
                .user             = username,
                .state            = describeProcessState(rawStat.state),
                .threads          = rawStat.threadCount,
                .cpuPercent       = cpuPercent,
                .cpuFormatted     = formatProcessCpuPercent(cpuPercent),
                .memoryBytes      = memoryBytes,
                .memoryFormatted  = formatProcessMemory(memoryBytes),
                .timeCentiseconds = timeCentiseconds,
                .timePlus         = formatProcessTimePlus(timeCentiseconds),
            });
        }

        return snapshot;
    }

    SProcessSignalResult sendSignalToProcess(int pid, int signalNumber) {
        if (pid <= 1) {
            return SProcessSignalResult{
                .pid          = pid,
                .success      = false,
                .errorMessage = QStringLiteral("Refusing to signal system process (PID %1)").arg(pid),
            };
        }

        if (pid == static_cast<int>(::getpid())) {
            return SProcessSignalResult{
                .pid          = pid,
                .success      = false,
                .errorMessage = QStringLiteral("Refusing to signal the shell process itself"),
            };
        }

        if (signalNumber != SIGTERM && signalNumber != SIGKILL) {
            return SProcessSignalResult{
                .pid          = pid,
                .success      = false,
                .errorMessage = QStringLiteral("Unsupported process signal %1").arg(signalNumber),
            };
        }

        if (::kill(static_cast<pid_t>(pid), signalNumber) == 0) {
            return SProcessSignalResult{
                .pid          = pid,
                .success      = true,
                .errorMessage = {},
            };
        }

        const int err = errno;
        QString   message;
        switch (err) {
            case EPERM: message = QStringLiteral("Permission denied"); break;
            case ESRCH: message = QStringLiteral("Process no longer exists"); break;
            case EINVAL: message = QStringLiteral("Invalid signal"); break;
            default: message = QStringLiteral("Failed to signal process (errno %1)").arg(err); break;
        }

        return SProcessSignalResult{
            .pid          = pid,
            .success      = false,
            .errorMessage = message,
        };
    }

} // namespace vast::sysusage
