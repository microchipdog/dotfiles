import QtQuick
import Quickshell
import Quickshell.I3
import Quickshell.Io
import Quickshell.Services.UPower

PanelWindow {
    id: bar
    required property color accent
    required property var player
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 28
    color: "#1d2021"
    property string mode: ""
    property var status: ({})

    Process {
        running: true
        command: ["sh", "-c", "i3status -c ~/.config/i3status/config | python3 ~/.config/i3status/layout.py"]
        stdout: SplitParser { onRead: line => bar.status = JSON.parse(line) }
    }

    I3IpcListener {
        subscriptions: ["mode"]
        onIpcEvent: event => {
            if (event.type !== "mode") return
            const mode = JSON.parse(event.data).change
            bar.mode = mode === "default" ? "" : mode
        }
    }

    component Label: Text {
        font.family: "Departure Mono"
        font.pixelSize: 14
        color: "#ebdbb2"
        textFormat: Text.PlainText
        height: bar.height
        verticalAlignment: Text.AlignVCenter
    }

    Row {
        id: workspaces
        x: 6
        Repeater {
            model: I3.workspaces
            delegate: Rectangle {
                required property var modelData
                width: Math.max(28, number.implicitWidth + 12)
                height: bar.height
                color: modelData.urgent ? "#fb4934" : modelData.focused ? bar.accent
                    : workspace.containsMouse ? "#504945" : "transparent"
                Label {
                    id: number
                    anchors.centerIn: parent
                    text: modelData.name + (modelData.urgent ? "!" : "")
                    color: modelData.focused || modelData.urgent ? "#1d2021" : "#bdae93"
                }
                MouseArea {
                    id: workspace
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: modelData.activate()
                }
            }
        }
        Label { leftPadding: 12; text: bar.mode; color: "#fabd2f" }
    }

    Label {
        anchors.centerIn: parent
        width: Math.max(0, Math.min(540, bar.width - 2 * Math.max(workspaces.width, info.width) - 60))
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        visible: bar.player?.isPlaying ?? false
        text: bar.player ? [bar.player.trackArtist, bar.player.trackTitle].filter(Boolean).join(" — ") : ""
        color: track.containsMouse ? bar.accent : "#a89984"
        MouseArea {
            id: track
            anchors.fill: parent
            hoverEnabled: true
            onClicked: Quickshell.execDetached(["qs", "ipc", "call", "music", "showPlayer"])
        }
    }

    Row {
        id: info
        anchors.right: parent.right
        anchors.rightMargin: 12
        spacing: bar.width < 1100 ? 12 : 20
        Label {
            id: battery
            readonly property var device: UPower.displayDevice
            readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
            readonly property bool charging: device?.state === UPowerDeviceState.Charging
            readonly property bool discharging: device?.state === UPowerDeviceState.Discharging
            readonly property int warning: {
                if (!visible || !discharging) return 0
                if (percent <= 5) return 2
                return percent <= 15 ? 1 : 0
            }
            property int notified: 0

            visible: !!device?.ready && device.isPresent && device.type === UPowerDeviceType.Battery
            text: (charging ? "bat +" : "bat ") + percent + "%"
            color: warning ? "#fb4934" : charging ? "#b8bb26" : "#bdae93"

            onPercentChanged: alert.restart()
            onWarningChanged: alert.restart()
            onDischargingChanged: alert.restart()
            Component.onCompleted: alert.restart()
            Timer {
                id: alert
                interval: 1000
                onTriggered: {
                    if (!battery.discharging || battery.percent > 17) battery.notified = 0
                    if (battery.warning <= battery.notified) return
                    battery.notified = battery.warning
                    Quickshell.execDetached(["dunstify", "-t", "15000", "-u", battery.warning === 2 ? "critical" : "normal",
                        "--stack-tag=battery", "Low battery: " + battery.percent + "%", "Connect the charger."])
                }
            }
        }
        Label {
            text: bar.status.volume ?? ""
            color: volume.containsMouse ? bar.accent : "#bdae93"
            MouseArea {
                id: volume
                anchors.fill: parent
                hoverEnabled: true
                onClicked: Quickshell.execDetached(["python3", Quickshell.env("HOME") + "/.config/rofi/menu.py", "audio"])
                onWheel: wheel => Quickshell.execDetached(["sh", Quickshell.env("HOME") + "/.config/dunst/osd.sh",
                    "volume", wheel.angleDelta.y > 0 ? "+5%" : "-5%"])
            }
        }
        Label { text: bar.status.keyboard_layout ?? ""; color: bar.accent }
        Label { text: bar.status.tztime ?? "" }
    }
}
