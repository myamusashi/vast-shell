pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

import qs.Core.Configs
import qs.Core.Utils
import qs.Services
import qs.Components.Base

import "Markdown"

Pages {
    id: root

    content: PageContent {}
    component PageContent: ScrollView {
        id: scroll

        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: ScrollBar.AsNeeded
        anchors.fill: parent
        anchors.topMargin: 20
        contentWidth: availableWidth

        ColumnLayout {
            id: pageContent

            spacing: Appearance.spacing.normal
            width: scroll.availableWidth

            Header {
                icon: "bedtime"
                title: qsTr("Moon")
                onClicked: root.isOpen = false
            }

            WrapperRectangle {
                color: Colours.m3Colors.m3SurfaceContainer
                implicitHeight: moonRow.implicitHeight + 20
                implicitWidth: parent.width
                margin: 10
                radius: Appearance.rounding.normal

                RowLayout {
                    id: moonRow

                    spacing: Appearance.spacing.normal

                    ColumnLayout {
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 0

                        StyledText {
                            Layout.fillWidth: true
                            color: Colours.m3Colors.m3OnSurface
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fonts.size.extraLarge
                            text: Weather.moonPhaseText(Weather.moonPhase)
                            wrapMode: Text.WordWrap
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            color: Colours.m3Colors.m3SurfaceContainerHigh
                            implicitHeight: illumination.implicitHeight + 15

                            StyledText {
                                id: illumination

                                color: Colours.m3Colors.m3OnSurface
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.normal
                                text: qsTr("Illumination: %1%").arg(Weather.moonIllumination)

                                anchors {
                                    left: parent.left
                                    leftMargin: Appearance.margin.normal
                                    right: parent.right
                                    rightMargin: Appearance.margin.normal
                                    verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            color: Colours.m3Colors.m3SurfaceContainerHigh
                            implicitHeight: moonRise.implicitHeight + 15

                            StyledText {
                                id: moonRise

                                color: Colours.m3Colors.m3OnSurface
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.normal
                                text: qsTr("Moonrise: %1").arg(Weather.moonRise)

                                anchors {
                                    left: parent.left
                                    leftMargin: Appearance.margin.normal
                                    right: parent.right
                                    rightMargin: Appearance.margin.normal
                                    verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            color: Colours.m3Colors.m3SurfaceContainerHigh
                            implicitHeight: moonSet.implicitHeight + 15

                            StyledText {
                                id: moonSet

                                color: Colours.m3Colors.m3OnSurface
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.fonts.size.normal
                                text: qsTr("Moonset: %1").arg(Weather.moonSet)

                                anchors {
                                    left: parent.left
                                    leftMargin: Appearance.margin.normal
                                    right: parent.right
                                    rightMargin: Appearance.margin.normal
                                    verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    Image {
                        readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1.0
                        readonly property int  imageSize: Math.max(72, Math.min(110, Math.round(moonRow.width * 0.34)))
                        readonly property var  moonPhaseMap: ({
                                "New Moon": "NewMoon",
                                "Waxing Crescent": "WaxingCrescentMoon",
                                "First Quarter": "FirstQuarterMoon",
                                "Waxing Gibbous": "WaxingGibbousMoon",
                                "Full Moon": "FullMoon",
                                "Waning Gibbous": "WaningGibbousMoon",
                                "Last Quarter": "LastQuarterMoon",
                                "Waning Crescent": "WaningCrescentMoon"
                            })

                        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                        Layout.minimumHeight: imageSize
                        Layout.minimumWidth: imageSize
                        Layout.preferredHeight: imageSize
                        Layout.preferredWidth: imageSize
                        asynchronous: true
                        cache: true
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        source: `${Paths.projectRoot}/Assets/weather_icon/${moonPhaseMap[Weather.moonPhase.trim()] ?? "FullMoon"}.svg`
                        sourceSize: Qt.size(Math.ceil(imageSize * dpr), Math.ceil(imageSize * dpr))
                    }
                }
            }

            StyledRect {
                color: Colours.m3Colors.m3Surface
                implicitHeight: moonDescription.contentHeight + 20
                implicitWidth: parent.width

                border {
                    color: Colours.m3Colors.m3OutlineVariant
                    width: 1
                }

                StyledText {
                    id: moonDescription

                    anchors {
                        fill: parent
                        margins: 10
                    }

                    color: Colours.m3Colors.m3OnSurface
                    font.pixelSize: Appearance.fonts.size.normal
                    text: DetailText.moon
                    textFormat: Text.MarkdownText
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
