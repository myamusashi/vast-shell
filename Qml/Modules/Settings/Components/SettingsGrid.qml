import QtQuick
import QtQuick.Layouts

import qs.Core.Configs

GridLayout {
    property bool paired: true

    Layout.fillWidth: true
    columnSpacing: Appearance.spacing.normal
    columns: paired && width >= 640 * Math.max(1, Appearance.fonts.size.scale) ? 2 : 1
    rowSpacing: Appearance.spacing.small
    uniformCellWidths: true
}
