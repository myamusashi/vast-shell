import QtQuick
import Quickshell.Io

JsonObject {
    id: root
    property AnimationsComponent animations: AnimationsComponent {}
    property FontsComponent      fonts: FontsComponent {}
    property IconsComponent      icons: IconsComponent {}
    property MarginComponent     margin: MarginComponent {}
    property PaddingComponent    padding: PaddingComponent {}
    property RoundingComponent   rounding: RoundingComponent {}
    property SpacingComponent    spacing: SpacingComponent {}

    component AnimationCurvesComponent: JsonObject {
        readonly property list<real> emphasized: [0.05, 0, 0.13, 0.06, 0.16, 0.4, 0.20833, 0.82, 0.25, 1, 1, 1]
        readonly property list<real> emphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
        readonly property list<real> emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property list<real> expressiveDefaultEffects: [0.34, 0.8, 0.34, 1, 1, 1]
        readonly property list<real> expressiveDefaultSpatial: [0.38, 1.21, 0.22, 1, 1, 1]
        readonly property list<real> expressiveEffects: [0.34, 0.8, 0.34, 1, 1, 1]
        readonly property list<real> expressiveFastEffects: [0.31, 0.94, 0.34, 1, 1, 1]
        readonly property list<real> expressiveFastSpatial: [0.42, 1.67, 0.21, 0.9, 1, 1]
        readonly property list<real> expressiveSlowEffects: [0.34, 0.88, 0.34, 1, 1, 1]
        readonly property list<real> expressiveSlowSpatial: [0.39, 1.29, 0.35, 0.98, 1, 1]
        readonly property list<real> standard: [0.2, 0, 0, 1, 1, 1]
        readonly property list<real> standardAccel: [0.3, 0, 1, 1, 1, 1]
        readonly property list<real> standardDecel: [0, 0, 0, 1, 1, 1]
        readonly property list<real> standardDefaultSpatial: [0.27, 1.06, 0.18, 1, 1, 1]
        readonly property list<real> standardFastSpatial: [0.27, 1.06, 0.18, 1, 1, 1]
        readonly property list<real> standardSlowSpatial: [0.27, 1.06, 0.18, 1, 1, 1]
    }
    component AnimationDurationsComponent: JsonObject {
        readonly property int emphasized: 500 * scale
        readonly property int emphasizedAccel: 200 * scale
        readonly property int emphasizedDecel: 400 * scale
        readonly property int expressiveDefaultEffects: 200 * scale
        readonly property int expressiveDefaultSpatial: 500 * scale
        readonly property int expressiveEffects: 200 * scale
        readonly property int expressiveFastEffects: 150 * scale
        readonly property int expressiveFastSpatial: 350 * scale
        readonly property int expressiveSlowEffects: 300 * scale
        readonly property int expressiveSlowSpatial: 650 * scale
        readonly property int extraLarge: 1000 * scale
        readonly property int large: 600 * scale
        readonly property int normal: 300 * scale
        readonly property int small: 200 * scale
        readonly property int standardDefaultSpatial: 350 * scale
        readonly property int standardFastSpatial: 250 * scale
        readonly property int standardSlowSpatial: 500 * scale

        property int          scale: 1
    }
    component AnimationSpringsComponent: JsonObject {
        readonly property real expressiveDefaultEffectsDamping: 1.0
        readonly property real expressiveDefaultEffectsStiffness: 1600
        readonly property real expressiveDefaultSpatialDamping: 0.8
        readonly property real expressiveDefaultSpatialStiffness: 380
        readonly property real expressiveFastEffectsDamping: 1.0
        readonly property real expressiveFastEffectsStiffness: 3800
        readonly property real expressiveFastSpatialDamping: 0.6
        readonly property real expressiveFastSpatialStiffness: 800
        readonly property real expressiveSlowEffectsDamping: 1.0
        readonly property real expressiveSlowEffectsStiffness: 800
        readonly property real expressiveSlowSpatialDamping: 0.8
        readonly property real expressiveSlowSpatialStiffness: 200
        readonly property real standardDefaultSpatialDamping: 0.9
        readonly property real standardDefaultSpatialStiffness: 700
        readonly property real standardFastSpatialDamping: 0.9
        readonly property real standardFastSpatialStiffness: 1400
        readonly property real standardSlowSpatialDamping: 0.9
        readonly property real standardSlowSpatialStiffness: 300
    }
    component AnimationsComponent: JsonObject {
        property AnimationCurvesComponent    curves: AnimationCurvesComponent {}
        property AnimationDurationsComponent durations: AnimationDurationsComponent {}
        property string                      scheme: "expressive"
        property AnimationSpringsComponent   springs: AnimationSpringsComponent {}
    }
    component FontFamily: JsonObject {
        property string material: "Material Symbols Rounded"
        property string mono: "monospace"
        property string nerd: ""
        property string sans: "sans-serif"
    }
    component FontSize: JsonObject {
        readonly property real extraLarge: 30 * scale
        readonly property real large: 16 * scale
        readonly property real larger: 18 * scale
        readonly property real medium: 13 * scale
        readonly property real normal: 14 * scale
        readonly property real small: 12 * scale

        property real          scale: 1.0
    }
    component FontsComponent: JsonObject {
        property FontFamily family: FontFamily {}
        property FontSize   size: FontSize {}
    }
    component IconsComponent: JsonObject {
        property string materialFontPath: ""
        property string phosphorFontPath: ""
        property string type: "material"
    }
    component MarginComponent: JsonObject {
        property int large: 15
        property int larger: 12
        property int normal: 10
        property int small: 5
        property int smaller: 7
    }
    component PaddingComponent: JsonObject {
        property int large: 15
        property int larger: 12
        property int normal: 10
        property int small: 5
        property int smaller: 7
    }
    component RoundingComponent: JsonObject {
        readonly property int extraExtraLarge: 48
        readonly property int extraLarge: 28
        readonly property int extraLargeIncreased: 32
        readonly property int extraSmall: 4
        readonly property int largeIncreased: 20
        readonly property int largeToken: 16
        readonly property int medium: 12
        readonly property int none: 0
        readonly property int smallToken: 8

        property int          full: 1000
        property int          large: 25
        property int          normal: 17
        property int          small: 12
    }
    component SpacingComponent: JsonObject {
        property int large: 20
        property int larger: 15
        property int normal: 12
        property int small: 7
        property int smaller: 10
    }
}
