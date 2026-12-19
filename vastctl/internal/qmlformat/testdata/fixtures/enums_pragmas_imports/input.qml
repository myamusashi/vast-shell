pragma Singleton

import QtQuick 2.15
import QtQuick.Controls 2.15 as Controls
import QtQuick.Controls.Basic
import "relative/path"
import "qrc:/qml/components"
import "../shared"

Item {
    id: root

    enum Mode {
        Idle,
        Running,
        Paused
    }

    enum Level {
        Low = 1,
        High = 10
    }

    enum Severity {
        Info = 0,
        Warning = 1,
        Critical = 2
    }

    enum Mixed {
        Unset,
        One = 1,
        Two = 2
    }

    readonly property Mode mode: Mode.Idle

    property Level level: Level.Low

    function describe(): string {
        switch (mode) {
        case Mode.Idle:
            return "idle";
        case Mode.Running:
            return "running";
        default:
            return "unknown";
        }
    }

    Controls.Button {
        text: "press"
    }
}