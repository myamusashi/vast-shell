pragma ComponentBehavior: Bound

import QtQuick

import qs.Components.Base
import qs.Core.Configs
import qs.Services.Theme
import qs.Services.Weather

Item {
    id: root

    required property real value

    property var           bounds: AqiScale.usaBounds
    property real          maxValue: 500

    implicitHeight: 5

    StyledRect {
        implicitHeight: 5
        implicitWidth: parent.width
        radius: Appearance.rounding.small
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop {
                color: ColorsService.m3Colors.m3Green
                position: 0.0
            }

            GradientStop {
                color: ColorsService.m3Colors.m3Yellow
                position: 0.2
            }

            GradientStop {
                color: ColorsService.m3Colors.m3Orange
                position: 0.4
            }

            GradientStop {
                color: ColorsService.m3Colors.m3Red
                position: 0.6
            }

            GradientStop {
                color: ColorsService.m3Colors.m3Purple
                position: 0.8
            }

            GradientStop {
                color: ColorsService.m3Colors.m3Maroon
                position: 1.0
            }
        }
    }

    StyledRect {
        border.color: ColorsService.m3Colors.m3OnSurface
        border.width: 2
        color: ColorsService.m3Colors.m3Surface
        implicitHeight: 14
        implicitWidth: 14
        radius: 7
        x: {
            const position = AqiScale.fraction(root.value, root.bounds, root.maxValue);
            return Math.round(Math.min(Math.max(0, position * parent.width - width / 2), parent.width - width));
        }
        y: Math.round(parent.height / 2 - height / 2)
        Behavior on x {
            NAnim {}
        }
    }
}
