pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

import qs.Components.Base
import qs.Core.Configs
import qs.Core.States
import qs.Core.Utils
import qs.Services
import qs.Services.Theme

LazyLoader {
    id: root

    activeAsync: PinentryService.hasPendingPrompt
    component: PanelWindow {
        id: promptWindow

        property real remainingFraction: 1.0

        function      focusActiveControl(): void {
            if (PinentryService.promptMode === "pin")
                pinBody.focusPrimaryInput();
            else
                tabNavigator.firstFocus();
        }

        function      restartCountdown(): void {
            countdownAnimation.stop();
            promptWindow.remainingFraction = 1.0;
            if (PinentryService.timeoutMilliseconds <= 0)
                return;
            countdownAnimation.duration = Math.max(1000, PinentryService.timeoutMilliseconds);
            countdownAnimation.start();
        }

        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: LayerNamespaces.pinentryPrompt
        exclusionMode: ExclusionMode.Ignore
        screen: FocusedMonitorState.hasPrimaryMonitor ? FocusedMonitorState.targetScreen : null
        BackgroundEffect.blurRegion: Region {
            item: dialogCard
            radius: dialogCard.radius
        }
        HyprlandWindow.visibleMask: Region {
            item: promptWindow.contentItem
        }
        color: Qt.alpha(ColorsService.m3Colors.m3Background, 0.35)
        Component.onCompleted: {
            promptWindow.restartCountdown();
            // Defer initial focus one tick until the layer-shell surface receives exclusive keyboard focus.
            Qt.callLater(() => promptWindow.focusActiveControl());
        }
        Component.onDestruction: {
            pinBody.clearFields();
            if (PinentryService.hasPendingPrompt)
                PinentryService.cancel();
        }

        anchors {
            bottom: true
            left: true
            right: true
            top: true
        }

        NumberAnimation {
            id: countdownAnimation

            from: 1.0
            property: "remainingFraction"
            target: promptWindow
            to: 0.0
        }

        Connections {

            function onActivityRevisionChanged(): void {
                promptWindow.restartCountdown();
            }

            function onRequestIdentifierChanged(): void {
                pinBody.clearFields();
                if (!PinentryService.hasPendingPrompt)
                    return;
                promptWindow.restartCountdown();
                // Defer focus until the new prompt layout settles.
                Qt.callLater(() => promptWindow.focusActiveControl());
            }

            target: PinentryService
        }

        RippleMouseArea {
            anchors.fill: parent
            propagateComposedEvents: false
            onClicked: {
                pinBody.clearFields();
                PinentryService.cancel();
            }
        }

        StyledRect {
            id: dialogCard

            readonly property int maximumCardHeight: Math.max(180, Math.floor(promptWindow.height - 48))
            readonly property int maximumCardWidth: Math.max(320, Math.floor(promptWindow.width - 48))

            border.color: ColorsService.m3Colors.m3Outline
            border.width: 1
            clip: true
            color: ColorsService.overlayColor(ColorsService.m3Colors.m3SurfaceTint, ColorsService.m3Colors.m3SurfaceContainerHigh, Configs.generals.alpha)
            implicitHeight: Math.min(maximumCardHeight, Math.ceil(cardContent.implicitHeight + Appearance.padding.larger * 2 + 8))
            implicitWidth: Math.min(maximumCardWidth, 440)
            radius: Appearance.rounding.large
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            Behavior on implicitHeight {
                NAnim {
                    duration: Appearance.animations.durations.small
                }
            }
            Keys.onEscapePressed: event => {
                pinBody.clearFields();
                PinentryService.cancel();
                event.accepted = true;
            }
            Keys.onReturnPressed: event => {
                if (PinentryService.promptMode === "confirm" || PinentryService.promptMode === "message") {
                    PinentryService.confirmPrimary();
                    event.accepted = true;
                }
            }

            TabNavigator {
                id: tabNavigator

                scope: cardContent
            }

            ColumnLayout {
                id: cardContent

                spacing: Appearance.spacing.normal
                Keys.onBacktabPressed: tabNavigator.previous()
                Keys.onTabPressed: tabNavigator.next()

                anchors {
                    left: parent.left
                    leftMargin: Appearance.padding.larger
                    right: parent.right
                    rightMargin: Appearance.padding.larger
                    top: parent.top
                    topMargin: Appearance.padding.larger
                }

                Header {
                    Layout.fillWidth: true
                }

                StyledRect {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3SurfaceContainerHighest
                    implicitHeight: 4
                    radius: Appearance.rounding.full
                    visible: PinentryService.timeoutMilliseconds > 0

                    StyledRect {

                        anchors {
                            bottom: parent.bottom
                            left: parent.left
                            top: parent.top
                        }

                        color: promptWindow.remainingFraction < 0.25 ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3Primary
                        radius: Appearance.rounding.full
                        width: Math.max(0, Math.round(parent.width * promptWindow.remainingFraction))
                    }
                }

                StyledRect {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3OutlineVariant
                    implicitHeight: 1
                }

                PinBody {
                    id: pinBody

                    Layout.fillWidth: true
                    visible: PinentryService.promptMode === "pin"
                    onCancelRequested: {
                        pinBody.clearFields();
                        PinentryService.cancel();
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    color: ColorsService.m3Colors.m3Error
                    font.pixelSize: Appearance.fonts.size.small
                    font.weight: Font.Medium
                    maximumLineCount: 4
                    text: PinentryService.displayedErrorText
                    textFormat: Text.PlainText
                    visible: PinentryService.promptMode !== "pin" && PinentryService.displayedErrorText !== ""
                    wrapMode: Text.Wrap
                }

                Footer {
                    Layout.fillWidth: true
                    onAlternateClicked: PinentryService.confirmAlternate()
                    onCancelClicked: {
                        pinBody.clearFields();
                        PinentryService.cancel();
                    }
                    onConfirmClicked: {
                        if (PinentryService.promptMode === "pin")
                            pinBody.submit();
                        else
                            PinentryService.confirmPrimary();
                    }
                }
            }
        }
    }
}
