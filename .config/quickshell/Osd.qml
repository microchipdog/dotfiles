import QtQuick
import Quickshell
import Quickshell.Io

Window {
    id: osd
    required property color accent
    property string label
    property int level
    flags: Qt.X11BypassWindowManagerHint | Qt.WindowStaysOnTopHint
           | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    color: "#282828"
    width: 292
    height: 54
    x: (screen.width - width) / 2
    y: screen.height - height - 76

    IpcHandler {
        target: "osd"
        function indicate(label: string, level: int): void {
            osd.label = label
            osd.level = level
            osd.show()
            timeout.restart()
        }
    }

    Timer { id: timeout; interval: 1200; onTriggered: osd.hide() }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: "#665c54"
        Text {
            anchors.centerIn: parent
            text: osd.label
            font.family: "Departure Mono"
            font.pixelSize: 15
            color: "#ebdbb2"
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width * Math.min(100, Math.max(0, osd.level)) / 100
            height: 3
            color: osd.accent
        }
    }
}
