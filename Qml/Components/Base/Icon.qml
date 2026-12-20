import QtQuick

import qs.Core.Utils

Text {
    id: root

    readonly property bool   pending: IconFonts.isPending(root.setId)
    readonly property string setId: root.type === Icon.Phosphor ? "phosphor" : IconFonts.type

    property string          icon: ""
    property IconPair        themedIcon: null
    property int             type: Icon.Material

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

    font {
        family: root.type === Icon.Nerd ? Fonts.nerd : root.type === Icon.Weather ? "Weather Icons" : IconFonts.familyFor(root.setId)
        hintingPreference: Font.PreferFullHinting
        variableAxes: ({
                "opsz": 24,
                "wght": 400
            })
    }
}
