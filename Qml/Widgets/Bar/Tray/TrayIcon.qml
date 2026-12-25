pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.Core.Configs
import qs.Core.Utils
import qs.Services.Theme

IconImage {
    id: root

    readonly property int trayIconMode: {
        switch (Configs.generals.trayIconStyle) {
        case "harmonized":
            return 1;
        case "original":
            return 2;
        default:
            return 0;
        }
    }

    property color        accentColor: ColorsService.m3Colors.m3Primary
    property color        darkStop: ColorsService.isDarkMode ? ColorsService.m3Colors.m3SurfaceContainerLow : ColorsService.m3Colors.m3Primary
    property string       iconName: ""
    property bool         isHovered: false
    property color        lightStop: ColorsService.isDarkMode ? ColorsService.m3Colors.m3Primary : ColorsService.m3Colors.m3PrimaryContainer
    property color        monoColor: ColorsService.m3Colors.m3Primary
    property bool         preferSymbolic: true

    backer.cache: true
    layer.enabled: true
    layer.samplerName: "source"
    mipmap: true
    smooth: true
    source: IconUtils.trayIconSource(root.iconName, root.preferSymbolic)
    layer.effect: ShaderEffect {
        property color accentColor: root.accentColor
        property color darkStop: root.darkStop
        property real  isDark: ColorsService.isDarkMode ? 1.0 : 0.0
        property real  isHovered: root.isHovered ? 1.0 : 0.0
        property color lightStop: root.lightStop
        property int   mode: root.trayIconMode
        property color monoColor: root.monoColor
        property var   source

        fragmentShader: `${Paths.projectRoot}/Assets/shaders/trayIconColorizer.frag.qsb`
    }
}
