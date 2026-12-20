pragma ComponentBehavior: Bound

import QtQuick

import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

Rectangle {
    id: graph

    readonly property int maxPoints: 30

    property var          samples: []

    function              packVec4(startIndex: int): vector4d {
        const list = graph.samples;
        const v0   = startIndex < list.length ? list[startIndex] : 0;
        const v1   = startIndex + 1 < list.length ? list[startIndex + 1] : v0;
        const v2   = startIndex + 2 < list.length ? list[startIndex + 2] : v1;
        const v3   = startIndex + 3 < list.length ? list[startIndex + 3] : v2;
        return Qt.vector4d(v0, v1, v2, v3);
    }

    function              pushValue(): void {
        const next = graph.samples.slice();
        next.push(Math.max(0, Math.min(1, SystemUsageService.cpuPerc / 100.0)));
        if (next.length > maxPoints)
            next.shift();
        graph.samples = next;
        if (graph.visible && GlobalStates.isSystemMonitorOpen)
            syncUniforms();
    }

    function              syncUniforms(): void {
        const count = graph.samples.length;
        if (count < 2)
            return;
        graphShader.pointCount = count;
        graphShader.p0         = packVec4(0);
        graphShader.p1         = packVec4(4);
        graphShader.p2         = packVec4(8);
        graphShader.p3         = packVec4(12);
        graphShader.p4         = packVec4(16);
        graphShader.p5         = packVec4(20);
        graphShader.p6         = packVec4(24);
        graphShader.p7         = packVec4(28);
    }

    border.color: ColorsService.m3Colors.m3OutlineVariant
    border.width: 1
    color: ColorsService.m3Colors.m3SurfaceContainer
    radius: Appearance.rounding.small
    Component.onCompleted: {
        const initial = Math.max(0, Math.min(1, SystemUsageService.cpuPerc / 100.0));
        graph.samples = [initial, initial];
        syncUniforms();
    }
    onVisibleChanged: {
        if (visible)
            syncUniforms();
    }

    Connections {

        function onCpuPercChanged(): void {
            graph.pushValue();
        }

        target: SystemUsageService
    }

    Connections {

        function onIsSystemMonitorOpenChanged(): void {
            if (GlobalStates.isSystemMonitorOpen && graph.visible)
                graph.syncUniforms();
        }

        target: GlobalStates
    }

    ShaderEffect {
        id: graphShader

        property color    fillColor: Qt.alpha(ColorsService.m3Colors.m3Green, 0.22)
        property color    gridColor: Qt.alpha(ColorsService.m3Colors.m3OutlineVariant, 0.35)
        property real     gridLines: 4
        property color    lineColor: ColorsService.m3Colors.m3Green
        property real     lineWidth: 2.2
        property vector4d p0: Qt.vector4d(0, 0, 0, 0)
        property vector4d p1: Qt.vector4d(0, 0, 0, 0)
        property vector4d p2: Qt.vector4d(0, 0, 0, 0)
        property vector4d p3: Qt.vector4d(0, 0, 0, 0)
        property vector4d p4: Qt.vector4d(0, 0, 0, 0)
        property vector4d p5: Qt.vector4d(0, 0, 0, 0)
        property vector4d p6: Qt.vector4d(0, 0, 0, 0)
        property vector4d p7: Qt.vector4d(0, 0, 0, 0)
        property real     pointCount: 2
        property vector2d resolution: Qt.vector2d(width, height)

        anchors.fill: parent
        anchors.margins: 1
        blending: true
        fragmentShader: Paths.projectRoot + "/Assets/shaders/cpuGraph.frag.qsb"
    }
}
