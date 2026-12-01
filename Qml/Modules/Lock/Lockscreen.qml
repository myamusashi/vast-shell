pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.Core.Configs
import qs.Core.States

Scope {
    id: root

    property int   activeSurfaceCount: 0
    property int   completedUnlockSurfaces: 0
    property alias lock: sessionLock
    property bool  unlockInProgress: false

    function       finishUnlock(): void {
        unlockFallbackTimer.stop();
        unlockCommitTimer.stop();
        sessionLock.locked            = false;
        GlobalStates.isLockscreenOpen = false;
        root.unlockInProgress         = false;
        root.completedUnlockSurfaces  = 0;
        pamAuth.isUnlock              = false;
        pamAuth.currentText           = "";
    }

    function       markSurfaceFadedOut(): void {
        if (!root.unlockInProgress)
            return;
        root.completedUnlockSurfaces += 1;
        if (root.completedUnlockSurfaces >= root.activeSurfaceCount)
            unlockCommitTimer.restart();
    }

    WlSessionLock {
        id: sessionLock

        signal unlock

        onUnlock: {
            if (!sessionLock.locked || root.unlockInProgress)
                return;
            root.unlockInProgress        = true;
            root.completedUnlockSurfaces = 0;
            if (root.activeSurfaceCount <= 0) {
                root.finishUnlock();
                return;
            }
            unlockFallbackTimer.restart();
        }

        Surface {
            id: surface

            lock: sessionLock
            pam: pamAuth
            Component.onCompleted: root.activeSurfaceCount += 1
            Component.onDestruction: root.activeSurfaceCount = Math.max(0, root.activeSurfaceCount - 1)
            onFadeOutCompleted: root.markSurfaceFadedOut()
        }
    }

    Pam {
        id: pamAuth

        lock: sessionLock
    }

    // Wait one frame after every monitor reaches opacity 0 so the compositor
    // presents the fully transparent frame before the lock surface is destroyed.
    Timer {
        id: unlockCommitTimer

        interval: 16
        onTriggered: root.finishUnlock()
    }

    // Safety fallback if a monitor disconnects or fails to report fade completion.
    Timer {
        id: unlockFallbackTimer

        interval: Appearance.animations.durations.emphasized + Appearance.animations.durations.emphasizedAccel * 2 + 1200
        onTriggered: root.finishUnlock()
    }

    IpcHandler {

        function isLocked(): bool {
            return sessionLock.locked;
        }

        function lock(): void {
            unlockFallbackTimer.stop();
            unlockCommitTimer.stop();
            root.unlockInProgress         = false;
            root.completedUnlockSurfaces  = 0;
            sessionLock.locked            = true;
            GlobalStates.isLockscreenOpen = true;
        }

        function unlock(): void {
            sessionLock.unlock();
        }

        target: "lock"
    }
}
