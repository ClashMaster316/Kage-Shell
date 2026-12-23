import ".."
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io

Item {
    id: panel
    anchors.fill: parent

    implicitWidth: 380
    implicitHeight: 460

    // ── Settings ────────────────────────────────────────────────────
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/clipboard.sh"
    readonly property int maxEntries: 40      // how many history entries to load

    // Set by shell.qml when this popup loads (used to close the popup after you pick something).
    property var shell: null

    // ── State ───────────────────────────────────────────────────────
    property var allEntries: []               // everything loaded, newest first
    property bool loaded: false
    property bool missing: false              // cliphist isn't installed
    property string filter: "all"             // all | text | link | image
    property bool searchOpen: false
    property string searchText: ""
    property string copiedId: ""              // the entry you just picked
    property bool armed: false                // clear-all is waiting for a second click

    readonly property var counts: {
        const c = {
            "all": allEntries.length,
            "text": 0,
            "link": 0,
            "image": 0
        };
        for (let i = 0; i < allEntries.length; i++) {
            const k = allEntries[i].ekind;
            if (k === "image")
                c.image++;
            else if (k === "link")
                c.link++;
            else
                c.text++;
        }
        return c;
    }

    // the search box pushes everything below it down by its height + the 10px gap
    readonly property real searchExtra: searchBox.height * 46 / 36

    readonly property string emptyKind: {
        if (missing)
            return "missing";
        if (!loaded)
            return "";
        if (allEntries.length === 0)
            return "empty";
        if (view.count === 0)
            return "nomatch";
        return "";
    }

    // ── Logic ───────────────────────────────────────────────────────
    function classify(kind, text) {
        if (kind === "image")
            return "image";
        const t = text.trim();
        if (/^(https?|ftp):\/\/\S+$/i.test(t) || /^www\.\S+\.\S+$/i.test(t))
            return "link";
        if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t))
            return "color";
        return "text";
    }

    // CSS #rrggbbaa -> Qt #aarrggbb
    function swatch(t) {
        const h = t.trim().slice(1);
        return h.length === 8 ? "#" + h.slice(6) + h.slice(0, 6) : "#" + h;
    }

    function parse(raw) {
        const out = [];
        const lines = raw.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line === "")
                continue;
            if (line === "!cliphist") {
                missing = true;
                break;
            }
            const p = line.split("\t");
            if (p.length < 3)
                continue;
            const kind = classify(p[1], p[2]);
            out.push({
                "eid": p[0],
                "ekind": kind,
                "etext": p[2],
                "eextra": p.length > 3 ? p[3] : "",
                "eswatch": kind === "color" ? swatch(p[2]) : ""
            });
        }
        allEntries = out;
        loaded = true;
        rebuild();
    }

    // fill the visible list from allEntries, applying the filter and the search
    function rebuild() {
        view.clear();
        const q = searchText.trim().toLowerCase();
        for (let i = 0; i < allEntries.length; i++) {
            const e = allEntries[i];
            if (filter === "text" && e.ekind !== "text" && e.ekind !== "color")
                continue;
            if ((filter === "link" || filter === "image") && e.ekind !== filter)
                continue;
            if (q !== "" && (e.ekind === "image" || e.etext.toLowerCase().indexOf(q) < 0))
                continue;
            view.append(e);
        }
    }

    function copyEntry(id) {
        copiedId = id;
        Quickshell.execDetached(["sh", script, "copy", id]);
        closeTimer.restart();
    }

    function deleteEntry(id) {
        Quickshell.execDetached(["sh", script, "delete", id]);
        allEntries = allEntries.filter(e => e.eid !== id);
        for (let i = 0; i < view.count; i++) {
            if (view.get(i).eid === id) {
                view.remove(i);
                break;
            }
        }
    }

    // two clicks: the first arms it, the second wipes the whole history
    function clearAll() {
        if (!armed) {
            armed = true;
            disarm.restart();
            return;
        }
        armed = false;
        disarm.stop();
        Quickshell.execDetached(["sh", script, "wipe"]);
        allEntries = [];
        view.clear();
    }

    onFilterChanged: rebuild()
    onSearchTextChanged: rebuild()

    onSearchOpenChanged: {
        if (searchOpen)
            focusTimer.restart();
        else
            field.text = "";
    }

    ListModel {
        id: view
    }

    Process {
        id: listProc
        command: ["sh", panel.script, "list", String(panel.maxEntries)]
        stdout: StdioCollector {
            onStreamFinished: panel.parse(this.text)
        }
    }

    Component.onCompleted: listProc.running = true

    // brief pause so you see the check mark, then the popup closes
    Timer {
        id: closeTimer
        interval: 260
        onTriggered: if (panel.shell)
            panel.shell.activePopup = ""
    }

    Timer {
        id: disarm
        interval: 2500
        onTriggered: panel.armed = false
    }

    Timer {
        id: focusTimer
        interval: 140
        onTriggered: field.forceActiveFocus()
    }

    // ════════════════════════════════════════════════════════════════
    //  Reusable piece
    // ════════════════════════════════════════════════════════════════

    // round icon button for the header
    component RoundButton: Rectangle {
        id: btn

        property string glyph: ""
        property bool active: false      // filled with the accent colour (search open)
        property bool danger: false      // red on hover
        property bool armed: false       // red, shows a check mark (waiting for confirmation)
        readonly property bool hot: btnMouse.containsMouse
        signal clicked

        width: 34
        height: 34
        radius: 17
        color: active ? Theme.accent : (armed ? "#2e1818" : (hot ? Theme.glassHover : Theme.glassDark))
        border.width: 1
        border.color: active ? Theme.accent : (armed ? "#ff6b6b" : (hot ? (danger ? "#60ff6b6b" : Theme.accent60) : "#1affffff"))
        scale: btnMouse.pressed ? 0.92 : 1.0

        Behavior on color {
            ColorAnimation {
                duration: 160
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: 160
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 2.5
            }
        }

        Text {
            anchors.centerIn: parent
            text: btn.armed ? "\uf00c" : btn.glyph
            color: btn.active ? "#0e0e0e" : ((btn.hot || btn.armed) ? (btn.danger ? "#ff6b6b" : Theme.accent) : "#ffffff")
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 13

            Behavior on color {
                ColorAnimation {
                    duration: 160
                }
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Layout
    // ════════════════════════════════════════════════════════════════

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
                text: "Clipboard"
                color: "#ffffff"
                font.family: "JetBrains Mono"
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: panel.allEntries.length > 0
                height: 20
                width: Math.max(20, countText.implicitWidth + 12)
                radius: 10
                color: Theme.accent26

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: panel.allEntries.length
                    color: Theme.accent
                    font.family: "JetBrains Mono"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            RoundButton {
                glyph: "\uf002"
                active: panel.searchOpen
                onClicked: panel.searchOpen = !panel.searchOpen
            }

            RoundButton {
                glyph: "\uf1f8"
                danger: true
                armed: panel.armed
                opacity: panel.allEntries.length > 0 ? 1 : 0.4
                onClicked: if (panel.allEntries.length > 0)
                    panel.clearAll()
            }
        }
    }

    // ── Search (slides open under the header) ───────────────────────
    Item {
        id: searchBox
        x: 0
        y: header.height + 10
        width: parent.width
        height: panel.searchOpen ? 36 : 0
        opacity: panel.searchOpen ? 1 : 0
        clip: true

        Behavior on height {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 180
            }
        }

        Rectangle {
            width: parent.width
            height: 36
            radius: 18
            color: Theme.glassDark
            border.width: 1
            border.color: field.activeFocus ? Theme.accent60 : "#1affffff"

            Behavior on border.color {
                ColorAnimation {
                    duration: 160
                }
            }

            Text {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf002"
                color: field.activeFocus ? Theme.accent : "#888888"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 13

                Behavior on color {
                    ColorAnimation {
                        duration: 160
                    }
                }
            }

            TextInput {
                id: field
                x: 38
                width: parent.width - 38 - 40
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                selectByMouse: true
                color: "#ffffff"
                selectionColor: Theme.accent
                selectedTextColor: "#0e0e0e"
                font.family: "JetBrains Mono"
                font.pixelSize: 13
                onTextChanged: panel.searchText = text
                Keys.onEscapePressed: panel.searchOpen = false
            }

            Text {
                x: 38
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text === ""
                text: "Search"
                color: "#666666"
                font.family: "JetBrains Mono"
                font.pixelSize: 13
            }

            // clear the text
            Rectangle {
                x: parent.width - 30
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text !== ""
                width: 20
                height: 20
                radius: 10
                color: clearTextMouse.containsMouse ? "#26ffffff" : "#14ffffff"

                Text {
                    anchors.centerIn: parent
                    text: "\uf00d"
                    color: "#ffffff"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 9
                }

                MouseArea {
                    id: clearTextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        field.text = "";
                        field.forceActiveFocus();
                    }
                }
            }
        }
    }

    // ── Filter: all / text / links / images ─────────────────────────
    Rectangle {
        id: filterBar
        x: 0
        y: header.height + 10 + panel.searchExtra
        width: parent.width
        height: 34
        radius: 17
        color: Theme.glassDark
        border.width: 1
        border.color: "#1affffff"

        readonly property var items: [
            {
                "key": "all",
                "glyph": "\uf0ca"
            },
            {
                "key": "text",
                "glyph": "\uf031"
            },
            {
                "key": "link",
                "glyph": "\uf0c1"
            },
            {
                "key": "image",
                "glyph": "\uf03e"
            }
        ]
        readonly property real segW: (width - 8) / 4
        readonly property int currentIndex: {
            for (let i = 0; i < items.length; i++) {
                if (items[i].key === panel.filter)
                    return i;
            }
            return 0;
        }

        // sliding highlight
        Rectangle {
            x: 4 + filterBar.currentIndex * filterBar.segW
            y: 3
            width: filterBar.segW
            height: filterBar.height - 6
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
            x: 4
            y: 3

            Repeater {
                model: filterBar.items

                delegate: Item {
                    id: seg

                    required property var modelData
                    required property int index

                    readonly property bool selected: index === filterBar.currentIndex
                    readonly property int n: panel.counts[modelData.key] || 0

                    width: filterBar.segW
                    height: filterBar.height - 6
                    opacity: (n > 0 || modelData.key === "all") ? 1 : 0.4

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 160
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: seg.modelData.glyph
                        color: seg.selected ? "#0e0e0e" : (segMouse.containsMouse ? Theme.accent : "#ffffff")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 14
                        scale: segMouse.containsMouse ? 1.15 : 1.0

                        Behavior on color {
                            ColorAnimation {
                                duration: 160
                            }
                        }
                        Behavior on scale {
                            NumberAnimation {
                                duration: 140
                                easing.type: Easing.OutBack
                            }
                        }
                    }

                    MouseArea {
                        id: segMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.filter = seg.modelData.key
                    }
                }
            }
        }
    }

    // ── List ────────────────────────────────────────────────────────
    Item {
        id: listArea
        x: 0
        y: filterBar.y + filterBar.height + 10
        width: parent.width
        height: parent.height - y

        ListView {
            id: list
            anchors.fill: parent
            clip: true
            spacing: 8
            cacheBuffer: 300
            boundsBehavior: Flickable.StopAtBounds
            model: view

            add: Transition {
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 180
                }
            }

            remove: Transition {
                ParallelAnimation {
                    NumberAnimation {
                        property: "opacity"
                        to: 0
                        duration: 180
                    }
                    NumberAnimation {
                        property: "scale"
                        to: 0.9
                        duration: 180
                    }
                }
            }

            displaced: Transition {
                NumberAnimation {
                    property: "y"
                    duration: 240
                    easing.type: Easing.OutCubic
                }
            }

            delegate: Item {
                id: row

                required property int index
                required property string eid
                required property string ekind
                required property string etext
                required property string eextra
                required property string eswatch

                readonly property bool isImage: ekind === "image"
                readonly property bool hot: hover.hovered
                readonly property bool done: panel.copiedId === eid

                width: list.width
                height: card.height

                Rectangle {
                    id: card

                    width: parent.width
                    height: row.isImage ? 100 : Math.max(52, label.implicitHeight + 24)
                    radius: 16
                    color: row.hot ? Theme.glassHover : Theme.glassDark
                    scale: cardMouse.pressed ? 0.98 : 1.0

                    Behavior on color {
                        ColorAnimation {
                            duration: 140
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 160
                            easing.type: Easing.OutBack
                            easing.overshoot: 2.5
                        }
                    }

                    HoverHandler {
                        id: hover
                    }

                    // click anywhere on the card: copy it back and close
                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.copyEntry(row.eid)
                    }

                    // ── text / link / colour ────────────────────────
                    Rectangle {
                        visible: !row.isImage
                        x: 10
                        y: (card.height - height) / 2
                        width: 32
                        height: 32
                        radius: 10
                        color: Theme.glassHover

                        Rectangle {
                            visible: row.ekind === "color"
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            radius: 9
                            color: row.eswatch
                            border.width: 1
                            border.color: "#40ffffff"
                        }

                        Text {
                            visible: row.ekind !== "color"
                            anchors.centerIn: parent
                            text: row.ekind === "link" ? "\uf0c1" : "\uf031"
                            color: row.ekind === "link" ? Theme.accent : "#aaaaaa"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                        }
                    }

                    Text {
                        id: label
                        visible: !row.isImage
                        x: 54
                        y: Math.round((card.height - height) / 2)
                        width: card.width - 54 - 40
                        text: row.isImage ? "" : row.etext
                        color: "#ffffff"
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font.family: "JetBrains Mono"
                        font.pixelSize: 12
                    }

                    // ── image: thumbnail with rounded corners ───────
                    Item {
                        id: frame
                        visible: row.isImage
                        anchors.fill: parent
                        layer.enabled: row.isImage
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: frameMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                        }

                        Image {
                            anchors.fill: parent
                            source: row.isImage ? "file://" + encodeURI(row.etext) : ""
                            asynchronous: true
                            cache: true
                            smooth: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 600
                            opacity: status === Image.Ready ? 1 : 0
                            scale: row.hot ? 1.05 : 1.0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 280
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 38

                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: "#00000000"
                                }
                                GradientStop {
                                    position: 1.0
                                    color: "#d9000000"
                                }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.margins: 10
                                text: row.eextra.split("|").join("  \u00b7  ")
                                color: "#ffffff"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 11
                            }
                        }
                    }

                    Item {
                        id: frameMask
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false

                        Rectangle {
                            anchors.fill: parent
                            radius: 16
                            color: "black"
                        }
                    }

                    // border (drawn on top so it also frames thumbnails)
                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: "transparent"
                        border.width: row.done ? 2 : 1
                        border.color: row.done ? Theme.accent : (row.hot ? Theme.accent40 : "#1affffff")

                        Behavior on border.color {
                            ColorAnimation {
                                duration: 160
                            }
                        }
                    }

                    // × (shows on hover)
                    Rectangle {
                        x: card.width - width - 10
                        y: row.isImage ? 10 : (card.height - height) / 2
                        width: 24
                        height: 24
                        radius: 12
                        color: row.isImage ? (delMouse.containsMouse ? "#cc000000" : "#99000000") : (delMouse.containsMouse ? "#26ffffff" : "#14ffffff")
                        opacity: (row.hot && !row.done) ? 1 : 0
                        scale: delMouse.pressed ? 0.88 : 1.0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 140
                            }
                        }
                        Behavior on color {
                            ColorAnimation {
                                duration: 140
                            }
                        }
                        Behavior on scale {
                            NumberAnimation {
                                duration: 120
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf014"
                            color: delMouse.containsMouse ? "#ff6b6b" : "#ffffff"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                        }

                        MouseArea {
                            id: delMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.deleteEntry(row.eid)
                        }
                    }

                    // check badge once picked
                    Rectangle {
                        x: card.width - width - 10
                        y: row.isImage ? 10 : (card.height - height) / 2
                        width: 24
                        height: 24
                        radius: 12
                        color: Theme.accent
                        opacity: row.done ? 1 : 0
                        scale: row.done ? 1 : 0.3

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 160
                            }
                        }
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
                            font.pixelSize: 11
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

            Behavior on opacity {
                NumberAnimation {
                    duration: 240
                }
            }
        }

        // ── empty states ────────────────────────────────────────────
        Item {
            anchors.fill: parent
            opacity: panel.emptyKind !== "" ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: 240
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 14

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64
                    height: 64
                    radius: 32
                    color: panel.emptyKind === "missing" ? "#12ff6b6b" : Theme.accent12
                    border.width: 1
                    border.color: panel.emptyKind === "missing" ? "#26ff6b6b" : Theme.accent26

                    Text {
                        anchors.centerIn: parent
                        text: panel.emptyKind === "missing" ? "\uf071" : (panel.emptyKind === "nomatch" ? "\uf002" : "\uf0ea")
                        color: panel.emptyKind === "missing" ? "#ff6b6b" : Theme.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 24
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: panel.emptyKind === "missing" ? "cliphist not found" : (panel.emptyKind === "nomatch" ? "No matches" : "Nothing copied yet")
                    color: "#888888"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                }
            }
        }
    }
}
