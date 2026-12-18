import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Scope {
    id: music
    required property color accent
    readonly property MprisPlayer player: {
        const players = Mpris.players.values
        return players.find(p => p.isPlaying)
            ?? players.find(p => p.playbackState === MprisPlaybackState.Paused)
            ?? null
    }
    readonly property bool timed: !!player && player.length > 0 && player.positionSupported
    onPlayerChanged: if (!player) popup.hide()

    Window {
        id: desktop
        title: "Desktop music"
        flags: Qt.X11BypassWindowManagerHint | Qt.FramelessWindowHint
               | Qt.WindowDoesNotAcceptFocus | Qt.WindowStaysOnBottomHint
        visible: !!music.player && !popup.visible
        onVisibleChanged: if (visible) Qt.callLater(lower)
        color: "#cc1d2021"
        x: 48
        y: 48
        width: 436
        height: 144
    }

    Window {
        id: popup
        title: "i3 Music"
        flags: Qt.Dialog | Qt.FramelessWindowHint
        onActiveChanged: if (!active) hide()
        onVisibleChanged: if (visible) Qt.callLater(() => panel.forceActiveFocus())
        color: "#282828"
        width: desktop.width
        height: desktop.height
    }

    Timer {
        interval: 1000
        running: music.timed && music.player.isPlaying
        repeat: true
        onTriggered: music.player.positionChanged()
    }

    IpcHandler {
        id: controls
        target: "music"
        function showPlayer(): void {
            if (music.player) popup.visible = !popup.visible
            else Quickshell.execDetached(["dunstify", "Music", "Start playback to open the player"])
        }
        function previous(): void {
            if (music.player?.canGoPrevious) music.player.previous()
        }
        function toggle(): void {
            if (music.player?.canTogglePlaying) music.player.togglePlaying()
        }
        function next(): void {
            if (music.player?.canGoNext) music.player.next()
        }
    }

    Rectangle {
        id: panel
        parent: popup.visible ? popup.contentItem : desktop.contentItem
        anchors.fill: parent
        color: "transparent"
        border.color: popup.visible ? music.accent : "transparent"
        focus: true
        Keys.onEscapePressed: popup.hide()
        Keys.onSpacePressed: controls.toggle()
        Keys.onLeftPressed: if (music.player?.canSeek) music.player.seek(-5)
        Keys.onRightPressed: if (music.player?.canSeek) music.player.seek(5)
    }

    Image {
        id: cover
        parent: panel
        x: 12
        y: 12
        width: 120
        height: 120
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(256, 256)
        source: music.player?.trackArtUrl ?? ""

        Image {
            id: headphones
            anchors.centerIn: parent
            width: 96
            height: 96
            sourceSize: Qt.size(96, 96)
            source: Qt.resolvedUrl("assets/headphones.svg")
            visible: false
        }

        MultiEffect {
            anchors.fill: headphones
            visible: cover.status !== Image.Ready
            source: headphones
            colorization: 1.0
            colorizationColor: music.accent
        }
    }

    component Label: Text {
        font.family: "Departure Mono"
        font.pixelSize: 14
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: "#ebdbb2"
    }

    component TrackLabel: Label {
        id: track
        width: parent.width
        activeFocusOnTab: truncated
        HoverHandler { id: hover }
        readonly property bool reveal: truncated && (hover.hovered || activeFocus)
        onRevealChanged: {
            if (reveal) tip.show(text)
            else tip.hide()
        }
        QQC.ToolTip {
            id: tip
            popupType: QQC.Popup.Window
            delay: 350
            width: Math.min(520, full.implicitWidth + 20)
            padding: 10
            contentItem: Label {
                id: full
                text: track.text
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            background: Rectangle { color: "#282828"; border.color: music.accent }
        }
        font.underline: activeFocus
    }

    Item {
        parent: panel
        x: 148
        y: 14
        width: 272
        height: 116
        TrackLabel {
            font.pixelSize: 17
            text: music.player?.trackTitle || music.player?.identity || ""
        }
        TrackLabel {
            y: 26
            color: music.accent
            text: music.player?.trackArtist || music.player?.trackAlbum || ""
        }
        TrackLabel {
            y: 53
            visible: !music.timed
            color: "#bdae93"
            text: music.player?.identity ?? ""
        }
        Rectangle {
            y: 60
            width: parent.width
            height: 4
            color: "#665c54"
            visible: music.timed
            Rectangle {
                height: parent.height
                width: music.timed ? parent.width * Math.min(1, Math.max(0,
                    music.player.position / music.player.length)) : 0
                color: music.accent
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                anchors.leftMargin: 0
                anchors.rightMargin: 0
                enabled: music.player?.canSeek ?? false
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => music.player.position = mouse.x / width * music.player.length
            }
        }
        Row {
            anchors.bottom: parent.bottom
            spacing: 10
            Control {
                text: "Prev"
                enabled: music.player?.canGoPrevious ?? false
                onClicked: controls.previous()
            }
            Control {
                text: music.player?.isPlaying ? "Pause" : "Play"
                enabled: music.player?.canTogglePlaying ?? false
                onClicked: controls.toggle()
            }
            Control {
                text: "Next"
                enabled: music.player?.canGoNext ?? false
                onClicked: controls.next()
            }
        }
    }

    component Control: QQC.Button {
        id: button
        width: 84
        height: 32
        Accessible.name: text
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        contentItem: Label {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: button.text
            color: !button.enabled ? "#928374" : button.down ? "#1d2021" : "#ebdbb2"
        }
        background: Rectangle {
            color: button.down ? music.accent : button.hovered ? "#504945" : "#3c3836"
            border.color: button.visualFocus ? music.accent : "transparent"
        }
    }
}
