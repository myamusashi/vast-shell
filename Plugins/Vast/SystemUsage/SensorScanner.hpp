#pragma once

#include <qlist.h>
#include <qstring.h>
#include <qtypes.h>

#include <optional>

namespace vast {

    struct SBatteryHealthInfo {
        QString name;
        qint64  designCapacity{0};
        qint64  currentCapacity{0};
        double  healthPercent{0.0};
    };

    struct SBatteryHealthSummary {
        QList<SBatteryHealthInfo> batteries;
        qint64                    totalDesignCapacity{0};
        qint64                    totalCurrentCapacity{0};
        double                    overallHealthPercent{0.0};
    };

    struct SensorCoreInfo {
        int     coreId{0};
        QString frequencyPath;
    };

    class SensorScanner {
      public:
        explicit SensorScanner(QString sysRoot = QStringLiteral("/sys"));

        void                                       scan();

        [[nodiscard]] std::optional<double>        readCpuTemperature() const;
        [[nodiscard]] std::optional<double>        readGpuTemperature() const;
        [[nodiscard]] std::optional<double>        readBatteryTemperature() const;
        [[nodiscard]] QString                      readBatteryTechnology() const;
        [[nodiscard]] SBatteryHealthSummary        readBatteryHealth() const;

        [[nodiscard]] const QList<SensorCoreInfo>& coreFrequencyPaths() const noexcept {
            return mCoreFrequencyPaths;
        }

      private:
        struct TemperatureSource {
            QString path;
            double  divisor{1000.0};
        };

        QString               mSysRoot;
        TemperatureSource     mCpuTemperatureSource;
        TemperatureSource     mGpuTemperatureSource;
        TemperatureSource     mBatteryTemperatureSource;
        QString               mBatteryTechPath;
        QList<SensorCoreInfo> mCoreFrequencyPaths;

        void                  scanHwmonSensors();
        void                  scanBatterySensors();
        void                  scanCpuFreqPaths();
    };

} // namespace vast
