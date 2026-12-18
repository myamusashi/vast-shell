import QtQuick
import QtQuick.Layouts

import qs.Components.Base
import qs.Core.Configs
import qs.Services
import qs.Components.Input
import qs.Services.Theme

ColumnLayout {
    id: root

    readonly property bool   authenticationFailed: PolkitAgentService.agent?.flow?.failed ?? false // qmllint disable
    readonly property bool   responseVisible: PolkitAgentService.agent?.flow?.responseVisible ?? false // qmllint disable
    readonly property bool   supplementaryIsError: PolkitAgentService.agent?.flow?.supplementaryIsError ?? false // qmllint disable

    property alias           passwordInput: passwordField

    // AuthFlow state; null-safe because the flow only exists during an active request.
    readonly property string supplementaryMessage: PolkitAgentService.agent?.flow?.supplementaryMessage ?? "" // qmllint disable

    function                 cancel() {
        passwordField.text = "";
        PolkitAgentService.cancel();
    }

    function                 submit() {
        const response     = passwordField.text;

        passwordField.text = "";
        if (response.length > 0)
            PolkitAgentService.submit(response);
    }

    spacing: Appearance.spacing.small

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.medium
        font.weight: Font.Medium
        maximumLineCount: 3
        text: PolkitAgentService.agent?.flow?.inputPrompt ?? "" // qmllint disable
        visible: text !== ""
        wrapMode: Text.Wrap
    }

    StyledTextInput {
        id: passwordField

        Layout.fillWidth: true
        Layout.preferredHeight: 44
        passwordMode: !root.responseVisible
        placeholderText: qsTr("Enter password")
        onAccepted: root.submit()
        onKeyPressed: event => {
            if (event.key === Qt.Key_Escape && !event.accepted)
                root.cancel();
        }
    }

    StyledText {
        Layout.fillWidth: true
        color: root.supplementaryIsError ? ColorsService.m3Colors.m3Error : ColorsService.m3Colors.m3OnSurfaceVariant
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.Medium
        maximumLineCount: 3
        text: root.supplementaryMessage
        visible: text !== ""
        wrapMode: Text.Wrap
    }

    StyledText {
        Layout.fillWidth: true
        color: ColorsService.m3Colors.m3Error
        elide: Text.ElideRight
        font.pixelSize: Appearance.fonts.size.small
        font.weight: Font.Medium
        maximumLineCount: 3
        text: qsTr("Authentication failed. Please try again.")
        visible: root.authenticationFailed && root.supplementaryMessage === ""
        wrapMode: Text.Wrap
    }
}
