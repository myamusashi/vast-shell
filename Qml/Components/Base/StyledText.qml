import QtQuick

import qs.Core.Utils

Text {
    id: root

    property real appliedGrade: -999
    property real appliedOpticalSize: -1
    property real grade: 0

    function      syncVariableAxes(): void {
        const opticalSize = Math.max(8, Math.round(root.font.pixelSize));
        if (opticalSize === appliedOpticalSize && grade === appliedGrade)
            return;
        appliedOpticalSize = opticalSize;
        appliedGrade       = grade;
        font.variableAxes  = {
            "opsz": opticalSize,
            "GRAD": grade
        };
    }

    antialiasing: true
    color: "transparent"
    elide: Text.ElideRight
    renderType: Text.NativeRendering
    smooth: true
    verticalAlignment: Text.AlignVCenter
    Component.onCompleted: syncVariableAxes()
    onFontChanged: syncVariableAxes()
    onGradeChanged: syncVariableAxes()

    font {
        family: Fonts.sans
        hintingPreference: Font.PreferFullHinting
        letterSpacing: 0
    }
}
