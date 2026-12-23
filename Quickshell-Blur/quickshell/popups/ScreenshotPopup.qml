import ".."
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: panel
    anchors.fill: parent

    implicitWidth: 400
    implicitHeight: 228

    // ── Settings ────────────────────────────────────────────────────
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/screenshot.sh"
    readonly property var delays: [0, 3, 5, 10]   // seconds

    // Set by shell.qml when this popup loads. The options live there so they
    // survive closing the popup.
    property var shell: null
    readonly property bool optCopy: shell ? shell.shotCopy : true
    readonly property bool optSave: shell ? shell.shotSave : true
    readonly property bool optEdit: shell ? shell.shotEdit : false
    readonly property bool optCursor: shell ? shell.shotCursor : false
    readonly property int optDelay: shell ? shell.shotDelay : 0

    // recording state (polled from the script)
    property bool recording: false
    property real recStart: 0
    property real nowSec: Date.now() / 1000

    readonly property string elapsed: {
        const s = Math.max(0, Math.floor(nowSec - recStart));
        const m = Math.floor(s / 60);
        return String(m).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0");
    }

    // ── Actions ─────────────────────────────────────────────────────
    // at least one of copy / save stays on
    function toggleCopy() {
        if (!shell) return;
        const next = !shell.shotCopy;
        shell.shotCopy = next;
        if (!next && !shell.shotSave)
            shell.shotSave = true;
    }

    function toggleSave() {
        if (!shell) return;
        const next = !shell.shotSave;
        shell.shotSave = next;
        if (!next && !shell.shotCopy)
            shell.shotCopy = true;
    }

    function toggleEdit() {
        if (shell) shell.shotEdit = !shell.shotEdit;
    }

    function toggleCursor() {
        if (shell) shell.shotCursor = !shell.shotCursor;
    }

    function setDelay(v) {
        if (shell) shell.shotDelay = v;
    }

    // close the popup first so it isn't in the picture, then let the script do the rest
    function capture(mode) {
        if (!shell) return;
        const args = ["sh", script, mode];
        if (optCopy) args.push("--copy");
        if (optSave) args.push("--save");
        if (optEdit) args.push("--edit");
        if (optCursor) args.push("--cursor");
        if (optDelay > 0) args.push("--delay", String(optDelay));
        shell.activePopup = "";
        Quickshell.execDetached(args);
    }

    function startRecording(kind) {
        if (!shell) return;
        shell.activePopup = "";
        Quickshell.execDetached(["sh", script, kind === "region" ? "rec-region" : "rec-screen"]);
    }

    function stopRecording() {
        Quickshell.execDetached(["sh", script, "stop"]);
        recording = false;
        recheck.restart();
    }

    // ── Recording status ────────────────────────────────────────────
    Process {
        id: statusProc
        command: ["sh", panel.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split(" ");
                if (p[0] === "recording") {
                    panel.recording = true;
                    panel.recStart = parseFloat(p[1]) || (Date.now() / 1000);
                } else {
                    panel.recording = false;
                }
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: panel.nowSec = Date.now() / 1000
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: statusProc.running = true
    }

    Timer {
        id: recheck
        interval: 1500
        onTriggered: statusProc.running = true
    }

    Component.onCompleted: statusProc.running = true

    // ── Hover hint: the title swaps to what you're pointing at ──────
    property string hintKey: ""
    property string shownHint: ""

    function tip(on, key) {
        if (on)
            hintKey = key;
        else if (hintKey === key)
            hintKey = "";
    }

    readonly property string hintText: {
        if (hintKey.startsWith("delay:")) {
            const d = parseInt(hintKey.substring(6));
            return d === 0 ? "No delay" : "Delay \u00b7 " + d + " s";
        }
        switch (hintKey) {
        case "region": return "Region";
        case "window": return "Window";
        case "screen": return "Full screen";
        case "copy": return "Copy \u00b7 " + (optCopy ? "On" : "Off");
        case "save": return "Save to file \u00b7 " + (optSave ? "On" : "Off");
        case "edit": return "Annotate \u00b7 " + (optEdit ? "On" : "Off");
        case "cursor": return "Cursor \u00b7 " + (optCursor ? "On" : "Off");
        case "recscreen": return "Record screen";
        case "recregion": return "Record region";
        case "stop": return "Stop recording";
        default: return "";
        }
    }

    onHintTextChanged: {
        if (hintText !== "")
            shownHint = hintText;
    }

    // ════════════════════════════════════════════════════════════════
    //  Reusable pieces
    // ════════════════════════════════════════════════════════════════

    // Big icon tile (capture mode: one click = capture)
    component ModeTile: Rectangle {
        id: tile

        property string glyph: ""
        readonly property bool hot: tileMouse.containsMouse
        signal clicked()

        radius: 16
        color: hot ? Theme.glassHover : Theme.glassDark
        border.width: 1
        border.color: hot ? Theme.accent60 : "#1affffff"
        scale: tileMouse.pressed ? 0.94 : 1.0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 2.5
            }
        }

        Text {
            anchors.centerIn: parent
            text: tile.glyph
            color: tile.hot ? Theme.accent : "#ffffff"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 26
            scale: tile.hot ? 1.15 : 1.0

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on scale {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutBack
                    easing.overshoot: 2.0
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.clicked()
        }
    }

    // Icon toggle chip (copy / save / annotate / cursor)
    component Chip: Rectangle {
        id: chip

        property string glyph: ""
        property bool active: false
        readonly property bool hot: chipMouse.containsMouse
        signal clicked()

        radius: height / 2
        color: active ? Theme.accent : (hot ? Theme.glassHover : Theme.glassDark)
        border.width: 1
        border.color: active ? Theme.accent : (hot ? "#30ffffff" : "#1affffff")
        scale: chipMouse.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 2.5
            }
        }

        // little pop when switched on / off
        onActiveChanged: pop.restart()

        Text {
            id: chipIcon
            anchors.centerIn: parent
            text: chip.glyph
            color: chip.active ? "#0e0e0e" : (chip.hot ? Theme.accent : "#ffffff")
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 16

            Behavior on color { ColorAnimation { duration: 160 } }
        }

        SequentialAnimation {
            id: pop
            NumberAnimation { target: chipIcon; property: "scale"; to: 1.3; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { target: chipIcon; property: "scale"; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 3 }
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // Record button: red dot + what gets recorded
    component RecButton: Rectangle {
        id: rec

        property string glyph: ""
        readonly property bool hot: recMouse.containsMouse
        signal clicked()

        radius: height / 2
        color: hot ? "#2a1717" : Theme.glassDark
        border.width: 1
        border.color: hot ? "#66ff6b6b" : "#1affffff"
        scale: recMouse.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 2.5
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: 9

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: "#ff6b6b"
                scale: rec.hot ? 1.3 : 1.0

                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: rec.glyph
                color: "#ffffff"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 15
            }
        }

        MouseArea {
            id: recMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rec.clicked()
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Layout
    // ════════════════════════════════════════════════════════════════
    Column {
        anchors.fill: parent
        spacing: 12

        // ── Header: title (swaps to a hint on hover) ────────────────
        Item {
            width: parent.width
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                // pulsing dot while recording
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: panel.recording
                    width: 9
                    height: 9
                    radius: 4.5
                    color: "#ff6b6b"

                    SequentialAnimation on opacity {
                        running: panel.recording
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 650; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 650; easing.type: Easing.InOutSine }
                    }
                }

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 320
                    height: 22

                    Text {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        text: panel.recording ? "Recording" : "Screenshot"
                        color: panel.recording ? "#ff6b6b" : "#ffffff"
                        elide: Text.ElideRight
                        font.family: "JetBrains Mono"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        opacity: panel.hintText === "" ? 1 : 0

                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    Text {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        text: panel.shownHint
                        color: Theme.accent
                        elide: Text.ElideRight
                        font.family: "JetBrains Mono"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        opacity: panel.hintText !== "" ? 1 : 0

                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }
                }
            }
        }

        // ── Capture modes (one click = capture) ─────────────────────
        Row {
            width: parent.width
            height: 80
            spacing: 10

            ModeTile {
                width: (parent.width - 2 * parent.spacing) / 3
                height: parent.height
                glyph: "\uf125"
                onClicked: panel.capture("region")
                onHotChanged: panel.tip(hot, "region")
            }

            ModeTile {
                width: (parent.width - 2 * parent.spacing) / 3
                height: parent.height
                glyph: "\uf2d0"
                onClicked: panel.capture("window")
                onHotChanged: panel.tip(hot, "window")
            }

            ModeTile {
                width: (parent.width - 2 * parent.spacing) / 3
                height: parent.height
                glyph: "\uf108"
                onClicked: panel.capture("screen")
                onHotChanged: panel.tip(hot, "screen")
            }
        }

        // ── Options ─────────────────────────────────────────────────
        Row {
            width: parent.width
            height: 40
            spacing: 8

            Chip {
                width: (parent.width - 3 * parent.spacing) / 4
                height: parent.height
                glyph: "\uf0ea"
                active: panel.optCopy
                onClicked: panel.toggleCopy()
                onHotChanged: panel.tip(hot, "copy")
            }

            Chip {
                width: (parent.width - 3 * parent.spacing) / 4
                height: parent.height
                glyph: "\uf0c7"
                active: panel.optSave
                onClicked: panel.toggleSave()
                onHotChanged: panel.tip(hot, "save")
            }

            Chip {
                width: (parent.width - 3 * parent.spacing) / 4
                height: parent.height
                glyph: "\uf040"
                active: panel.optEdit
                onClicked: panel.toggleEdit()
                onHotChanged: panel.tip(hot, "edit")
            }

            Chip {
                width: (parent.width - 3 * parent.spacing) / 4
                height: parent.height
                glyph: "\uf245"
                active: panel.optCursor
                onClicked: panel.toggleCursor()
                onHotChanged: panel.tip(hot, "cursor")
            }
        }

        // ── Delay + recording ───────────────────────────────────────
        Item {
            width: parent.width
            height: 40

            // delay selector
            Rectangle {
                id: delayBar
                x: 0
                width: 196
                height: parent.height
                radius: height / 2
                color: Theme.glassDark
                border.width: 1
                border.color: "#1affffff"

                readonly property real iconW: 34
                readonly property real segW: (width - iconW - 6) / 4
                readonly property int currentIndex: Math.max(0, panel.delays.indexOf(panel.optDelay))

                Text {
                    x: 0
                    width: delayBar.iconW
                    height: delayBar.height
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "\uf017"
                    color: panel.optDelay > 0 ? Theme.accent : "#888888"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13

                    Behavior on color { ColorAnimation { duration: 160 } }
                }

                // sliding highlight
                Rectangle {
                    x: delayBar.iconW + 3 + delayBar.currentIndex * delayBar.segW
                    y: 4
                    width: delayBar.segW
                    height: delayBar.height - 8
                    radius: height / 2
                    color: Theme.accent

                    Behavior on x {
                        NumberAnimation {
                            duration: 320
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.3
                        }
                    }
                }

                Row {
                    x: delayBar.iconW + 3
                    y: 4

                    Repeater {
                        model: panel.delays

                        delegate: Item {
                            id: seg

                            required property var modelData
                            required property int index

                            readonly property bool selected: index === delayBar.currentIndex

                            width: delayBar.segW
                            height: delayBar.height - 8

                            Text {
                                anchors.centerIn: parent
                                text: seg.modelData === 0 ? "off" : seg.modelData + "s"
                                color: seg.selected ? "#0e0e0e" : (segMouse.containsMouse ? Theme.accent : "#ffffff")
                                font.family: "JetBrains Mono"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold

                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            MouseArea {
                                id: segMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.setDelay(seg.modelData)
                                onContainsMouseChanged: panel.tip(containsMouse, "delay:" + seg.modelData)
                            }
                        }
                    }
                }
            }

            // recording: two buttons, or one stop button while recording
            Item {
                x: 206
                width: parent.width - 206
                height: parent.height

                Row {
                    anchors.fill: parent
                    spacing: 8
                    opacity: panel.recording ? 0 : 1
                    visible: opacity > 0.01

                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    RecButton {
                        width: (parent.width - parent.spacing) / 2
                        height: parent.height
                        glyph: "\uf108"
                        onClicked: panel.startRecording("screen")
                        onHotChanged: panel.tip(hot, "recscreen")
                    }

                    RecButton {
                        width: (parent.width - parent.spacing) / 2
                        height: parent.height
                        glyph: "\uf125"
                        onClicked: panel.startRecording("region")
                        onHotChanged: panel.tip(hot, "recregion")
                    }
                }

                Rectangle {
                    id: stopBtn
                    anchors.fill: parent
                    radius: height / 2
                    color: stopMouse.containsMouse ? "#3a1c1c" : "#2a1717"
                    border.width: 1
                    border.color: "#ff6b6b"
                    opacity: panel.recording ? 1 : 0
                    visible: opacity > 0.01
                    scale: stopMouse.pressed ? 0.95 : 1.0

                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutBack
                            easing.overshoot: 2.5
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf04d"
                            color: "#ff6b6b"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: panel.elapsed
                            color: "#ff6b6b"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: stopMouse
                        anchors.fill: parent
                        enabled: panel.recording
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.stopRecording()
                        onContainsMouseChanged: panel.tip(containsMouse, "stop")
                    }
                }
            }
        }
    }
}