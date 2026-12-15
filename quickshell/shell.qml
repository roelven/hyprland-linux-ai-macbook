import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// Top bar: workspaces (left), clock (center), Wi-Fi + battery (right).
PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: 26
    color: "#1a1b26"

    readonly property color fg: "#c0caf5"
    readonly property color dim: "#565f89"
    readonly property color accent: "#7aa2f7"

    property string wifi: "…"
    property string battery: "…"

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // One shell call every 10s for both Wi-Fi and battery (cheap on the old CPU).
    Process {
        id: status
        command: ["sh", "-c",
            "ssid=$(nmcli -t -f active,ssid,signal dev wifi 2>/dev/null | grep '^yes' | head -n1 | cut -d: -f2,3); " +
            "bat=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); " +
            "st=$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); " +
            "echo \"$ssid|$bat|$st\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("|")
                const w = (p[0] || "").split(":")
                bar.wifi = w[0] ? w[0] + " " + (w[1] || "") + "%" : "offline"
                const charging = p[2] === "Charging" || p[2] === "Full"
                bar.battery = (p[1] ? p[1] + "%" : "n/a") + (charging ? " ⚡" : "")
            }
        }
    }
    Timer {
        interval: 10000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: status.running = true
    }

    // Workspaces
    Row {
        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 6
        Repeater {
            model: Hyprland.workspaces
            delegate: Text {
                required property var modelData
                visible: modelData.id > 0
                text: modelData.id
                font.pixelSize: 13
                font.bold: modelData.focused
                color: modelData.focused ? bar.accent : bar.dim
            }
        }
    }

    Text {
        anchors.centerIn: parent
        color: bar.fg
        font.pixelSize: 13
        text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
    }

    Row {
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 14
        Text { color: bar.fg; font.pixelSize: 13; text: bar.wifi }
        Text { color: bar.fg; font.pixelSize: 13; text: bar.battery }
    }
}
