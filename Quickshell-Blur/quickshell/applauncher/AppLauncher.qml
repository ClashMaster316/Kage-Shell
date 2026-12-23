import ".."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    // ── Settings ────────────────────────────────────────────────────
    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/launcher.sh"

    // used for apps that need a terminal (htop, ranger, ...)
    readonly property string terminal: Quickshell.env("TERMINAL") || "kitty"

    // what the "search the web" row opens
    readonly property string searchUrl: "https://duckduckgo.com/?q="

    readonly property int visibleRows: 7     // rows shown before the list scrolls
    readonly property int maxResults: 60

    // emitted when the launcher opens, so shell.qml can close any open popup
    signal opening()

    // ── State ───────────────────────────────────────────────────────
    property bool active: false        // the launcher is open (or opening)
    property bool shown: false         // the window is mapped (stays true while it closes)
    property real progress: 0          // 0 = hidden, 1 = fully open
    property var targetScreen: null    // the monitor it opens on

    property var apps: []              // every launchable app, prepared for searching
    property var usage: ({})           // app id -> launch count
    property string query: ""
    property var results: []           // the rows currently listed
    property int current: 0            // the highlighted row

    // ════════════════════════════════════════════════════════════════
    //  Search helpers (plain functions: no state, easy to test)
    // ════════════════════════════════════════════════════════════════

    // do the letters of q appear in s in order?  ("spt" in "spotify")
    function isSubseq(q, s) {
        let j = 0;
        for (let i = 0; i < s.length && j < q.length; i++) {
            if (s[i] === q[j])
                j++;
        }
        return j === q.length;
    }

    // "visual studio code" -> "vsc"
    function initialsOf(name) {
        return name.split(/[\s\-_.]+/).filter(w => w !== "").map(w => w[0]).join("");
    }

    // how well does an app match the (lowercase, non-empty) query? -1 = not at all
    function scoreOf(app, q, uses) {
        const n = app.nameL;
        let s = -1;

        if (n === q) {
            s = 1000;
        } else if (n.startsWith(q)) {
            s = 900 - Math.min(n.length, 60);
        } else {
            const words = n.split(/[\s\-_.]+/);
            let wordAt = -1;
            for (let i = 0; i < words.length; i++) {
                if (words[i].startsWith(q)) {
                    wordAt = i;
                    break;
                }
            }

            if (wordAt >= 0)
                s = 700 - wordAt * 20;                          // "code" -> "Visual Studio Code"
            else if (initialsOf(n).startsWith(q))
                s = 650;                                        // "vsc"
            else if (n.indexOf(q) >= 0)
                s = 500;                                        // somewhere in the name
            else if (isSubseq(q, n))
                s = 300;                                        // "spt" -> "spotify"
            else if (app.hay.indexOf(q) >= 0)
                s = 150;                                        // keywords / description
        }

        if (s < 0)
            return -1;

        // the apps you launch most float up. The boost is small on purpose: it reorders
        // close matches but can never lift an app above a clearly better match.
        return s + Math.min(uses[app.id] || 0, 30) * 3;
    }

    // a tiny, safe calculator: numbers, + - * / % ^ and parentheses. null = not a calculation.
    function calcValue(src) {
        const s = src.replace(/\s+/g, "");
        if (!/^[0-9+\-*\/%^().]+$/.test(s))
            return null;
        // a bare number (or just a sign) isn't a calculation
        if (!/[+\-*\/%^]/.test(s.replace(/^[+-]/, "")))
            return null;

        let i = 0;

        function primary() {
            if (s[i] === "(") {
                i++;
                const v = expr();
                if (s[i] !== ")")
                    throw new Error("expected )");
                i++;
                return v;
            }
            const m = /^(?:[0-9]+\.?[0-9]*|\.[0-9]+)/.exec(s.slice(i));
            if (!m)
                throw new Error("expected a number");
            i += m[0].length;
            return parseFloat(m[0]);
        }

        function power() {
            const base = primary();
            if (s[i] === "^") {
                i++;
                return Math.pow(base, unary());     // right-associative: 2^3^2 = 2^9
            }
            return base;
        }

        function unary() {
            if (s[i] === "-") {
                i++;
                return -unary();
            }
            if (s[i] === "+") {
                i++;
                return unary();
            }
            return power();
        }

        function term() {
            let v = unary();
            while (s[i] === "*" || s[i] === "/" || s[i] === "%") {
                const op = s[i++];
                const r = unary();
                v = op === "*" ? v * r : (op === "/" ? v / r : v % r);
            }
            return v;
        }

        function expr() {
            let v = term();
            while (s[i] === "+" || s[i] === "-") {
                const op = s[i++];
                const r = term();
                v = op === "+" ? v + r : v - r;
            }
            return v;
        }

        try {
            const v = expr();
            if (i !== s.length || !isFinite(v))
                return null;
            return v;
        } catch (e) {
            return null;
        }
    }

    // whole numbers print exactly; fractions lose float noise (0.1 + 0.2 -> "0.3")
    function formatNumber(v) {
        if (Number.isInteger(v))
            return String(v);
        return String(Number(v.toPrecision(15)));
    }

    // ════════════════════════════════════════════════════════════════
    //  Building the list
    // ════════════════════════════════════════════════════════════════
    function parseUsage(raw) {
        const m = {};
        const lines = raw.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const p = lines[i].split("\t");
            if (p.length === 2 && p[0] !== "")
                m[p[0]] = parseInt(p[1]) || 0;
        }
        return m;
    }

    // collect every launchable app and fetch the launch counts
    function prepare() {
        const list = DesktopEntries.applications.values;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const e = list[i];
            if (e.noDisplay || !e.name)
                continue;
            const generic = e.genericName || "";
            const comment = e.comment || "";
            const words = Array.from(e.keywords || []).join(" ");
            out.push({
                "entry": e,
                "id": e.id,
                "name": e.name,
                "nameL": e.name.toLowerCase(),
                "sub": generic !== "" ? generic : comment,
                "hay": (generic + " " + comment + " " + words).toLowerCase()
            });
        }
        out.sort((a, b) => a.nameL < b.nameL ? -1 : (a.nameL > b.nameL ? 1 : 0));
        apps = out;
        usageProc.running = true;
    }

    function appRow(app) {
        return { "kind": "app", "app": app, "title": app.name, "subtitle": app.sub };
    }

    function search() {
        const q = query.trim().toLowerCase();
        const out = [];

        if (q === "") {
            // nothing typed: the apps you use most, then the rest alphabetically
            const sorted = apps.slice().sort((a, b) => {
                const d = (usage[b.id] || 0) - (usage[a.id] || 0);
                return d !== 0 ? d : (a.nameL < b.nameL ? -1 : 1);
            });
            for (let i = 0; i < sorted.length && i < maxResults; i++)
                out.push(appRow(sorted[i]));
        } else {
            const calc = calcValue(query);
            if (calc !== null) {
                const text = formatNumber(calc);
                out.push({ "kind": "calc", "title": text, "subtitle": query.trim() + "  \u00b7  Enter copies", "text": text });
            }

            const scored = [];
            for (let i = 0; i < apps.length; i++) {
                const s = scoreOf(apps[i], q, usage);
                if (s >= 0)
                    scored.push({ "score": s, "app": apps[i] });
            }
            scored.sort((x, y) => y.score - x.score || (x.app.nameL < y.app.nameL ? -1 : 1));
            for (let i = 0; i < scored.length && i < maxResults; i++)
                out.push(appRow(scored[i].app));

            out.push({
                "kind": "web",
                "title": "Search the web for \u201c" + query.trim() + "\u201d",
                "subtitle": "Opens your browser"
            });
        }

        results = out;
        current = 0;
    }

    onQueryChanged: search()
    onUsageChanged: search()

    // ════════════════════════════════════════════════════════════════
    //  Actions
    // ════════════════════════════════════════════════════════════════
    function iconPath(entry) {
        const name = entry.icon;
        if (!name)
            return "";
        if (name.startsWith("/"))
            return "file://" + name;
        return Quickshell.iconPath(name, true);
    }

    function move(delta) {
        if (results.length === 0)
            return;
        current = (current + delta + results.length) % results.length;
        list.positionViewAtIndex(current, ListView.Contain);
    }

    function launchApp(app) {
        Quickshell.execDetached(["sh", script, "bump", app.id]);
        const e = app.entry;
        if (e.runInTerminal) {
            // execute() doesn't open a terminal for Terminal=true apps, so do it here
            Quickshell.execDetached({
                "command": [terminal, "-e"].concat(Array.from(e.command)),
                "workingDirectory": e.workingDirectory
            });
        } else {
            e.execute();
        }
    }

    function activate(row) {
        if (!row)
            return;
        if (row.kind === "app")
            launchApp(row.app);
        else if (row.kind === "calc")
            Quickshell.execDetached(["wl-copy", row.text]);
        else if (row.kind === "web")
            Quickshell.execDetached(["xdg-open", searchUrl + encodeURIComponent(query.trim())]);
        close();
    }

    function focusedScreen() {
        const mon = Hyprland.focusedMonitor;
        const screens = Quickshell.screens;
        if (mon) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i].name === mon.name)
                    return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    function open() {
        if (active)
            return;
        opening();
        targetScreen = focusedScreen();
        input.text = "";
        query = "";
        prepare();
        search();
        active = true;
        shown = true;
        closeAnim.stop();
        openAnim.restart();
        focusTimer.restart();
    }

    function close() {
        if (!active)
            return;
        active = false;
        openAnim.stop();
        closeAnim.restart();
    }

    function toggle() {
        if (active)
            close();
        else
            open();
    }

    Process {
        id: usageProc
        command: ["sh", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: root.usage = root.parseUsage(this.text)
        }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "progress"
        to: 1
        duration: 260
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "progress"
        to: 0
        duration: 170
        easing.type: Easing.InCubic
        onFinished: root.shown = false
    }

    // the window needs a moment to be mapped before it can take the keyboard
    Timer {
        id: focusTimer
        interval: 40
        onTriggered: input.forceActiveFocus()
    }

    // qs ipc call launcher toggle     (open / close / toggle)
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.open();
        }

        function close(): void {
            root.close();
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Window: a transparent full-screen overlay (so a click outside closes it
    //  and it owns the keyboard), with the launcher card on top
    // ════════════════════════════════════════════════════════════════
    PanelWindow {
        id: win

        visible: root.shown
        screen: root.targetScreen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "app-launcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // blur behind the card only, not the whole dimmed screen
        BackgroundEffect.blurRegion: Region {
            item: card
            radius: card.radius
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        // dim the screen; click outside the card to close
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.5 * Math.min(1, root.progress)

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Rectangle {
            id: card

            readonly property int pad: 12
            readonly property int searchH: 52
            readonly property int rowH: 54
            readonly property int rowGap: 4
            readonly property int rows: Math.min(root.results.length, root.visibleRows)
            readonly property int listH: rows > 0 ? rows * rowH + (rows - 1) * rowGap : 0

            width: 640
            height: pad * 2 + searchH + (rows > 0 ? 10 + listH : 0)
            x: Math.round((parent.width - width) / 2)
            y: Math.round(parent.height * 0.16) - (1 - Math.min(1, root.progress)) * 16
            radius: 24
            color: Theme.glass
            border.width: 1
            border.color: "#30ffffff"
            opacity: Math.min(1, root.progress * 2)
            scale: 0.95 + 0.05 * Math.min(1, root.progress)
            transformOrigin: Item.Top

            // the card grows and shrinks smoothly as the number of results changes
            Behavior on height {
                NumberAnimation {
                    duration: 190
                    easing.type: Easing.OutCubic
                }
            }

            // ── search box ──────────────────────────────────────────
            Rectangle {
                id: searchBox
                x: card.pad
                y: card.pad
                width: card.width - card.pad * 2
                height: card.searchH
                radius: 18
                color: Theme.glassDark
                border.width: 1
                border.color: Theme.accent40

                Text {
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf002"
                    color: Theme.accent
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 16
                }

                TextInput {
                    id: input
                    x: 50
                    width: parent.width - 50 - 64
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true
                    selectByMouse: true
                    color: "#ffffff"
                    selectionColor: Theme.accent
                    selectedTextColor: "#0e0e0e"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 17

                    onTextChanged: root.query = text

                    Keys.onPressed: event => {
                        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                        if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))) {
                            root.move(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))) {
                            root.move(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.activate(root.results[root.current]);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Escape) {
                            if (text !== "")
                                text = "";
                            else
                                root.close();
                            event.accepted = true;
                        }
                    }
                }

                Text {
                    x: 50
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text === ""
                    text: "Search apps"
                    color: "#666666"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 17
                }

                // esc hint (click to close)
                Rectangle {
                    x: parent.width - width - 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 24
                    radius: 8
                    color: escMouse.containsMouse ? Theme.glassHover : Theme.glassHover

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "esc"
                        color: "#888888"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: escMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // ── results ─────────────────────────────────────────────
            ListView {
                id: list
                x: card.pad
                y: card.pad + card.searchH + 10
                width: card.width - card.pad * 2
                height: card.listH
                clip: true
                spacing: card.rowGap
                model: root.results
                currentIndex: root.current
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 170
                highlightResizeDuration: 0

                // the highlight slides from row to row
                highlight: Rectangle {
                    width: list.width
                    height: card.rowH
                    radius: 14
                    color: Theme.glassHover
                    border.width: 1
                    border.color: Theme.accent40
                }

                delegate: Item {
                    id: row

                    required property var modelData
                    required property int index

                    readonly property bool isCurrent: index === root.current
                    readonly property bool isApp: modelData.kind === "app"
                    readonly property string iconSrc: isApp ? root.iconPath(modelData.app.entry) : ""

                    width: list.width
                    height: card.rowH

                    // icon tile
                    Rectangle {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38
                        height: 38
                        radius: 11
                        color: Theme.glassHover

                        Image {
                            id: iconImg
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            visible: status === Image.Ready
                            source: row.iconSrc
                            asynchronous: true
                            cache: true
                            smooth: true
                            fillMode: Image.PreserveAspectFit
                            sourceSize.width: 64
                            sourceSize.height: 64
                        }

                        // no icon: the app's first letter
                        Text {
                            anchors.centerIn: parent
                            visible: row.isApp && iconImg.status !== Image.Ready
                            text: row.isApp ? row.modelData.title.charAt(0).toUpperCase() : ""
                            color: Theme.accent
                            font.family: "JetBrains Mono"
                            font.pixelSize: 16
                            font.weight: Font.Bold
                        }

                        // calculator / web rows
                        Text {
                            anchors.centerIn: parent
                            visible: !row.isApp
                            text: row.modelData.kind === "calc" ? "\uf1ec" : "\uf0ac"
                            color: Theme.accent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 16
                        }
                    }

                    Column {
                        x: 60
                        width: row.width - 60 - 56
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: row.modelData.title
                            color: row.modelData.kind === "calc" ? Theme.accent : "#ffffff"
                            elide: Text.ElideRight
                            font.family: "JetBrains Mono"
                            font.pixelSize: row.modelData.kind === "calc" ? 17 : 14
                            font.weight: Font.DemiBold
                        }

                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: row.modelData.subtitle
                            color: "#888888"
                            elide: Text.ElideRight
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                        }
                    }

                    // "press Enter" hint on the highlighted row
                    Text {
                        x: row.width - width - 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u21b5"
                        color: Theme.accent
                        font.family: "JetBrains Mono"
                        font.pixelSize: 16
                        opacity: row.isCurrent ? 1 : 0

                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: root.current = row.index
                        onClicked: root.activate(row.modelData)
                    }
                }
            }
        }
    }
}
