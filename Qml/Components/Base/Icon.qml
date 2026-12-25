import QtQuick

import qs.Core.Utils

Text {
    id: root

    readonly property bool   isMaterialSymbols: root.type === Icon.Material && root.setId === "material"
    readonly property bool   pending: IconFonts.isPending(root.setId)
    readonly property string setId: root.type === Icon.Phosphor ? "phosphor" : IconFonts.type

    property real            appliedFill: -1
    property real            appliedGrade: -999
    property int             appliedOpticalSize: -1
    property int             appliedWeight: -1
    property real            fillAmount: filled ? 1.0 : 0.0
    property bool            filled: false
    property real            grade: 0
    property string          icon: ""
    property IconPair        themedIcon: null
    property int             type: Icon.Material
    property int             weight: 400

    function                 syncVariableAxes(): void {
        if (!isMaterialSymbols)
            return;
        const opticalSize   = Math.max(20, Math.min(48, Math.round(root.font.pixelSize)));
        const quantizedFill = Math.round(fillAmount * 100) / 100;
        if (quantizedFill === appliedFill && grade === appliedGrade && opticalSize === appliedOpticalSize && weight === appliedWeight)
            return;
        appliedFill        = quantizedFill;
        appliedGrade       = grade;
        appliedOpticalSize = opticalSize;
        appliedWeight      = weight;
        font.variableAxes  = {
            "FILL": quantizedFill,
            "GRAD": grade,
            "opsz": opticalSize,
            "wght": weight
        };
    }

    enum IconType {
        Material,
        Nerd,
        Weather,
        Phosphor
    }
    antialiasing: true
    color: "transparent"
    horizontalAlignment: Text.AlignHCenter
    renderType: Text.NativeRendering
    text: {
        if (root.pending)
            return "";
        if (root.type === Icon.Nerd || root.type === Icon.Weather)
            return root.icon;
        if (root.themedIcon !== null)
            return root.setId === "phosphor" ? root.themedIcon.phosphor : root.themedIcon.material;
        return IconMap.nameFor(root.icon, root.setId);
    }
    verticalAlignment: Text.AlignVCenter
    Behavior on fillAmount {
        EffectsAnim {
            speed: EffectsAnim.Fast
        }
    }
    Component.onCompleted: syncVariableAxes()
    onFillAmountChanged: syncVariableAxes()
    onFontChanged: syncVariableAxes()
    onGradeChanged: syncVariableAxes()
    onIsMaterialSymbolsChanged: syncVariableAxes()
    onWeightChanged: syncVariableAxes()

    font {
        family: root.type === Icon.Nerd ? Fonts.nerd : root.type === Icon.Weather ? "Weather Icons" : IconFonts.familyFor(root.setId)
        hintingPreference: Font.PreferFullHinting
    }
}
