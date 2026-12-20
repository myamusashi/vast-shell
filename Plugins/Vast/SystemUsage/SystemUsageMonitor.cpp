#include "SystemUsageMonitor.hpp"
#include "../Jobs/JobExecutor.hpp"
#include "StorageCollector.hpp"

#include <qcoreapplication.h>
#include <qdir.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qpointer.h>
#include <qprocess.h>
#include <qstringview.h>

#include <sys/utsname.h>
#include <algorithm>
#include <cmath>

namespace vast {

    namespace {
        constexpr qint64         STORAGE_SAMPLE_INTERVAL_MILLISECONDS  = 8000;
        constexpr qint64         WIRELESS_SAMPLE_INTERVAL_MILLISECONDS = 8000;

        [[nodiscard]] QByteArray readFileTrimmed(const QString& path) {
            QFile file(path);
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
                return {};
            return file.readAll().trimmed();
        }

        [[nodiscard]] QString detectGpuNameFromSysfs() {
            const QDir drmDir(QStringLiteral("/sys/class/drm"));
            const auto cards = drmDir.entryList(QStringList{QStringLiteral("card[0-9]*")}, QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);

            for (const auto& card : cards) {
                if (card.contains(u'-'))
                    continue;

                const QString    ueventPath    = drmDir.absoluteFilePath(card) + QStringLiteral("/device/uevent");
                const QByteArray ueventContent = readFileTrimmed(ueventPath);
                if (ueventContent.isEmpty())
                    continue;

                const QString                text  = QString::fromUtf8(ueventContent.data(), ueventContent.size());
                const auto                   lines = QStringView(text).split(u'\n');

                static constexpr QStringView pciSlotPrefix = u"PCI_SLOT_NAME=";

                QString                      pciSlot;
                for (const auto& line : lines) {
                    if (line.startsWith(pciSlotPrefix)) {
                        pciSlot = line.mid(pciSlotPrefix.size()).trimmed().toString();
                        break;
                    }
                }

                if (!pciSlot.isEmpty()) {
                    const QString    udevDataPath = QStringLiteral("/run/udev/data/+pci:") + pciSlot;
                    const QByteArray udevData     = readFileTrimmed(udevDataPath);
                    if (!udevData.isEmpty()) {
                        const QString gpuName = sysusage::parseUdevPciGpuName(udevData);
                        if (!gpuName.isEmpty())
                            return gpuName;
                    }
                }
            }

            return {};
        }

    } // namespace

    SystemUsageMonitor::SystemUsageMonitor(QObject* parent, QString procNetDevPath, QString lspciProgram, QString sysRoot) :
        QObject(parent), mTimer(new QTimer(this)), mSensorScanner(sysRoot), mNetworkScanner(std::move(sysRoot)), mWirelessReader(new WirelessBitrateReader(this)),
        mCpuCoresModel(new CpuCoresModel(this)), mFilesystemsModel(new FilesystemsModel(this)), mProcNetDevPath(std::move(procNetDevPath)), mLspciProgram(std::move(lspciProgram)) {
        initializeStaticInfo();

        connect(mWirelessReader, &WirelessBitrateReader::bitrateResolved, this, [this](const QString& interfaceName, int bitrateMbps) {
            if (interfaceName != mWirelessInterface)
                return;
            if (bitrateMbps != mWirelessLinkSpeed) {
                mWirelessLinkSpeed = bitrateMbps;
                Q_EMIT wirelessLinkSpeedChanged();
            }
        });

        mTimer->setInterval(2000);
        connect(mTimer, &QTimer::timeout, this, [this]() {
            if (mRunning)
                sampleNow();
            else if (mSummaryRunning)
                sampleSummaryAsync();
        });
    }

    void SystemUsageMonitor::detectGpuNameFromLspciAsync() {
        auto* process = new QProcess(this);
        auto* timeout = new QTimer(process);
        timeout->setSingleShot(true);
        timeout->setInterval(1000);
        connect(timeout, &QTimer::timeout, process, &QProcess::kill);

        connect(process, &QProcess::finished, this, [this, process](int exitCode, QProcess::ExitStatus exitStatus) {
            if (exitStatus == QProcess::NormalExit && exitCode == 0)
                applyGpuName(sysusage::parseLspciGpuName(process->readAllStandardOutput()));
            process->deleteLater();
        });
        connect(process, &QProcess::errorOccurred, this, [process](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart)
                process->deleteLater();
        });

