import ".."
import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: panel
    anchors.fill: parent

    implicitWidth: 380
    implicitHeight: 440

    // Set by shell.qml when this popup loads (the notification server lives there).
    property var shell: null
    readonly property var feed: shell ? shell.notifFeed : null
    readonly property int count: feed ? feed.count : 0

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // "now", "5m", "3h", "2d"
    function ago(t) {
        const s = Math.max(0, Math.floor(clock.date.getTime() / 1000) - t);
        if (s < 60) return "now";
        const m = Math.floor(s / 60);
        if (m < 60) return m + "m";
        const h = Math.floor(m / 60);
        if (h < 24) return h + "h";
        return Math.floor(h / 24) + "d";
    }

    // ── Header ──────────────────────────────────────────────────────
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 36

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Notifications"
                color: "#ffffff"
                font.family: "JetBrains Mono"
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: panel.count > 0
                height: 20
                width: Math.max(20, countText.implicitWidth + 12)
                radius: 10
                color: Theme.accent26

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: panel.count
                    color: Theme.accent
                    font.family: "JetBrains Mono"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }

        // clear all
        Rectangle {
            id: clearBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: 34
            radius: 17
            color: clearMouse.containsMouse ? Theme.glassHover : Theme.glassDark
            border.width: 1
            border.color: clearMouse.containsMouse ? "#60ff6b6b" : "#1affffff"
            opacity: panel.count > 0 ? 1 : 0.4
            scale: clearMouse.pressed ? 0.92 : 1.0

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on border.color { ColorAnimation { duration: 160 } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on scale {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutBack
                    easing.overshoot: 2.5
                }
            }

            Text {
                anchors.centerIn: parent
                text: "\uf1f8"
                color: clearMouse.containsMouse ? "#ff6b6b" : "#ffffff"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13

                Behavior on color { ColorAnimation { duration: 160 } }
            }

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                enabled: panel.count > 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (panel.shell) panel.shell.clearNotifications()
            }
        }
    }

    // ── List ────────────────────────────────────────────────────────
    Item {
        id: listArea
        anchors.top: header.bottom
        anchors.topMargin: 12
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        ListView {
            id: list
            anchors.fill: parent
            clip: true
            spacing: 10
            cacheBuffer: 300
            boundsBehavior: Flickable.StopAtBounds
            model: panel.feed

            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 240 }
                    NumberAnimation { property: "scale"; from: 0.92; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                }
            }

            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; to: 0; duration: 200 }
                    NumberAnimation { property: "scale"; to: 0.9; duration: 200 }
                }
            }

            displaced: Transition {
                NumberAnimation { property: "y"; duration: 260; easing.type: Easing.OutCubic }
            }

            delegate: Item {
                id: row

                required property int index
                required property int nid
                required property int time
                required property string appName
                required property string appIcon
                required property string desktopEntry
                required property string summary
                required property string body
                required property string image
                required property int urgency
                required property string actions

                property bool expanded: false
                property bool settled: false

                readonly property var actionList: {
                    try {
                        return JSON.parse(actions);
                    } catch (e) {
                        return [];
                    }
                }
                readonly property bool hasDefault: actionList.some(a => a.id === "default")
                readonly property var buttons: actionList.filter(a => a.id !== "default" && a.text !== "").slice(0, 3)
                readonly property bool critical: urgency === 2   // 2 = critical in the notification spec
                readonly property bool isPhoto: image !== ""
                readonly property bool canExpand: expanded || summaryText.truncated || bodyText.truncated

                // photo > app icon > desktop entry icon > app name icon > letter
                readonly property string iconSrc: {
                    if (image !== "")
                        return image;
                    const names = [appIcon, desktopEntry, appName.toLowerCase()];
                    for (let i = 0; i < names.length; i++) {
                        const c = names[i];
                        if (c === "")
                            continue;
                        if (c.startsWith("/"))
                            return "file://" + c;
                        if (c.startsWith("file://") || c.startsWith("image://"))
                            return c;
                        const p = Quickshell.iconPath(c, true);
                        if (p !== "")
                            return p;
                    }
                    return "";
                }

                width: list.width
                height: card.height

                Component.onCompleted: Qt.callLater(function () { row.settled = true; })

                // swipe / × : fly the card out, then really dismiss it
                function sendAway(dir) {
                    flyOut.to = dir * (card.width + 40);
                    flyOut.start();
                }

                NumberAnimation {
                    id: flyOut
                    target: card
                    property: "x"
                    duration: 200
                    easing.type: Easing.InCubic
                    onFinished: if (panel.shell) panel.shell.dismissNotif(row.nid)
                }

                NumberAnimation {
                    id: snapBack
                    target: card
                    property: "x"
                    to: 0
                    duration: 320
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.6
                }

                Rectangle {
                    id: card

                    width: parent.width
                    height: Math.max(64, textCol.implicitHeight + 24)
                    radius: 16
                    color: hover.hovered ? Theme.glassHover : Theme.glassDark
                    border.width: 1
                    border.color: row.critical ? "#66ff6b6b" : "#1affffff"
                    opacity: 1 - Math.min(1, Math.abs(x) / (width * 0.8))

                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on height {
                        enabled: row.settled
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    HoverHandler {
                        id: hover
                    }

                    // tap: expand long text, or run the default action
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: (row.canExpand || row.hasDefault) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (row.canExpand)
                                row.expanded = !row.expanded;
                            else if (row.hasDefault && panel.shell)
                                panel.shell.invokeNotif(row.nid, "default");
                        }
                    }

                    // swipe sideways to dismiss
                    DragHandler {
                        id: drag
                        target: card
                        xAxis.enabled: true
                        yAxis.enabled: false
                        onActiveChanged: {
                            if (active)
                                snapBack.stop();
                            else if (Math.abs(card.x) > card.width * 0.32)
                                row.sendAway(card.x > 0 ? 1 : -1);
                            else
                                snapBack.start();
                        }
                    }

                    // urgency edge
                    Rectangle {
                        visible: row.critical
                        x: 4
                        y: 14
                        width: 3
                        height: card.height - 28
                        radius: 1.5
                        color: "#ff6b6b"
                    }

                    // ── icon / photo / letter ───────────────────────
                    Item {
                        id: avatar
                        x: 12
                        y: 12
                        width: 40
                        height: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: Theme.glassHover
                            border.width: row.critical ? 1 : 0
                            border.color: "#ff6b6b"
                        }

                        Item {
                            anchors.fill: parent
                            layer.enabled: row.isPhoto
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: avatarMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }

                            Image {
                                id: avatarImg
                                anchors.centerIn: parent
                                width: row.isPhoto ? parent.width : 24
                                height: row.isPhoto ? parent.height : 24
                                source: row.iconSrc
                                asynchronous: true
                                cache: true
                                smooth: true
                                fillMode: row.isPhoto ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                sourceSize.width: 96
                                sourceSize.height: 96
                                opacity: status === Image.Ready ? 1 : 0

                                Behavior on opacity { NumberAnimation { duration: 200 } }
                            }
                        }

                        Item {
                            id: avatarMask
                            anchors.fill: parent
                            layer.enabled: true
                            visible: false

                            Rectangle {
                                anchors.fill: parent
                                radius: 12
                                color: "black"
                            }
                        }

                        // fallback: first letter of the app name
                        Text {
                            anchors.centerIn: parent
                            visible: row.iconSrc === "" || avatarImg.status === Image.Error
                            text: row.appName !== "" ? row.appName.charAt(0).toUpperCase() : "?"
                            color: Theme.accent
                            font.family: "JetBrains Mono"
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                    }

                    // ── text ────────────────────────────────────────
                    Column {
                        id: textCol
                        x: 64
                        y: 12
                        width: card.width - 64 - 12
                        spacing: 3

                        Text {
                            width: parent.width - 24
                            text: row.appName + "  \u00b7  " + panel.ago(row.time)
                            color: "#888888"
                            elide: Text.ElideRight
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                        }

                        Text {
                            id: summaryText
                            width: parent.width
                            visible: text !== ""
                            text: row.summary
                            color: "#ffffff"
                            wrapMode: Text.WordWrap
                            maximumLineCount: row.expanded ? 6 : 2
                            elide: Text.ElideRight
                            font.family: "JetBrains Mono"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        Text {
                            id: bodyText
                            width: parent.width
                            visible: text !== ""
                            text: row.body
                            textFormat: Text.StyledText
                            color: "#a0a0a0"
                            wrapMode: Text.WordWrap
                            maximumLineCount: row.expanded ? 14 : 2
                            elide: Text.ElideRight
                            font.family: "JetBrains Mono"
                            font.pixelSize: 12
                        }

                        // action buttons
                        Item {
                            visible: row.buttons.length > 0
                            width: parent.width
                            height: 34

                            Row {
                                y: 8
                                spacing: 8

                                Repeater {
                                    model: row.buttons

                                    delegate: Rectangle {
                                        id: pill

                                        required property var modelData
                                        required property int index

                                        height: 26
                                        width: pillText.width + 22
                                        radius: 13
                                        color: index === 0
                                            ? (pillMouse.containsMouse ? Theme.accentHover : Theme.accent)
                                            : (pillMouse.containsMouse ? "#2c2c2c" : "#1f1f1f")
                                        scale: pillMouse.pressed ? 0.94 : 1.0

                                        Behavior on color { ColorAnimation { duration: 140 } }
                                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                        Text {
                                            id: pillText
                                            anchors.centerIn: parent
                                            width: Math.min(implicitWidth, 110)
                                            text: pill.modelData.text
                                            elide: Text.ElideRight
                                            color: pill.index === 0 ? "#0e0e0e" : "#ffffff"
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }

                                        MouseArea {
                                            id: pillMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (panel.shell) panel.shell.invokeNotif(row.nid, pill.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── dismiss × (shows on hover) ──────────────────
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 8
                        width: 22
                        height: 22
                        radius: 11
                        color: closeMouse.containsMouse ? "#26ffffff" : "#14ffffff"
                        opacity: hover.hovered ? 1 : 0
                        scale: closeMouse.pressed ? 0.88 : 1.0

                        Behavior on opacity { NumberAnimation { duration: 140 } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { NumberAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf00d"
                            color: closeMouse.containsMouse ? "#ff6b6b" : "#ffffff"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: row.sendAway(1)
                        }
                    }
                }
            }
        }

        // scrollbar (sits in the card's margin, right of the list)
        Rectangle {
            readonly property real thumbH: Math.max(28, list.visibleArea.heightRatio * listArea.height)

            visible: list.contentHeight > list.height + 1
            x: listArea.width + 3
            y: Math.min(list.visibleArea.yPosition * listArea.height, listArea.height - thumbH)
            width: 4
            height: thumbH
            radius: 2
            color: Theme.accent
            opacity: list.moving ? 0.8 : 0.3

            Behavior on opacity { NumberAnimation { duration: 240 } }
        }

        // ── empty state ─────────────────────────────────────────────
        Item {
            anchors.fill: parent
            opacity: panel.count === 0 ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity { NumberAnimation { duration: 260 } }

            Column {
                anchors.centerIn: parent
                spacing: 14

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64
                    height: 64
                    radius: 32
                    color: Theme.accent12
                    border.width: 1
                    border.color: Theme.accent26

                    Text {
                        anchors.centerIn: parent
                        text: "\uf1f6"
                        color: Theme.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 24
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "All caught up"
                    color: "#888888"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                }
            }
        }
    }
}