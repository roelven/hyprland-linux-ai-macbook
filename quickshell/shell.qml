import Quickshell
import QtQuick

// Minimal top bar: just a clock. Extend from here.
PanelWindow {
    anchors { top: true; left: true; right: true }
    implicitHeight: 26
    color: "#1a1b26"

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Text {
        anchors.centerIn: parent
        color: "#c0caf5"
        font.pixelSize: 13
        text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
    }
}
