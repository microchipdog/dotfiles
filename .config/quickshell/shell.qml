//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FileView {
        id: palette
        path: Quickshell.env("HOME") + "/.local/state/i3/accent.Xresources"
        watchChanges: true
        onFileChanged: reload()
        readonly property string accent: text().match(/#[0-9a-f]{6}/i)?.[0] ?? "#fabd2f"
    }

    Tray { accent: palette.accent }
    Notifications { accent: palette.accent }
    Osd { accent: palette.accent }

    Music {
        id: music
        accent: palette.accent
    }

    Bar { accent: palette.accent; player: music.player }
}