        process->start(mLspciProgram, {});
        timeout->start();
    }

    void SystemUsageMonitor::applyGpuName(const QString& name) {
        if (!name.isEmpty() && name != mGpuName) {
            mGpuName = name;
            Q_EMIT gpuNameChanged();
        }
    }

    void SystemUsageMonitor::setRunning(bool running) {
        if (mRunning == running)
            return;

        mRunning = running;
        Q_EMIT runningChanged();

        if (mRunning)
            mLastSampleTime.start();
        else
            mPreviousNetCounters.clear();
        updateSampling();
    }

    bool SystemUsageMonitor::isSummaryRunning() const noexcept {
        return mSummaryRunning;
    }

    void SystemUsageMonitor::setSummaryRunning(bool running) {
        if (mSummaryRunning == running)
            return;

        mSummaryRunning = running;
        Q_EMIT summaryRunningChanged();
        if (!mRunning)
            updateSampling();
    }

    void SystemUsageMonitor::updateSampling() {
        if (mRunning) {
            sampleNow();
        } else if (mSummaryRunning) {
            sampleSummaryAsync();
        } else {
            mTimer->stop();
            ++mSummaryGeneration;
            mPreviousCpuStat = {};
            setCpuUsageReady(false);
            return;
        }
        mTimer->start();
    }

    bool SystemUsageMonitor::isCpuUsageReady() const noexcept {
        return mCpuUsageReady;
    }

    void SystemUsageMonitor::setCpuUsageReady(bool ready) {
        if (mCpuUsageReady == ready)
            return;

        mCpuUsageReady = ready;
        Q_EMIT cpuUsageReadyChanged();
    }

    void SystemUsageMonitor::setWiredInterface(const QString& iface) {
        if (mWiredInterface == iface)
            return;
        mWiredInterface = iface;
        Q_EMIT wiredInterfaceChanged();
    }

    void SystemUsageMonitor::ensureGraphicsInfoLoaded() {
        if (!mGraphicsProbe) {
            mGraphicsProbe = new GraphicsInfoProbe(this);
            connect(mGraphicsProbe, &GraphicsInfoProbe::finished, this, [this](const sysusage::GraphicsSummary& summary) {
                mGraphicsSummary = summary;
                Q_EMIT graphicsInfoChanged();
            });
        }
        mGraphicsProbe->startProbe();
    }

    void SystemUsageMonitor::initializeStaticInfo() {
        // 1. Kernel name & Architecture from uname(2)
        struct utsname hostInfo{};
        if (uname(&hostInfo) == 0) {
            mKernelName = QString::fromUtf8(hostInfo.release);
            mArchDesign = QString::fromUtf8(hostInfo.machine);
        }

        // 2. OS Release info
        QByteArray osReleaseContent = readFileTrimmed(QStringLiteral("/etc/os-release"));
        if (osReleaseContent.isEmpty()) {
            osReleaseContent = readFileTrimmed(QStringLiteral("/usr/lib/os-release"));
        }
        if (!osReleaseContent.isEmpty()) {
            const auto osRelease = sysusage::parseOsRelease(osReleaseContent);
            mOsId                = osRelease.id;
            mOsIdLike            = osRelease.idLike;
            mOsPrettyName        = !osRelease.prettyName.isEmpty() ? osRelease.prettyName : osRelease.name;
        }

        // 3. CPU model name
        const QByteArray cpuinfoContent = readFileTrimmed(QStringLiteral("/proc/cpuinfo"));
        if (!cpuinfoContent.isEmpty()) {
            mCpuName = sysusage::parseCpuModelName(cpuinfoContent);
        }
        // 4. GPU model name
        mGpuName = detectGpuNameFromSysfs();

        // 5. Sensor scanner init
        mSensorScanner.scan();
        mBatteryTechnologies = mSensorScanner.readBatteryTechnology();
        refreshBatteryHealth();
        for (const auto& coreInfo : mSensorScanner.coreFrequencyPaths())
            mFrequencyPathByCoreId.insert(coreInfo.coreId, coreInfo.frequencyPath);
        mWirelessInterface = mNetworkScanner.detectWirelessInterface();

        // 6. lspci fallback is async; skip entirely when udev already resolved the name
        if (mGpuName.isEmpty())
            detectGpuNameFromLspciAsync();
    }

    void SystemUsageMonitor::sampleNow() {
        const double elapsedSeconds = mLastSampleTime.isValid() ? static_cast<double>(mLastSampleTime.restart()) / 1000.0 : 2.0;

        // Do not apply an older background snapshot after a full refresh.
        ++mSummaryGeneration;
        applyCpuSnapshot(sysusage::parseCpuStat(readFileTrimmed(QStringLiteral("/proc/stat"))), true);
        applyMemorySnapshot(sysusage::parseMemInfo(readFileTrimmed(QStringLiteral("/proc/meminfo"))));
        sampleUptime();
        sampleSensors();
        sampleNetwork(elapsedSeconds);

        if (!mLastStorageSample.isValid() || mLastStorageSample.elapsed() >= STORAGE_SAMPLE_INTERVAL_MILLISECONDS) {
            sampleStorageAsync();
            mLastStorageSample.restart();
        }
    }

    void SystemUsageMonitor::sampleSummaryAsync() {
        if (mSummaryInFlight)
            return;

        mSummaryInFlight = true;
        const QPointer<SystemUsageMonitor> self(this);
        JobExecutor::instance().post([self, generation = mSummaryGeneration]() {
            auto       cpu    = sysusage::parseCpuStat(readFileTrimmed(QStringLiteral("/proc/stat")));
            const auto memory = sysusage::parseMemInfo(readFileTrimmed(QStringLiteral("/proc/meminfo")));
            auto*      app    = QCoreApplication::instance();
            if (!app)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, generation, cpu = std::move(cpu), memory]() mutable {
                    auto* monitor = self.data();
                    if (!monitor)
                        return;
                    monitor->mSummaryInFlight = false;
                    if (monitor->mRunning || !monitor->mSummaryRunning || generation != monitor->mSummaryGeneration)
                        return;
                    monitor->applyCpuSnapshot(std::move(cpu), false);
                    monitor->applyMemorySnapshot(memory);
                },
                Qt::QueuedConnection);
        });
    }

    void SystemUsageMonitor::applyCpuSnapshot(sysusage::CpuStatSnapshot currentStat, bool includeCoreDetails) {
        if (!currentStat.valid) {
            mPreviousCpuStat = {};
            setCpuUsageReady(false);
            return;
        }

        if (mPreviousCpuStat.valid) {
            const int percent = sysusage::computeCpuUsagePercent(mPreviousCpuStat.aggregate, currentStat.aggregate);
            if (percent != mCpuPerc) {
                mCpuPerc = percent;
                Q_EMIT cpuPercChanged();
            }
            setCpuUsageReady(true);
        }

        if (!includeCoreDetails) {
            mPreviousCpuStat = std::move(currentStat);
            return;
        }

        // Sample per-core frequencies and usage; driven by /proc/stat so no-cpufreq systems still list cores
        QList<CpuCoreEntry> coreEntries;
        coreEntries.reserve(currentStat.perCore.size());

        for (auto coreIterator = currentStat.perCore.cbegin(); coreIterator != currentStat.perCore.cend(); ++coreIterator) {
            const int  coreId                = coreIterator.key();
            int        freqMHz               = 0;
            const auto frequencyPathIterator = mFrequencyPathByCoreId.constFind(coreId);
            if (frequencyPathIterator != mFrequencyPathByCoreId.constEnd()) {
                const QByteArray freqContent = readFileTrimmed(frequencyPathIterator.value());
                if (auto parsedFreq = sysusage::parseFrequencyMHz(freqContent)) {
                    freqMHz = *parsedFreq;
                }
            }

            int coreUsage = 0;
            if (mPreviousCpuStat.valid) {
                const auto previousIterator = mPreviousCpuStat.perCore.constFind(coreId);
                if (previousIterator != mPreviousCpuStat.perCore.constEnd()) {
                    coreUsage = sysusage::computeCpuUsagePercent(previousIterator.value(), coreIterator.value());
                }
            }

            coreEntries.append(CpuCoreEntry{
                .coreId       = coreId,
                .freqMHz      = freqMHz,
                .usagePercent = coreUsage,
            });
        }

        mCpuCoresModel->updateCores(coreEntries);
        mPreviousCpuStat = std::move(currentStat);
    }

    void SystemUsageMonitor::applyMemorySnapshot(const sysusage::MemInfoSnapshot& mem) {
        if (!mem.valid)
            return;

        if (mem.totalKiB != mMemTotal) {
            mMemTotal = mem.totalKiB;
            Q_EMIT memTotalChanged();
        }
        if (mem.usedKiB != mMemUsed) {
            mMemUsed = mem.usedKiB;
            Q_EMIT memUsedChanged();

            const double usedGiB = static_cast<double>(mMemUsed) / 1048576.0;
            if (std::abs(usedGiB - mMemUsedGiB) >= 0.001) {
                mMemUsedGiB = usedGiB;
                Q_EMIT memUsedGiBChanged();
            }
        }
    }

    void SystemUsageMonitor::sampleUptime() {
        const QByteArray uptimeContent = readFileTrimmed(QStringLiteral("/proc/uptime"));
        if (uptimeContent.isEmpty())
            return;

        if (auto seconds = sysusage::parseUptimeSeconds(uptimeContent)) {
            const QString formatted = sysusage::formatUptime(*seconds);
            if (formatted != mUptimeFormatted) {
                mUptimeFormatted = formatted;
                Q_EMIT uptimeFormattedChanged();
            }
        }
    }

    void SystemUsageMonitor::updateTemperature(std::optional<double> reading, double& cachedValue, void (SystemUsageMonitor::*changedSignal)()) {
        if (reading) {
            if (std::abs(*reading - cachedValue) >= 0.1) {
                cachedValue = *reading;
                Q_EMIT(this->*changedSignal)();
            }
        } else if (cachedValue != 0.0) {
            cachedValue = 0.0;
            Q_EMIT(this->*changedSignal)();
        }
    }

    void SystemUsageMonitor::sampleSensors() {
        updateTemperature(mSensorScanner.readCpuTemperature(), mCpuTemp, &SystemUsageMonitor::cpuTempChanged);
        updateTemperature(mSensorScanner.readGpuTemperature(), mGpuTemp, &SystemUsageMonitor::gpuTempChanged);
        updateTemperature(mSensorScanner.readBatteryTemperature(), mBatteryTemp, &SystemUsageMonitor::batteryTempChanged);
    }

    void SystemUsageMonitor::refreshBatteryHealth() {
        const SBatteryHealthSummary summary = mSensorScanner.readBatteryHealth();
        QVariantList                entries;
        entries.reserve(summary.batteries.size());
        for (const auto& battery : summary.batteries) {
            entries.append(QVariantMap{
                {QStringLiteral("name"), battery.name},
                {QStringLiteral("designCapacity"), static_cast<double>(battery.designCapacity)},
                {QStringLiteral("currentCapacity"), static_cast<double>(battery.currentCapacity)},
                {QStringLiteral("health"), battery.healthPercent},
            });
        }

        const auto   nextDesign  = static_cast<double>(summary.totalDesignCapacity);
        const auto   nextCurrent = static_cast<double>(summary.totalCurrentCapacity);
        const double nextOverall = summary.overallHealthPercent;

        if (entries != mBatteries || std::abs(nextDesign - mTotalDesignCapacity) > 0.5 || std::abs(nextCurrent - mTotalCurrentCapacity) > 0.5 ||
            std::abs(nextOverall - mOverallBatteryHealth) >= 0.01) {
            mBatteries            = std::move(entries);
            mTotalDesignCapacity  = nextDesign;
            mTotalCurrentCapacity = nextCurrent;
            mOverallBatteryHealth = nextOverall;
            Q_EMIT batteryHealthChanged();
        }
    }

    void SystemUsageMonitor::resetWiredState() {
        if (mWiredDownloadSpeed > 0.0) {
            mWiredDownloadSpeed = 0.0;
            Q_EMIT wiredDownloadSpeedChanged();
        }
        if (mWiredUploadSpeed > 0.0) {
            mWiredUploadSpeed = 0.0;
            Q_EMIT wiredUploadSpeedChanged();
        }
    }

    void SystemUsageMonitor::resetWirelessState() {
        if (!mWirelessInterface.isEmpty()) {
            mWirelessInterface.clear();
            Q_EMIT wirelessInterfaceChanged();
        }
        if (mWirelessLinkSpeed != 0) {
            mWirelessLinkSpeed = 0;
            Q_EMIT wirelessLinkSpeedChanged();
        }
        if (mWirelessDownloadSpeed > 0.0) {
            mWirelessDownloadSpeed = 0.0;
            Q_EMIT wirelessDownloadSpeedChanged();
        }
        if (mWirelessUploadSpeed > 0.0) {
            mWirelessUploadSpeed = 0.0;
            Q_EMIT wirelessUploadSpeedChanged();
        }
    }

    void SystemUsageMonitor::sampleNetwork(double elapsedSeconds) {
        const QByteArray netdevContent = readFileTrimmed(mProcNetDevPath);
        if (netdevContent.isEmpty()) {
            mNetworkScanner.updateInterfaces({});
            resetWiredState();
            resetWirelessState();
            if (mStatusVPNInterface != QStringLiteral("disconnected")) {
                mStatusVPNInterface = QStringLiteral("disconnected");
                Q_EMIT statusVPNInterfaceChanged();
            }
            mPreviousNetCounters.clear();
            return;
        }

        const auto currentCounters = sysusage::parseNetDev(netdevContent);
        mNetworkScanner.updateInterfaces(currentCounters.keys());

        if (!mWirelessInterface.isEmpty() && !currentCounters.contains(mWirelessInterface)) {
            resetWirelessState();
        }

        if (mWirelessInterface.isEmpty()) {
            const QString wireless = mNetworkScanner.detectWirelessInterface();
            if (!wireless.isEmpty()) {
                mWirelessInterface = wireless;
                Q_EMIT wirelessInterfaceChanged();
            }
        }

        updateInterfaceMetrics(mWiredInterface, currentCounters, elapsedSeconds, mTotalWiredDownloadUsage, &SystemUsageMonitor::totalWiredDownloadUsageChanged,
                               mTotalWiredUploadUsage, &SystemUsageMonitor::totalWiredUploadUsageChanged, mWiredDownloadSpeed, &SystemUsageMonitor::wiredDownloadSpeedChanged,
                               mWiredUploadSpeed, &SystemUsageMonitor::wiredUploadSpeedChanged, &SystemUsageMonitor::resetWiredState);

        updateInterfaceMetrics(mWirelessInterface, currentCounters, elapsedSeconds, mTotalWirelessDownloadUsage, &SystemUsageMonitor::totalWirelessDownloadUsageChanged,
                               mTotalWirelessUploadUsage, &SystemUsageMonitor::totalWirelessUploadUsageChanged, mWirelessDownloadSpeed,
                               &SystemUsageMonitor::wirelessDownloadSpeedChanged, mWirelessUploadSpeed, &SystemUsageMonitor::wirelessUploadSpeedChanged,
                               &SystemUsageMonitor::resetWirelessState);

        mPreviousNetCounters = currentCounters;

        // Check VPN status
        const QString vpn = mNetworkScanner.detectVpnStatus();
        if (vpn != mStatusVPNInterface) {
            mStatusVPNInterface = vpn;
            Q_EMIT statusVPNInterfaceChanged();
        }

        // Request wireless bitrate every 8s by deadline, independent of sampleNow() call rate
        if ((!mLastWirelessSample.isValid() || mLastWirelessSample.elapsed() >= WIRELESS_SAMPLE_INTERVAL_MILLISECONDS) && !mWirelessInterface.isEmpty()) {
            if (mWirelessReader->requestBitrateMbps(mWirelessInterface)) {
                mLastWirelessSample.restart();
            }
        }
    }

    void SystemUsageMonitor::updateInterfaceMetrics(const QString& interfaceName, const QHash<QString, sysusage::NetInterfaceCounters>& currentCounters, double elapsedSeconds,
                                                    double& totalDownUsage, void (SystemUsageMonitor::*totalDownSignal)(), double& totalUpUsage,
                                                    void (SystemUsageMonitor::*totalUpSignal)(), double& downSpeed, void (SystemUsageMonitor::*downSpeedSignal)(), double& upSpeed,
                                                    void (SystemUsageMonitor::*upSpeedSignal)(), void (SystemUsageMonitor::*resetFn)()) {
        if (interfaceName.isEmpty() || !currentCounters.contains(interfaceName)) {
            (this->*resetFn)();
            return;
        }

        const auto   current   = currentCounters.value(interfaceName);
        const double totalDown = static_cast<double>(current.rxBytes) / 1048576.0;
        const double totalUp   = static_cast<double>(current.txBytes) / 1048576.0;

        if (std::abs(totalDown - totalDownUsage) >= 0.01) {
            totalDownUsage = totalDown;
            Q_EMIT(this->*totalDownSignal)();
        }
        if (std::abs(totalUp - totalUpUsage) >= 0.01) {
            totalUpUsage = totalUp;
            Q_EMIT(this->*totalUpSignal)();
        }

        if (mPreviousNetCounters.contains(interfaceName)) {
            const auto   prev         = mPreviousNetCounters.value(interfaceName);
            const double newDownSpeed = sysusage::computeNetSpeedMiBps(prev.rxBytes, current.rxBytes, elapsedSeconds);
            const double newUpSpeed   = sysusage::computeNetSpeedMiBps(prev.txBytes, current.txBytes, elapsedSeconds);

            if (std::abs(newDownSpeed - downSpeed) >= 0.005) {
                downSpeed = newDownSpeed;
                Q_EMIT(this->*downSpeedSignal)();
            }
            if (std::abs(newUpSpeed - upSpeed) >= 0.005) {
                upSpeed = newUpSpeed;
                Q_EMIT(this->*upSpeedSignal)();
            }
        }
    }

    void SystemUsageMonitor::sampleStorageAsync() {
        if (mStorageCollectionInFlight)
            return;

        mStorageCollectionInFlight = true;
        const QPointer<SystemUsageMonitor> self(this);
        JobExecutor::instance().post([self]() {
            auto  summary = sysusage::collectStorage();
            auto* app     = QCoreApplication::instance();
            if (!app)
                return;

            QMetaObject::invokeMethod(
                app,
                [self, summary = std::move(summary)]() {
                    if (self.isNull())
                        return;
                    self->applyStorageSummary(summary);
                },
                Qt::QueuedConnection);
        });
    }

    void SystemUsageMonitor::applyStorageSummary(const sysusage::StorageSummary& summary) {
        mStorageCollectionInFlight = false;
        mFilesystemsModel->updateFilesystems(summary.filesystems);

        if (summary.totalKiB != mDiskTotal) {
            mDiskTotal = summary.totalKiB;
            Q_EMIT diskTotalChanged();
        }
        if (summary.totalUsedKiB != mDiskUsed) {
            mDiskUsed = summary.totalUsedKiB;
            Q_EMIT diskUsedChanged();

            const double usedGiB = static_cast<double>(mDiskUsed) / 1048576.0;
            if (std::abs(usedGiB - mDiskUsedGiB) >= 0.001) {
                mDiskUsedGiB = usedGiB;
                Q_EMIT diskUsedGiBChanged();
            }
        }
        const double percent = mDiskTotal > 0 ? (static_cast<double>(mDiskUsed) * 100.0 / static_cast<double>(mDiskTotal)) : 0.0;
        if (std::abs(percent - mDiskPercent) >= 0.01) {
            mDiskPercent = percent;
            Q_EMIT diskPercentChanged();
        }
        if (summary.appsUsedKiB != mStorageAppsData) {
            mStorageAppsData = summary.appsUsedKiB;
            Q_EMIT storageAppsDataChanged();
        }
        if (summary.systemUsedKiB != mStorageSystem) {
            mStorageSystem = summary.systemUsedKiB;
            Q_EMIT storageSystemChanged();
        }
        if (summary.totalFreeKiB != mStorageFree) {
            mStorageFree = summary.totalFreeKiB;
            Q_EMIT storageFreeChanged();
        }
    }

} // namespace vast
