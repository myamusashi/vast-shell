pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Services.UPower

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Widgets.Bar
import qs.Components.Feedback
import qs.Services.Hyprland
import qs.Services.Theme

import "../Components"
import "./Performance"

SettingsPageBase {
    id: root

    readonly property var    appCounts: {
        let graphicalCount = 0;
        let terminalCount  = 0;
        const entries      = DesktopEntries.applications.values;
        for (let index = 0; index < entries.length; index++) {
            if (entries[index].runInTerminal)
                terminalCount++;
            else
                graphicalCount++;
        }
        return {
            graphical: graphicalCount,
            terminal: terminalCount
        };
    }
    readonly property string batteryRemaining: FormatTimeUtils.formatBattery(UPower.displayDevice.timeToEmpty ?? 0)
    readonly property bool   isWiredNetwork: SystemUsageService.statusWiredInterface === "connected" && (Networking.wifiEnabled ?? false)
    readonly property real   maxCoreFrequencyMHz: {
        let peak    = 3000;
        const cores = SystemUsageService.cpuCores ?? [];
        for (let index = 0; index < cores.length; index++) {
            if (cores[index].freqMHz > peak)
                peak = cores[index].freqMHz;
        }
        return peak;
    }
    readonly property var    monitorEntries: {
        const list = [];
        for (const name in HyprlandService.monitorData) {
            const monitor = HyprlandService.monitorData[name];
            list.push({
                name: name,
                description: monitor.description ?? "",
                resolution: monitor.resolution ?? "",
                scale: monitor.scale ?? 1,
                refreshRate: monitor.refreshRate ?? 0,
                colorManagementPreset: monitor.colorManagementPreset ?? ""
            });
        }
        return list;
    }
    readonly property int    totalApps: appCounts.graphical + appCounts.terminal

    function                 formatStoragePercent(part: real, total: real): string {
        if (total <= 0)
            return "0%";
        return Math.round((part / total) * 100) + "%";
    }

    pageTitle: qsTr("System Monitor")
    Component.onCompleted: SystemUsageService.ensureGraphicsInfoLoaded()

    SettingsCard {
        title: qsTr("CPU & Thermals")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OnSurface
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: SystemUsageService.cpuName || qsTr("Processor")
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("%1 logical cores").arg((SystemUsageService.cpuCores ?? []).length)
                }
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Green
                label: qsTr("Load")
                valueText: SystemUsageService.cpuPerc + "%"
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Primary
                label: qsTr("CPU Temp")
                valueText: SystemUsageService.cpuTemp + "°C"
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Tertiary
                label: qsTr("GPU Temp")
                valueText: SystemUsageService.gpuTemp + "°C"
            }
        }

        CpuUsageGraph {
            Layout.fillWidth: true
            Layout.preferredHeight: 170

            ColumnLayout {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.margins: Appearance.margin.small
                anchors.top: parent.top
                z: 1

                StyledText {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.8)
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: "100%"
                }

                Item {
                    Layout.fillHeight: true
                }

                StyledText {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.8)
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: "50%"
                }

                Item {
                    Layout.fillHeight: true
                }

                StyledText {
                    color: Qt.alpha(ColorsService.m3Colors.m3OnSurfaceVariant, 0.8)
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.small
                    text: "0%"
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.normal
            columns: 3
            rowSpacing: Appearance.spacing.normal

            Repeater {
                model: SystemUsageService.cpuCores
                delegate: Rectangle {
                    id: coreDelegate

                    required property int freqMHz
                    required property int index

                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3SurfaceContainer
                    implicitHeight: coreColumn.implicitHeight + Appearance.margin.normal * 2
                    radius: Appearance.rounding.normal

                    ColumnLayout {
                        id: coreColumn

                        anchors.fill: parent
                        anchors.margins: Appearance.margin.normal
                        spacing: Appearance.spacing.small

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("Core %1").arg(coreDelegate.index)
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.family: Fonts.mono
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: `${coreDelegate.freqMHz} MHz`
                            }
                        }

                        UsageBar {
                            Layout.fillWidth: true
                            barHeight: 6
                            fillColor: ColorsService.m3Colors.m3Green
                            ratio: root.maxCoreFrequencyMHz > 0 ? coreDelegate.freqMHz / root.maxCoreFrequencyMHz : 0
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        id: memoryCard

        readonly property real freeGiB: Math.max(0, totalGiB - usedGiB)
        readonly property real totalGiB: SystemUsageService.memTotal / 1048576
        readonly property real usedGiB: SystemUsageService.memUsed / 1048576
        readonly property int  usedPercent: SystemUsageService.memTotal > 0 ? Math.round((SystemUsageService.memUsed / SystemUsageService.memTotal) * 100) : 0

        title: qsTr("Memory (RAM)")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.large

            CircularGauge {
                circleColor: ColorsService.m3Colors.m3Green
                implicitHeight: 96
                implicitWidth: 96
                text: value + "%"
                textSize: Appearance.fonts.size.medium
                value: memoryCard.usedPercent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("RAM Size")
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3Green
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.DemiBold
                        text: memoryCard.totalGiB.toFixed(2) + " GiB"
                    }
                }

                UsageBar {
                    Layout.fillWidth: true
                    barHeight: 14
                    fillColor: ColorsService.m3Colors.m3Green
                    ratio: SystemUsageService.memTotal > 0 ? SystemUsageService.memUsed / SystemUsageService.memTotal : 0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.large

                    LegendValue {
                        swatchColor: ColorsService.m3Colors.m3Green
                        label: qsTr("Used")
                        valueText: memoryCard.usedGiB.toFixed(2) + " GiB"
                    }

                    LegendValue {
                        swatchColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.25)
                        label: qsTr("Free")
                        valueText: memoryCard.freeGiB.toFixed(2) + " GiB"
                    }
                }
            }
        }
    }

    SettingsCard {
        id: storageCard

        readonly property real totalStorageKiB: SystemUsageService.storageFree + SystemUsageService.storageSystem + SystemUsageService.storageAppsData

        title: qsTr("Storage & Filesystems")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.large

            CircularGauge {
                circleColor: ColorsService.m3Colors.m3Primary
                implicitHeight: 96
                implicitWidth: 96
                text: value + "%"
                textSize: Appearance.fonts.size.medium
                value: Math.round(SystemUsageService.diskPercent)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.DemiBold
                        text: SystemUsageService.diskUsedGiB.toFixed(0) + qsTr(" GiB used")
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.normal
                        text: (SystemUsageService.diskTotal / 1048576).toFixed(0) + qsTr(" GiB total")
                    }
                }

                StorageSegmentedBar {
                    Layout.fillWidth: true
                    appsValue: SystemUsageService.storageAppsData
                    freeValue: SystemUsageService.storageFree
                    systemValue: SystemUsageService.storageSystem
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.normal

                    LegendValue {
                        Layout.fillWidth: true
                        swatchColor: ColorsService.m3Colors.m3Primary
                        label: qsTr("Root (%1)").arg(root.formatStoragePercent(SystemUsageService.storageAppsData, storageCard.totalStorageKiB))
                        valueText: SystemUsageService.formatKiB(SystemUsageService.storageAppsData)
                    }

                    LegendValue {
                        Layout.fillWidth: true
                        swatchColor: ColorsService.m3Colors.m3Tertiary
                        label: qsTr("Boot (%1)").arg(root.formatStoragePercent(SystemUsageService.storageSystem, storageCard.totalStorageKiB))
                        valueText: SystemUsageService.formatKiB(SystemUsageService.storageSystem)
                    }

                    LegendValue {
                        Layout.fillWidth: true
                        swatchColor: ColorsService.m3Colors.m3SurfaceContainerHighest
                        label: qsTr("Free (%1)").arg(root.formatStoragePercent(SystemUsageService.storageFree, storageCard.totalStorageKiB))
                        valueText: SystemUsageService.formatKiB(SystemUsageService.storageFree)
                    }
                }
            }
        }

        StyledText {
            Layout.topMargin: Appearance.spacing.small
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.DemiBold
            text: qsTr("Internal Storage")
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.normal
            columns: 2
            rowSpacing: Appearance.spacing.normal

            Repeater {
                model: SystemUsageService.filesystems
                delegate: Rectangle {
                    id: fsDelegate

                    required property string deviceName
                    required property string filesystemType
                    required property string formattedFree
                    required property string formattedTotal
                    required property string formattedUsed
                    required property string mountPoint
                    required property real   totalKiB
                    required property real   usedKiB

                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3SurfaceContainer
                    implicitHeight: fsColumn.implicitHeight + Appearance.margin.normal * 2
                    radius: Appearance.rounding.normal

                    ColumnLayout {
                        id: fsColumn

                        anchors.fill: parent
                        anchors.margins: Appearance.margin.normal
                        spacing: Appearance.spacing.small

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.spacing.small

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: fsDelegate.mountPoint || fsDelegate.deviceName
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.family: Fonts.mono
                                font.pixelSize: Appearance.fonts.size.small
                                text: fsDelegate.deviceName
                                visible: fsDelegate.deviceName !== "" && fsDelegate.mountPoint !== ""
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                color: ColorsService.m3Colors.m3SecondaryContainer
                                implicitHeight: fsTypeText.implicitHeight + 6
                                implicitWidth: fsTypeText.implicitWidth + 14
                                radius: Appearance.rounding.small
                                visible: fsDelegate.filesystemType !== ""

                                StyledText {
                                    id: fsTypeText

                                    anchors.centerIn: parent
                                    color: ColorsService.m3Colors.m3OnSecondaryContainer
                                    font.family: Fonts.mono
                                    font.pixelSize: Appearance.fonts.size.small
                                    text: fsDelegate.filesystemType
                                }
                            }
                        }

                        UsageBar {
                            Layout.fillWidth: true
                            barHeight: 10
                            fillColor: ColorsService.m3Colors.m3Primary
                            ratio: fsDelegate.totalKiB > 0 ? fsDelegate.usedKiB / fsDelegate.totalKiB : 0
                            visible: fsDelegate.usedKiB > 0 || fsDelegate.totalKiB > 0
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("Used: %1").arg(fsDelegate.formattedUsed)
                                visible: fsDelegate.formattedUsed !== ""
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("Free: %1 · Total: %2").arg(fsDelegate.formattedFree).arg(fsDelegate.formattedTotal)
                                visible: fsDelegate.formattedTotal !== ""
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Battery")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            BatteryWidget {
                heightBattery: 24
                showTooltip: false
                widthBattery: 44
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    spacing: Appearance.spacing.small

                    StyledText {
                        color: ColorsService.m3Colors.m3Green
                        font.pixelSize: Appearance.fonts.size.large
                        font.weight: Font.DemiBold
                        text: (UPower.displayDevice.percentage * 100).toFixed(0) + "%"
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurface
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        text: BatteryService.charging ? qsTr("Charging") : qsTr("Discharging")
                    }
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: qsTr("Remaining: %1").arg(root.batteryRemaining)
                }
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Green
                label: qsTr("Temp")
                valueText: SystemUsageService.batteryTemp + "°C"
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Primary
                label: qsTr("Health")
                valueText: BatteryService.overallBatteryHealth + "%"
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Secondary
                label: qsTr("Technology")
                valueText: SystemUsageService.batteryTechnologies || qsTr("Unknown")
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Tertiary
                label: qsTr("Voltage")
                valueText: UPower.displayDevice.energyCapacity + " V"
            }
        }

        UsageBar {
            Layout.fillWidth: true
            barHeight: 12
            fillColor: ColorsService.m3Colors.m3Green
            ratio: UPower.displayDevice.percentage
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.normal
            columns: 2
            rowSpacing: Appearance.spacing.normal

            Repeater {
                model: BatteryService.batteries
                delegate: Rectangle {
                    id: batteryDelegate

                    required property var  modelData

                    readonly property real capacityRatio: (modelData?.designCapacity ?? 0) > 0 ? (modelData.currentCapacity / modelData.designCapacity) : 0

                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3SurfaceContainer
                    implicitHeight: batteryUnitCol.implicitHeight + Appearance.margin.normal * 2
                    radius: Appearance.rounding.normal

                    ColumnLayout {
                        id: batteryUnitCol

                        anchors.fill: parent
                        anchors.margins: Appearance.margin.normal
                        spacing: Appearance.spacing.small

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurface
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: batteryDelegate.modelData?.name ?? qsTr("Battery")
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3Green
                                font.family: Fonts.mono
                                font.pixelSize: Appearance.fonts.size.normal
                                font.weight: Font.DemiBold
                                text: qsTr("Health: %1%").arg(batteryDelegate.modelData?.health ?? 0)
                            }
                        }

                        UsageBar {
                            Layout.fillWidth: true
                            barHeight: 8
                            fillColor: ColorsService.m3Colors.m3Green
                            ratio: batteryDelegate.capacityRatio
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("Current: %1").arg(BatteryService.formatCapacity(batteryDelegate.modelData?.currentCapacity ?? 0))
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                color: ColorsService.m3Colors.m3OnSurfaceVariant
                                font.pixelSize: Appearance.fonts.size.small
                                text: qsTr("Design: %1").arg(BatteryService.formatCapacity(batteryDelegate.modelData?.designCapacity ?? 0))
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Network")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            Icon {
                color: ColorsService.m3Colors.m3Green
                font.pixelSize: Appearance.fonts.size.extraLarge
                icon: root.isWiredNetwork ? "lan" : "network_wifi"
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.large
                    font.weight: Font.DemiBold
                    text: root.isWiredNetwork ? qsTr("Ethernet") : qsTr("Wi-Fi")
                }

                StyledText {
                    color: ColorsService.m3Colors.m3OnSurfaceVariant
                    font.pixelSize: Appearance.fonts.size.small
                    text: root.isWiredNetwork ? qsTr("Connected") : qsTr("Signal: -70 dBm")
                }
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Green
                label: qsTr("Download ↓")
                valueText: root.isWiredNetwork ? SystemUsageService.formatSpeedMiBps(SystemUsageService.wiredDownloadSpeed) : SystemUsageService.formatSpeedMiBps(SystemUsageService.wirelessDownloadSpeed)
            }

            MetricBadge {
                accentColor: ColorsService.m3Colors.m3Primary
                label: qsTr("Upload ↑")
                valueText: root.isWiredNetwork ? SystemUsageService.formatSpeedMiBps(SystemUsageService.wiredUploadSpeed) : SystemUsageService.formatSpeedMiBps(SystemUsageService.wirelessUploadSpeed)
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.large
            columns: 2
            rowSpacing: Appearance.spacing.small

            InfoPair {
                label: qsTr("Status")
                valueText: root.isWiredNetwork ? qsTr("Connected") : qsTr("Disconnected")
            }

            InfoPair {
                label: qsTr("Link speed")
                valueText: (root.isWiredNetwork ? SystemUsageService.wiredLinkSpeed : SystemUsageService.wirelessLinkSpeed) + " Mbps"
            }

            InfoPair {
                label: qsTr("Signal strength")
                valueText: root.isWiredNetwork ? "0 dBm" : "-70 dBm"
            }

            InfoPair {
                label: qsTr("Total wireless download")
                valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessDownloadUsage)
            }

            InfoPair {
                label: qsTr("Total wireless upload")
                valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWirelessUploadUsage)
            }

            InfoPair {
                label: qsTr("Total wired download")
                valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWiredDownloadUsage)
            }

            InfoPair {
                label: qsTr("Total wired upload")
                valueText: SystemUsageService.formatUsageMiB(SystemUsageService.totalWiredUploadUsage)
            }
        }
    }

    SettingsCard {
        title: qsTr("Display & Graphics")

        InfoPair {
            label: qsTr("GPU")
            valueText: SystemUsageService.gpuName || qsTr("N/A")
        }

        GridLayout {
            Layout.fillWidth: true
            columnSpacing: Appearance.spacing.large
            columns: 2
            rowSpacing: Appearance.spacing.small

            InfoPair {
                label: qsTr("Vulkan")
                valueText: SystemUsageService.vulkanAvailable ? SystemUsageService.vulkanVersion : qsTr("Not available")
            }

            InfoPair {
                label: qsTr("OpenGL")
                valueText: SystemUsageService.openglAvailable ? SystemUsageService.openglVersion : qsTr("Not available")
            }

            InfoPair {
                label: qsTr("VA-API Driver")
                valueText: SystemUsageService.vaApiDriver || qsTr("N/A")
            }

            InfoPair {
                label: qsTr("OpenGL Vendor")
                valueText: SystemUsageService.openglVendor || qsTr("N/A")
            }
        }

        InfoPair {
            label: qsTr("OpenGL Renderer")
            valueText: SystemUsageService.openglRenderer || qsTr("N/A")
        }

        StyledText {
            Layout.topMargin: Appearance.spacing.small
            color: ColorsService.m3Colors.m3OnSurface
            font.pixelSize: Appearance.fonts.size.large
            font.weight: Font.DemiBold
            text: qsTr("Connected Monitors")
        }

        Repeater {
            model: root.monitorEntries
            delegate: Rectangle {
                id: monitorDelegate

                required property var modelData

                Layout.fillWidth: true
                color: ColorsService.m3Colors.m3SurfaceContainer
                implicitHeight: monitorCol.implicitHeight + Appearance.margin.normal * 2
                radius: Appearance.rounding.normal

                ColumnLayout {
                    id: monitorCol

                    anchors.fill: parent
                    anchors.margins: Appearance.margin.normal
                    spacing: Appearance.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        color: ColorsService.m3Colors.m3Green
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.fonts.size.normal
                        font.weight: Font.DemiBold
                        text: monitorDelegate.modelData.description || monitorDelegate.modelData.name
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columnSpacing: Appearance.spacing.large
                        columns: 2
                        rowSpacing: Appearance.spacing.small * 0.5

                        InfoPair {
                            label: qsTr("Resolution")
                            valueText: monitorDelegate.modelData.resolution
                        }

                        InfoPair {
                            label: qsTr("Refresh Rate")
                            valueText: monitorDelegate.modelData.refreshRate + " Hz"
                        }

                        InfoPair {
                            label: qsTr("Scale")
                            valueText: String(monitorDelegate.modelData.scale)
                        }

                        InfoPair {
                            label: qsTr("Color Management")
                            valueText: monitorDelegate.modelData.colorManagementPreset || qsTr("N/A")
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        title: qsTr("Installed Applications")

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.large

            Item {
                Layout.preferredHeight: 160
                Layout.preferredWidth: 160

                ShaderEffect {
                    property color    activeColor: ColorsService.m3Colors.m3Green
                    property real     maxSweepDeg: 360
                    property real     progress: root.totalApps > 0 ? root.appCounts.graphical / root.totalApps : 0
                    property real     radius: Math.max(0, Math.min(width, height) / 2 - 20)
                    property vector2d resolution: Qt.vector2d(width, height)
                    property real     startAngleDeg: -90
                    property real     strokeWidth: 28
                    property color    trackColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.45)

                    anchors.fill: parent
                    blending: true
                    fragmentShader: Paths.projectRoot + "/Assets/shaders/arcGauge.frag.qsb"
                }

                StyledText {
                    anchors.centerIn: parent
                    color: ColorsService.m3Colors.m3OnSurface
                    font.family: Fonts.mono
                    font.pixelSize: Appearance.fonts.size.extraLarge
                    font.weight: Font.DemiBold
                    text: String(root.totalApps)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        color: ColorsService.m3Colors.m3OnSurfaceVariant
                        font.pixelSize: Appearance.fonts.size.normal
                        text: qsTr("Total Installed")
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    StyledText {
                        color: ColorsService.m3Colors.m3Green
                        font.family: Fonts.mono
                        font.pixelSize: Appearance.fonts.size.extraLarge
                        font.weight: Font.DemiBold
                        text: String(root.totalApps)
                    }
                }

                UsageBar {
                    Layout.fillWidth: true
                    barHeight: 12
                    fillColor: ColorsService.m3Colors.m3Green
                    ratio: root.totalApps > 0 ? root.appCounts.graphical / root.totalApps : 0
                }

                LegendValue {
                    swatchColor: ColorsService.m3Colors.m3Green
                    label: qsTr("Graphical User Interfaces")
                    valueText: qsTr("%1 apps").arg(root.appCounts.graphical)
                }

                LegendValue {
                    swatchColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.45)
                    label: qsTr("Terminal User Interfaces")
                    valueText: qsTr("%1 apps").arg(root.appCounts.terminal)
                }
            }
        }
    }
}
