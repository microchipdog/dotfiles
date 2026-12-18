import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

FloatingWindow {
    id: tray
    required property color accent
    readonly property int rowHeight: 34

    title: "i3 Tray"
    visible: false
    color: "#282828"
    implicitWidth: 376
    implicitHeight: 26 + rowHeight * Math.max(1, Math.min(list.count, 10))
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state !== Qt.ApplicationActive) tray.visible = false
        }
    }
    onVisibleChanged: if (visible) {
        list.currentIndex = list.count ? 0 : -1
        list.forceActiveFocus()
    }

    IpcHandler {
        target: "tray"
        function toggle(): void { tray.visible = !tray.visible }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: "#928374"
    }

    Text {
        anchors.centerIn: parent
        visible: !list.count
        text: "Tray is empty"
        font.family: "Departure Mono"
        font.pointSize: 11
        color: "#a89984"
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.margins: 13
        clip: true
        model: SystemTray.items
        keyNavigationWraps: true
        highlightMoveDuration: 0

        Keys.onEscapePressed: tray.visible = false
        Keys.onReturnPressed: currentItem?.activate()
        Keys.onEnterPressed: currentItem?.activate()
        Keys.onMenuPressed: currentItem?.openMenu()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)) {
                currentItem?.openMenu()
                event.accepted = true
            }
        }

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: list.width
            height: tray.rowHeight
            color: ListView.isCurrentItem ? "#3c3836" : "transparent"

            function openMenu() {
                if (!modelData.hasMenu) return
                const pos = mapToItem(tray.contentItem, 8, height)
                modelData.display(tray, pos.x, pos.y)
            }

            function activate() {
                if (modelData.onlyMenu) return openMenu()
                modelData.activate()
                tray.visible = false
            }

            Image {
                id: icon
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                source: row.modelData.icon
                fillMode: Image.PreserveAspectFit
            }

            Text {
                anchors.left: icon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.title || row.modelData.tooltipTitle || row.modelData.id
                font.family: "Departure Mono"
                font.pointSize: 11
                color: row.ListView.isCurrentItem ? tray.accent : "#ebdbb2"
                elide: Text.ElideRight
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPositionChanged: list.currentIndex = row.index
                onClicked: mouse => {
                    list.currentIndex = row.index
                    if (mouse.button === Qt.RightButton) row.openMenu()
                    else row.activate()
                }
            }
        }
    }
}
