import ".."
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: panel
    anchors.fill: parent

    implicitWidth: 560
    implicitHeight: 256

    // ── Settings ────────────────────────────────────────────────────
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/colorpicker.sh"
    readonly property var formats: ["hex", "rgb", "hsl"]

    // Set by shell.qml when this popup loads. The copy format lives there so it
    // survives closing the popup.
    property var shell: null
    readonly property string fmt: shell ? shell.colorFormat : "hex"

    // ── State ───────────────────────────────────────────────────────
    property var history: []              // "#rrggbb", newest first
    property string selected: ""          // the color shown in the big preview
    property bool missing: false          // hyprpicker isn't installed
    property bool armed: false            // clear-history is waiting for a second click
    property string copiedFmt: ""         // which value was just copied ("" = none)
    readonly property bool hasSelection: selected !== ""

    // ── Color math ──────────────────────────────────────────────────
    function rgbOf(h) {
        const s = h.slice(1);
        return [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)];
    }

    function hslOf(h) {
        const c = rgbOf(h);
        const r = c[0] / 255, g = c[1] / 255, b = c[2] / 255;
        const mx = Math.max(r, g, b), mn = Math.min(r, g, b);
        const l = (mx + mn) / 2, d = mx - mn;
        let hh = 0, s = 0;
        if (d !== 0) {
            s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
            if (mx === r)
                hh = (g - b) / d + (g < b ? 6 : 0);
            else if (mx === g)
                hh = (b - r) / d + 2;
            else
                hh = (r - g) / d + 4;
            hh *= 60;
        }
        return [Math.round(hh) % 360, Math.round(s * 100), Math.round(l * 100)];
    }

    function valueFor(h, f) {
        if (h === "")
            return "";
        if (f === "rgb") {
            const c = rgbOf(h);
            return "rgb(" + c[0] + ", " + c[1] + ", " + c[2] + ")";
        }
        if (f === "hsl") {
            const c = hslOf(h);
            return "hsl(" + c[0] + ", " + c[1] + "%, " + c[2] + "%)";
        }
        return h.toLowerCase();
    }

    // dark text on light colors, light text on dark ones
    function onColor(h) {
        if (h === "")
            return "#ffffff";
        const c = rgbOf(h);
        return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) > 150 ? "#0e0e0e" : "#ffffff";
    }

    // ── Actions ─────────────────────────────────────────────────────
    function parse(raw) {
        const out = [];
        const lines = raw.split("\n");
        missing = false;
        for (let i = 0; i < lines.length; i++) {
            const l = lines[i].trim();
            if (l === "!hyprpicker")
                missing = true;
            else if (/^#[0-9a-f]{6}$/i.test(l))
                out.push(l.toLowerCase());
        }
        history = out;
        if (selected === "" || out.indexOf(selected) < 0)
            selected = out.length > 0 ? out[0] : "";
    }

    function setFormat(f) {
        if (shell)
            shell.colorFormat = f;
    }

    // close the popup first so it isn't in the way, then let the script do the picking
    function pick() {
        if (missing || !shell)
            return;
        shell.activePopup = "";
        Quickshell.execDetached(["sh", script, "pick", fmt]);
    }

    function copyValue(f) {
        if (!hasSelection)
            return;
        Quickshell.execDetached(["sh", script, "copy", valueFor(selected, f)]);
        copiedFmt = f;
        copiedTimer.restart();
    }

    function selectAndCopy(hex) {
        selected = hex;
        copyValue(fmt);
    }

    function removeColor(hex) {
        Quickshell.execDetached(["sh", script, "remove", hex]);
        hintKey = "";
        history = history.filter(c => c !== hex);
        if (selected === hex)
            selected = history.length > 0 ? history[0] : "";
    }

    // two clicks: the first arms it, the second forgets every color
    function clearHistory() {
        if (history.length === 0)
            return;
        if (!armed) {
            armed = true;
            disarm.restart();
            return;
        }
        armed = false;
        disarm.stop();
        hintKey = "";
        Quickshell.execDetached(["sh", script, "clear"]);
        history = [];
        selected = "";
    }

    Process {
        id: listProc
        command: ["sh", panel.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: panel.parse(this.text)
        }
    }

    Component.onCompleted: listProc.running = true

    Timer {
        id: copiedTimer
        interval: 1200
        onTriggered: panel.copiedFmt = ""
    }

    Timer {
        id: disarm
        interval: 2500
        onTriggered: panel.armed = false
    }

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
        if (hintKey.startsWith("swatch:"))
            return hintKey.substring(7) + "  \u00b7  right-click removes";
        if (hintKey.startsWith("row:"))
            return "Copy " + hintKey.substring(4).toUpperCase();
        if (hintKey.startsWith("fmt:"))
            return "Picking copies " + hintKey.substring(4).toUpperCase();
        switch (hintKey) {
        case "pick": return missing ? "hyprpicker not found" : "Pick a color";
        case "preview": return hasSelection ? "Copy " + fmt.toUpperCase() : "";
        case "clear": return armed ? "Click again to clear" : "Clear history";
        default: return "";
        }
    }

    onHintTextChanged: {
        if (hintText !== "")
            shownHint = hintText;
    }

    // ════════════════════════════════════════════════════════════════
    //  Header
    // ════════════════════════════════════════════════════════════════
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 32

        Item {
            anchors.left: parent.left
            anchors.right: fmtBar.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            height: 22

            Text {
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                text: "Color picker"
                color: "#ffffff"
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

        // which format a pick copies
        Rectangle {
            id: fmtBar
            anchors.right: clearBtn.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 144
            height: 28
            radius: 14
            color: Theme.glassDark
            border.width: 1
            border.color: "#1affffff"

            readonly property real segW: (width - 6) / 3
            readonly property int currentIndex: Math.max(0, panel.formats.indexOf(panel.fmt))

            // sliding highlight
            Rectangle {
                x: 3 + fmtBar.currentIndex * fmtBar.segW
                y: 3
                width: fmtBar.segW
                height: fmtBar.height - 6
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
                x: 3
                y: 3

                Repeater {
                    model: panel.formats

                    delegate: Item {
                        id: seg

                        required property string modelData
                        required property int index

                        readonly property bool selected: index === fmtBar.currentIndex

                        width: fmtBar.segW
                        height: fmtBar.height - 6

                        Text {
                            anchors.centerIn: parent
                            text: seg.modelData.toUpperCase()
                            color: seg.selected ? "#0e0e0e" : (segMouse.containsMouse ? Theme.accent : "#ffffff")
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                            font.weight: Font.Bold

                            Behavior on color { ColorAnimation { duration: 160 } }
                        }

                        MouseArea {
                            id: segMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.setFormat(seg.modelData)
                            onContainsMouseChanged: panel.tip(containsMouse, "fmt:" + seg.modelData)
                        }
                    }
                }
            }
        }

        // clear history (two clicks)
        Rectangle {
            id: clearBtn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 14
            color: panel.armed ? "#2e1818" : (clearMouse.containsMouse ? Theme.glassHover : Theme.glassDark)
            border.width: 1
            border.color: panel.armed ? "#ff6b6b" : (clearMouse.containsMouse ? "#60ff6b6b" : "#1affffff")
            opacity: panel.history.length > 0 ? 1 : 0.4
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
                text: panel.armed ? "\uf00c" : "\uf1f8"
                color: (panel.armed || clearMouse.containsMouse) ? "#ff6b6b" : "#ffffff"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 12

                Behavior on color { ColorAnimation { duration: 160 } }
            }

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.clearHistory()
                onContainsMouseChanged: panel.tip(containsMouse, "clear")
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Body: preview + pick on the left, values + history on the right
    // ════════════════════════════════════════════════════════════════
    Item {
        id: body
        anchors.top: header.bottom
        anchors.topMargin: 12
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        // ── big preview (click to copy) ─────────────────────────────
        Rectangle {
            id: preview
            x: 0
            y: 0
            width: 220
            height: 160
            radius: 16
            color: panel.hasSelection ? panel.selected : Theme.glassDark
            border.width: 1
            border.color: panel.hasSelection ? "#30ffffff" : "#1affffff"
            scale: previewMouse.pressed ? 0.98 : 1.0

            Behavior on color { ColorAnimation { duration: 260 } }
            Behavior on scale {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutBack
                    easing.overshoot: 2.5
                }
            }

            // nothing picked yet
            Text {
                visible: !panel.hasSelection
                anchors.centerIn: parent
                text: "\uf1fb"
                color: Theme.glassHover
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 44
            }

            Text {
                visible: panel.hasSelection
                anchors.centerIn: parent
                width: parent.width - 28
                horizontalAlignment: Text.AlignHCenter
                text: panel.valueFor(panel.selected, panel.fmt)
                color: panel.onColor(panel.selected)
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 11
                font.family: "JetBrains Mono"
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }

            // check mark after copying
            Rectangle {
                x: parent.width - width - 10
                y: 10
                width: 26
                height: 26
                radius: 13
                color: Theme.accent
                opacity: panel.copiedFmt !== "" ? 1 : 0
                scale: panel.copiedFmt !== "" ? 1 : 0.3

                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on scale {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutBack
                        easing.overshoot: 3
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: "\uf00c"
                    color: "#0e0e0e"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                }
            }

            MouseArea {
                id: previewMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: panel.hasSelection ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: panel.copyValue(panel.fmt)
                onContainsMouseChanged: panel.tip(containsMouse, "preview")
            }
        }

        // ── pick button ─────────────────────────────────────────────
        Rectangle {
            id: pickBtn
            x: 0
            y: 168
            width: 220
            height: 44
            radius: 22
            color: panel.missing ? Theme.glassTrack : (pickMouse.containsMouse ? Theme.accentHover : Theme.accent)
            scale: pickMouse.pressed ? 0.96 : 1.0

            Behavior on color { ColorAnimation { duration: 160 } }
            Behavior on scale {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutBack
                    easing.overshoot: 2.5
                }
            }

            Text {
                anchors.centerIn: parent
                text: panel.missing ? "\uf071" : "\uf1fb"
                color: panel.missing ? "#ff6b6b" : "#0e0e0e"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 20
                scale: pickMouse.containsMouse ? 1.15 : 1.0

                Behavior on scale {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutBack
                        easing.overshoot: 2.5
                    }
                }
            }

            MouseArea {
                id: pickMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: panel.missing ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: panel.pick()
                onContainsMouseChanged: panel.tip(containsMouse, "pick")
            }
        }

        // ── HEX / RGB / HSL values (click to copy) ──────────────────
        Column {
            id: rows
            x: 240
            y: 0
            width: parent.width - 240
            spacing: 8

            Repeater {
                model: panel.formats

                delegate: Rectangle {
                    id: row

                    required property string modelData

                    readonly property bool isFmt: panel.fmt === modelData
                    readonly property bool hot: rowMouse.containsMouse
                    readonly property bool done: panel.copiedFmt === modelData

                    width: rows.width
                    height: 40
                    radius: 16
                    color: hot ? Theme.glassHover : Theme.glassDark
                    border.width: 1
                    border.color: done ? Theme.accent : (isFmt ? Theme.accent40 : (hot ? "#30ffffff" : "#1affffff"))
                    opacity: panel.hasSelection ? 1 : 0.4

                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 160 } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    Text {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.toUpperCase()
                        color: row.isFmt ? Theme.accent : "#888888"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Text {
                        x: 58
                        width: row.width - 58 - 40
                        anchors.verticalCenter: parent.verticalCenter
                        text: panel.hasSelection ? panel.valueFor(panel.selected, row.modelData) : "\u2014"
                        color: "#ffffff"
                        elide: Text.ElideRight
                        font.family: "JetBrains Mono"
                        font.pixelSize: 13
                    }

                    Text {
                        x: row.width - width - 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.done ? "\uf00c" : "\uf0c5"
                        color: row.done ? Theme.accent : (row.hot ? "#ffffff" : "#666666")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 12

                        Behavior on color { ColorAnimation { duration: 160 } }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        enabled: panel.hasSelection
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.copyValue(row.modelData)
                        onContainsMouseChanged: panel.tip(containsMouse, "row:" + row.modelData)
                    }
                }
            }
        }

        // ── recent colors ───────────────────────────────────────────
        Item {
            id: historyArea
            x: 240
            y: 148
            width: parent.width - 240
            height: 64

            Text {
                visible: panel.history.length === 0
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Picked colors show up here"
                color: "#555555"
                font.family: "JetBrains Mono"
                font.pixelSize: 11
            }

            Flow {
                anchors.fill: parent
                spacing: 6

                Repeater {
                    model: panel.history

                    delegate: Item {
                        id: sw

                        required property string modelData

                        readonly property bool isSelected: modelData === panel.selected
                        readonly property bool hot: swMouse.containsMouse

                        width: 26
                        height: 26

                        // selection ring
                        Rectangle {
                            anchors.centerIn: parent
                            width: 32
                            height: 32
                            radius: 16
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.accent
                            opacity: sw.isSelected ? 1 : 0
                            scale: sw.isSelected ? 1 : 0.7

                            Behavior on opacity { NumberAnimation { duration: 160 } }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.5
                                }
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            radius: 13
                            color: sw.modelData
                            border.width: 1
                            border.color: "#40ffffff"
                            scale: sw.hot ? 1.18 : 1.0

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 160
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 2.5
                                }
                            }
                        }

                        MouseArea {
                            id: swMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    panel.removeColor(sw.modelData);
                                else
                                    panel.selectAndCopy(sw.modelData);
                            }
                            onContainsMouseChanged: panel.tip(containsMouse, "swatch:" + sw.modelData)
                        }
                    }
                }
            }
        }
    }
}