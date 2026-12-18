import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Window {
    id: inbox
    required property color accent
    property bool paused: false
    property bool confirmClear: false
    property string error: ""
    title: "i3 Notifications"
    flags: Qt.Dialog | Qt.FramelessWindowHint
    color: "#282828"
    width: 492
    height: 420
    onActiveChanged: if (!active) hide()
    onVisibleChanged: {
        confirmClear = false
        if (visible) {
            refresh()
            search.forceActiveFocus()
        } else {
            search.clear()
            list.entries = []
        }
    }

    function refresh() {
        error = ""
        history.running = true
        pauseState.running = true
    }

    function runAction(args) {
        if (action.running) return
        confirmClear = false
        action.command = ["dunstctl", ...args]
        action.running = true
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void { inbox.visible = !inbox.visible }
    }
    Process {
        id: history
        command: ["dunstctl", "history"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!inbox.visible || !text) return
                list.entries = JSON.parse(text).data[0] ?? []
                list.currentIndex = 0
            }
        }
        onExited: code => { if (code) inbox.error = "Check Dunst and press Ctrl+R to retry" }
    }
    Process {
        id: pauseState
        command: ["dunstctl", "is-paused"]
        stdout: StdioCollector { onStreamFinished: inbox.paused = text.trim() === "true" }
    }
    Process {
        id: action
        onExited: code => {
            if (code) inbox.error = "Check Dunst and press Ctrl+R to retry"
            else if (command[1] === "history-pop") inbox.hide()
            else inbox.refresh()
        }
    }

    component Action: Button {
        height: 30
        font.family: "Departure Mono"
        font.pixelSize: 14
        contentItem: Text {
            text: parent.text
            font: parent.font
            color: inbox.accent
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            color: parent.hovered ? "#504945" : "#3c3836"
            border.color: parent.visualFocus ? inbox.accent : "transparent"
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: inbox.accent
        Shortcut { sequence: "Escape"; onActivated: inbox.hide() }
        Shortcut { sequence: "Ctrl+R"; onActivated: inbox.refresh() }
        TextField {
            id: search
            x: 16; y: 14
            width: 284; height: 32
            font.family: "Departure Mono"
            font.pixelSize: 14
            color: "#ebdbb2"
            placeholderText: "Search notifications"
            Accessible.name: placeholderText
            onTextChanged: inbox.confirmClear = false
            placeholderTextColor: "#bdae93"
            background: Rectangle {
                color: "#1d2021"
                border.color: search.activeFocus ? inbox.accent : "#665c54"
            }
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            onAccepted: if (list.currentItem) list.currentItem.replay()
        }
        Action {
            x: 312; y: 15; width: 164
            text: inbox.paused ? "Resume alerts" : "Do not disturb"
            onClicked: inbox.runAction(["set-paused", "toggle"])
        }
        ListView {
            id: list
            x: 16; y: 58
            width: 460; height: 302
            clip: true
            visible: !inbox.error
            property var entries: []
            model: entries.filter(n => [n.appname.data, n.summary.data, n.body.data]
                .join(" ").toLowerCase().includes(search.text.toLowerCase()))
            ScrollBar.vertical: ScrollBar {}
            delegate: ItemDelegate {
                required property var modelData
                function replay() { inbox.runAction(["history-pop", String(modelData.id.data)]) }
                width: list.width - 10
                height: 74
                onClicked: replay()
                background: Rectangle {
                    color: parent.ListView.isCurrentItem || parent.hovered ? "#3c3836" : "transparent"
                    border.color: parent.visualFocus ? inbox.accent : "transparent"
                }
                contentItem: Column {
                    spacing: 4
                    Text {
                        width: parent.width
                        color: inbox.accent
                        font.family: "Departure Mono"
                        font.pixelSize: 14
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        text: modelData.appname.data + "  ·  " + modelData.summary.data
                    }
                    Text {
                        width: parent.width
                        color: "#ebdbb2"
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 15
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: modelData.body.data
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: !list.count || !!inbox.error
            text: inbox.error || (history.running ? "Loading…" : search.text ? "No matches" : "No notifications")
            color: "#bdae93"
        }
        Text {
            x: 16; y: 382
            text: "Enter  Show again"
            font.family: "Departure Mono"
            font.pixelSize: 13
            color: "#bdae93"
        }
        Action {
            x: 312; y: 374; width: 164
            visible: list.entries.length > 0
            text: inbox.confirmClear ? "Confirm clear all" : "Clear all history"
            onClicked: {
                if (inbox.confirmClear) inbox.runAction(["history-clear"])
                else inbox.confirmClear = true
            }
        }
    }
}
