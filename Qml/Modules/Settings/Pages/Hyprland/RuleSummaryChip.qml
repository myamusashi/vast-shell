pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Button
import qs.Services.Theme

Chip {
    id: root

    property color backgroundColor: ColorsService.m3Colors.m3SurfaceContainerHighest
    property color borderColor: "transparent"
    property color contentColor: ColorsService.m3Colors.m3OnSurfaceVariant

    compact: true
    customBackgroundColor: backgroundColor
    customBorderColor: borderColor
    customContentColor: contentColor
    interactive: false
    maximumWidth: 260
    pill: true
}
