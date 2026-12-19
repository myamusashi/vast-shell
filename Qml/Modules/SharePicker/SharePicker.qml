pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.Services.Capture

Scope {
    id: root

    SharePickerDialog {
        active: SharePickerService.dialogActive
    }

    SharePickerRegionOverlay {
        active: SharePickerService.regionOverlayActive
        onCancelled: SharePickerService.cancelRegionSelection()
        onRegionSelected: (outputName, regionX, regionY, regionWidth, regionHeight) => SharePickerService.confirmRegion(outputName, regionX, regionY, regionWidth, regionHeight)
    }
}
