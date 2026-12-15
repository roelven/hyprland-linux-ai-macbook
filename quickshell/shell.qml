import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Bluetooth
import QtQuick

// Top bar: workspaces (left), clock (center), control-center button (right).
// The control center (Wi-Fi, Bluetooth, battery, audio, brightness, keyboard backlight) pops out under the button.
// Toggle from a keybind with: quickshell ipc call cc toggle
Scope {
    id: root

    readonly property color bg: "#1a1b26"
    readonly property color card: "#24283b"
    readonly property color fg: "#c0caf5"
    readonly property color dim: "#565f89"
    readonly property color accent: "#7aa2f7"

    property bool ccOpen: false
    property string wifiName: "…"
    property int wifiSignal: -1     // 0-100, -1 = not connected
    property int batteryPct: -1          // 0-100, -1 = unknown
    property bool charging: false
    property real volume: 0        // 0..1
    property bool muted: false
    property real micVolume: 1     // 0..1
    property bool micMuted: false
    property real brightness: 1    // 0..1
    property real kbdLight: 0      // 0..1 keyboard backlight

    IpcHandler {
        target: "cc"
        function toggle(): void { root.ccOpen = !root.ccOpen }
    }

    // One shell call refreshes everything. Fast while the panel is open, slow otherwise.
    Process {
        id: status
        command: ["sh", "-c",
            "ssid=$(nmcli -t -f active,signal,ssid dev wifi 2>/dev/null | grep '^yes' | head -n1 | cut -d: -f2-); " +
            "bat=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); " +
            "st=$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); " +
            "vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); " +
            "br=$(brightnessctl -m 2>/dev/null | cut -d, -f4); " +
            "mic=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null); " +
            "kb=$(brightnessctl -d smc::kbd_backlight -m 2>/dev/null | cut -d, -f4); " +
            "echo \"$ssid|$bat|$st|$vol|$br|$mic|$kb\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("|")
                const sep = (p[0] || "").indexOf(":")        // "signal:ssid"
                if (sep > 0) {
                    root.wifiSignal = parseInt(p[0].slice(0, sep))
                    root.wifiName = p[0].slice(sep + 1).replace(/\\:/g, ":")
                } else {
                    root.wifiSignal = -1
                    root.wifiName = "Not connected"
                }
                root.charging = p[2] === "Charging" || p[2] === "Full"
                const bp = parseInt(p[1] || "")
                root.batteryPct = isNaN(bp) ? -1 : bp
                const v = (p[3] || "").match(/([0-9.]+)/)
                if (v && !volSlider.dragging) root.volume = Math.min(1, parseFloat(v[1]))
                root.muted = (p[3] || "").indexOf("MUTED") >= 0
                const m = (p[5] || "").match(/([0-9.]+)/)
                if (m && !micSlider.dragging) root.micVolume = Math.min(1, parseFloat(m[1]))
                root.micMuted = (p[5] || "").indexOf("MUTED") >= 0
                const k = parseInt(p[6] || "")
                if (!isNaN(k) && !kbdSlider.dragging) root.kbdLight = k / 100
                const b = parseInt(p[4] || "")
                if (!isNaN(b) && !briSlider.dragging) root.brightness = b / 100
            }
        }
    }
    Timer {
        interval: root.ccOpen ? 2000 : 10000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: if (!status.running) status.running = true
    }
    onCcOpenChanged: {
        if (ccOpen && !status.running) status.running = true
        // Don't leave the radio scanning (battery!) once the panel is closed.
        if (!ccOpen && Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.discovering)
            Bluetooth.defaultAdapter.discovering = false
    }

    // ---------- Bar ----------
    PanelWindow {
        id: bar
        anchors { top: true; left: true; right: true }
        implicitHeight: 26
        color: root.bg

        SystemClock { id: clock; precision: SystemClock.Minutes }

        // Workspaces: 1-5 are always shown as dots (hollow = empty, filled = has windows,
        // wide + blue = current, red = wants attention). Click to switch, scroll to cycle.
        // Extra workspaces (6+) appear when they exist.
        Row {
            id: wsRow
            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 0

            readonly property var items: {
                const byId = {}
                for (const w of Hyprland.workspaces.values) if (w.id > 0) byId[w.id] = w
                const ids = [1, 2, 3, 4, 5]
                for (const k in byId) { const n = parseInt(k); if (ids.indexOf(n) < 0) ids.push(n) }
                ids.sort((a, b) => a - b)
                return ids.map(id => ({ id: id, ws: byId[id] || null }))
            }

            Repeater {
                model: wsRow.items
                delegate: Item {
                    id: dot
                    required property var modelData
                    readonly property var ws: modelData.ws
                    readonly property bool focused: ws ? ws.focused : false
                    readonly property bool urgent: ws ? ws.urgent : false
                    readonly property bool occupied: ws ? ws.toplevels.values.length > 0 : false

                    width: (focused ? 22 : 10) + 12
                    height: 22
                    Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: dot.focused ? 22 : 10
                        height: 10; radius: 5
                        color: dot.urgent ? "#f7768e"
                             : dot.focused ? root.accent
                             : dot.occupied ? root.dim
                             : "transparent"
                        border.width: (dot.focused || dot.occupied || dot.urgent) ? 0 : 1
                        border.color: root.dim
                        opacity: dotMouse.containsMouse && !dot.focused ? 0.7 : 1
                    }
                    MouseArea {
                        id: dotMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["hyprctl", "dispatch",
                            "hl.dsp.focus({ workspace = " + dot.modelData.id + " })"])
                    }
                }
            }

            // Scroll over the dots to cycle workspaces (throttled: touchpads send many events).
            Timer { id: wheelCooldown; interval: 180 }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (e) => {
                    if (wheelCooldown.running || e.angleDelta.y === 0) return
                    wheelCooldown.start()
                    Quickshell.execDetached(["hyprctl", "dispatch",
                        "hl.dsp.focus({ workspace = \"" + (e.angleDelta.y > 0 ? "e-1" : "e+1") + "\" })"])
                }
            }
        }

        Text {
            anchors.centerIn: parent
            color: root.fg
            font.pixelSize: 13
            text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
        }

        Row {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 12
            // Control-center button
            Rectangle {
                width: 26; height: 18; radius: 5
                anchors.verticalCenter: parent.verticalCenter
                color: root.ccOpen ? root.accent : root.card
                Text {
                    anchors.centerIn: parent
                    text: "☰"
                    font.pixelSize: 12
                    color: root.ccOpen ? root.bg : root.fg
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.ccOpen = !root.ccOpen
                }
            }
        }
    }

    // ---------- Control center ----------
    PanelWindow {
        id: panel
        visible: root.ccOpen
        anchors { top: true; right: true }
        margins { top: 30; right: 8 }
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 280
        implicitHeight: content.implicitHeight + 24
        color: "transparent"

        // Click outside (or press Escape) closes it. The bar is included so its button still toggles.
        HyprlandFocusGrab {
            windows: [panel, bar]
            active: root.ccOpen
            onCleared: root.ccOpen = false
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: root.bg
            border.color: root.card
            border.width: 1

            Column {
                id: content
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 10

                // Wi-Fi tile
                Rectangle {
                    width: parent.width; height: 44; radius: 10; color: root.card
                    Column {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        Text { text: "Wi-Fi"; color: root.dim; font.pixelSize: 11 }
                        Text { text: root.wifiName; color: root.fg; font.pixelSize: 13 }
                    }
                    // Signal bars: 4 ascending bars, lit by signal strength.
                    Row {
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        spacing: 3
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                required property int index
                                readonly property bool lit: root.wifiSignal >= [1, 25, 50, 75][index]
                                width: 5; height: 6 + index * 4; radius: 1.5
                                anchors.bottom: parent.bottom
                                color: lit ? root.accent : root.bg
                            }
                        }
                    }
                }

                // Small pill button used by the Bluetooth tile
                component Pill: Rectangle {
                    id: pill
                    property string text
                    property bool active: false
                    signal clicked()
                    width: pillText.implicitWidth + 14; height: 20; radius: 6
                    color: active ? root.accent : root.bg
                    Text {
                        id: pillText
                        anchors.centerIn: parent
                        text: pill.text; font.pixelSize: 11
                        color: pill.active ? root.bg : root.fg
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pill.clicked()
                    }
                }

                // Bluetooth tile: power toggle, scan, and device list
                Rectangle {
                    id: btTile
                    readonly property var adapter: Bluetooth.defaultAdapter
                    width: parent.width; radius: 10; color: root.card
                    height: btCol.implicitHeight + 16

                    Column {
                        id: btCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 8 }
                        spacing: 4

                        Item {
                            width: parent.width; height: 30
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "Bluetooth"; color: root.dim; font.pixelSize: 11 }
                                Text {
                                    color: root.fg; font.pixelSize: 13
                                    text: !btTile.adapter ? "No adapter"
                                        : !btTile.adapter.enabled ? "Off"
                                        : btTile.adapter.discovering ? "Scanning…" : "On"
                                }
                            }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 6
                                Pill {
                                    visible: btTile.adapter && btTile.adapter.enabled
                                    text: "Scan"
                                    active: btTile.adapter && btTile.adapter.discovering
                                    onClicked: btTile.adapter.discovering = !btTile.adapter.discovering
                                }
                                Pill {
                                    visible: !!btTile.adapter
                                    text: btTile.adapter && btTile.adapter.enabled ? "On" : "Off"
                                    active: btTile.adapter && btTile.adapter.enabled
                                    onClicked: btTile.adapter.enabled = !btTile.adapter.enabled
                                }
                            }
                        }

                        // Paired devices always; nearby unpaired ones only while scanning.
                        Flickable {
                            width: parent.width
                            height: Math.min(deviceCol.implicitHeight, 112)
                            contentHeight: deviceCol.implicitHeight
                            clip: true
                            visible: btTile.adapter && btTile.adapter.enabled && deviceCol.implicitHeight > 0
                            Column {
                                id: deviceCol
                                width: parent.width
                                Repeater {
                                    model: Bluetooth.devices
                                    delegate: Item {
                                        id: dev
                                        required property var modelData
                                        readonly property bool known: modelData.paired || modelData.bonded
                                        readonly property bool shown: known ||
                                            (btTile.adapter.discovering && modelData.deviceName !== "")
                                        visible: shown
                                        width: deviceCol.width
                                        height: shown ? 28 : 0
                                        Text {
                                            anchors { left: parent.left; right: devPill.left; rightMargin: 8
                                                      verticalCenter: parent.verticalCenter }
                                            elide: Text.ElideRight
                                            font.pixelSize: 12
                                            color: dev.modelData.connected ? root.accent : root.fg
                                            text: dev.modelData.name || dev.modelData.address
                                        }
                                        Pill {
                                            id: devPill
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            active: dev.modelData.connected
                                            text: dev.modelData.pairing ? "Pairing…"
                                                : dev.modelData.connected ? "Disconnect"
                                                : dev.known ? "Connect" : "Pair"
                                            onClicked: {
                                                if (dev.modelData.connected) dev.modelData.disconnect()
                                                else if (dev.known) dev.modelData.connect()
                                                else dev.modelData.pair()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Battery tile: level bar, percentage and charging state
                Rectangle {
                    width: parent.width; height: 44; radius: 10; color: root.card
                    Column {
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        Text { text: "Battery"; color: root.dim; font.pixelSize: 11 }
                        Text {
                            color: root.fg; font.pixelSize: 13
                            text: root.batteryPct < 0 ? "No battery"
                                : root.batteryPct + "%" + (root.charging ? "  ·  Charging" : "")
                        }
                    }
                    Rectangle {      // battery body
                        id: batBody
                        visible: root.batteryPct >= 0
                        anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                        width: 34; height: 16; radius: 4
                        color: root.bg
                        border.color: root.dim; border.width: 1
                        Rectangle {  // fill
                            x: 2; y: 2; height: parent.height - 4; radius: 2
                            width: Math.max(0, (parent.width - 4) * root.batteryPct / 100)
                            color: root.charging ? "#9ece6a"
                                 : root.batteryPct <= 15 ? "#f7768e" : root.accent
                        }
                        Rectangle {  // terminal nub
                            x: parent.width; anchors.verticalCenter: parent.verticalCenter
                            width: 3; height: 7; radius: 1; color: root.dim
                        }
                    }
                }

                // Reusable slider row
                component SliderRow: Rectangle {
                    id: row
                    property string label
                    property real value: 0
                    property bool dragging: false
                    property bool dimmed: false
                    property string actionLabel: ""
                    signal moved(real v)
                    signal action()

                    width: parent.width; height: 56; radius: 10; color: root.card

                    Text {
                        x: 12; y: 8
                        text: row.label + "  " + Math.round(row.value * 100) + "%"
                        color: root.fg; font.pixelSize: 12
                    }
                    Rectangle {
                        visible: row.actionLabel !== ""
                        anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 6 }
                        width: actionText.implicitWidth + 14; height: 20; radius: 6
                        color: row.dimmed ? root.accent : root.bg
                        Text {
                            id: actionText
                            anchors.centerIn: parent
                            text: row.actionLabel
                            font.pixelSize: 11
                            color: row.dimmed ? root.bg : root.fg
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.action()
                        }
                    }
                    Rectangle {
                        id: track
                        x: 12; y: 34; width: parent.width - 24; height: 8; radius: 4
                        color: root.bg
                        Rectangle {
                            width: track.width * row.value; height: parent.height; radius: 4
                            color: row.dimmed ? root.dim : root.accent
                        }
                    }
                    MouseArea {
                        x: 0; y: 26; width: parent.width; height: 24
                        function setFrom(mx) {
                            row.moved(Math.max(0, Math.min(1, (mx - 12) / track.width)))
                        }
                        onPressed: (m) => { row.dragging = true; setFrom(m.x) }
                        onPositionChanged: (m) => { if (pressed) setFrom(m.x) }
                        onReleased: row.dragging = false
                    }
                }

                SliderRow {
                    id: volSlider
                    label: "Speakers"
                    value: root.volume
                    dimmed: root.muted
                    actionLabel: root.muted ? "Unmute" : "Mute"
                    onAction: {
                        root.muted = !root.muted
                        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                    }
                    onMoved: (v) => { root.volume = v; volTimer.restart() }
                }
                SliderRow {
                    id: micSlider
                    label: "Microphone"
                    value: root.micVolume
                    dimmed: root.micMuted
                    actionLabel: root.micMuted ? "Unmute" : "Mute"
                    onAction: {
                        root.micMuted = !root.micMuted
                        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
                    }
                    onMoved: (v) => { root.micVolume = v; micTimer.restart() }
                }
                SliderRow {
                    id: briSlider
                    label: "Brightness"
                    value: root.brightness
                    onMoved: (v) => { root.brightness = v; briTimer.restart() }
                }
                SliderRow {
                    id: kbdSlider
                    label: "Keyboard backlight"
                    value: root.kbdLight
                    onMoved: (v) => { root.kbdLight = v; kbdTimer.restart() }
                }
            }
        }
    }

    // Throttle: apply 80 ms after the last drag movement so we don't spawn a process per pixel.
    Timer {
        id: volTimer; interval: 80
        onTriggered: Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@",
            Math.round(root.volume * 100) + "%"])
    }
    Timer {
        id: micTimer; interval: 80
        onTriggered: Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@",
            Math.round(root.micVolume * 100) + "%"])
    }
    Timer {
        id: kbdTimer; interval: 80
        onTriggered: Quickshell.execDetached(["brightnessctl", "-d", "smc::kbd_backlight", "set",
            Math.round(root.kbdLight * 100) + "%"])
    }
    Timer {
        id: briTimer; interval: 80
        onTriggered: Quickshell.execDetached(["brightnessctl", "set",
            Math.max(1, Math.round(root.brightness * 100)) + "%"])
    }
}
