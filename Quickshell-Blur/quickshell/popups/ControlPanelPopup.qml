import ".."
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Item {
    id: panel
    anchors.fill: parent

    // From top to bottom: the controls, an optional dropdown (Wi-Fi / Bluetooth), the media card.
    // shell.qml reads implicitHeight, so the popup grows and shrinks with the dropdown.
    implicitWidth: 600
    implicitHeight: mediaY + mediaH

    // ── Layout numbers ──────────────────────────────────────────────
    readonly property int topH: 212          // the two columns of controls
    readonly property int gap: 14
    readonly property int mediaH: 112
    readonly property int maxRows: 5         // dropdown rows shown before it scrolls

    // ── Commands (edit to match your setup) ─────────────────────────
    readonly property var lockCmd: ["loginctl", "lock-session"]
    readonly property var suspendCmd: ["systemctl", "suspend"]
    readonly property var rebootCmd: ["systemctl", "reboot"]
    readonly property var poweroffCmd: ["systemctl", "poweroff"]

    readonly property string wifiScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/wifi.sh"
    readonly property string btScript: Quickshell.env("HOME") + "/.config/quickshell/scripts/bluetooth.sh"

    readonly property string userName: Quickshell.env("USER") || "user"

    // Set by shell.qml when this popup loads. Caffeine and night light live
    // there so they keep running after the popup closes.
    property var shell: null
    readonly property bool caffeine: shell ? shell.caffeine : false
    readonly property bool nightLight: shell ? shell.nightLight : false

    function toggleCaffeine() {
        if (shell)
            shell.caffeine = !shell.caffeine;
    }

    function toggleNightLight() {
        if (shell)
            shell.nightLight = !shell.nightLight;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── Audio (PipeWire) ────────────────────────────────────────────
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    readonly property var spk: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
    readonly property var mic: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
    readonly property real volume: spk ? (spk.volume || 0) : 0
    readonly property bool spkMuted: spk ? !!spk.muted : false
    readonly property bool micMuted: mic ? !!mic.muted : true

    function setVolume(v) {
        if (!spk)
            return;
        spk.volume = v;
        if (v > 0 && spk.muted)
            spk.muted = false;
    }

    function toggleSpkMute() {
        if (spk)
            spk.muted = !spk.muted;
    }

    function toggleMic() {
        if (mic)
            mic.muted = !mic.muted;
    }

    // ── Brightness (brightnessctl) ──────────────────────────────────
    property real brightness: 0.5
    property bool brightnessAvailable: false
    property real pendingBrightness: -1

    Timer {
        id: brightnessThrottle
        interval: 60
        onTriggered: {
            if (panel.pendingBrightness >= 0)
                panel.flushBrightness();
        }
    }

    function setBrightness(v) {
        brightness = v;
        pendingBrightness = v;
        if (!brightnessThrottle.running)
            flushBrightness();
    }

    function flushBrightness() {
        const pct = Math.max(1, Math.round(pendingBrightness * 100));
        Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
        pendingBrightness = -1;
        brightnessThrottle.start();
    }

    Process {
        id: brightnessRead
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split(",");
                if (parts.length >= 4) {
                    panel.brightnessAvailable = true;
                    if (panel.pendingBrightness < 0)
                        panel.brightness = parseInt(parts[3]) / 100;
                }
            }
        }
    }

    // ── Wi-Fi radio (nmcli) ─────────────────────────────────────────
    property bool wifiOn: false
    property string wifiName: ""

    Process {
        id: wifiRead
        command: ["sh", "-c", "nmcli radio wifi; nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | grep '^yes' | head -n1 | cut -d: -f2-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                panel.wifiOn = lines[0] === "enabled";
                panel.wifiName = lines.length > 1 ? lines[1] : "";
            }
        }
    }

    function toggleWifi() {
        wifiOn = !wifiOn;
        Quickshell.execDetached(["nmcli", "radio", "wifi", wifiOn ? "on" : "off"]);
        settleTimer.restart();
    }

    // ── Bluetooth radio (bluetoothctl) ──────────────────────────────
    property bool btOn: false
    property string btName: ""

    Process {
        id: btRead
        command: ["sh", "-c", "bluetoothctl show | grep -q 'Powered: yes' && echo on || echo off; bluetoothctl devices Connected 2>/dev/null | head -n1 | cut -d' ' -f3-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                panel.btOn = lines[0] === "on";
                panel.btName = lines.length > 1 ? lines[1] : "";
            }
        }
    }

    function toggleBluetooth() {
        btOn = !btOn;
        Quickshell.execDetached(["bluetoothctl", "power", btOn ? "on" : "off"]);
        settleTimer.restart();
    }

    // ── Airplane mode (rfkill) ──────────────────────────────────────
    property bool airplane: false

    Process {
        id: airplaneRead
        command: ["sh", "-c", "command -v rfkill >/dev/null || exit 0; n=$(rfkill list all | grep -c 'Soft blocked'); u=$(rfkill list all | grep -c 'Soft blocked: no'); if [ \"$n\" -gt 0 ] && [ \"$u\" -eq 0 ]; then echo on; else echo off; fi"]
        stdout: StdioCollector {
            onStreamFinished: panel.airplane = this.text.trim() === "on"
        }
    }

    function toggleAirplane() {
        airplane = !airplane;
        Quickshell.execDetached(["rfkill", airplane ? "block" : "unblock", "all"]);
        settleTimer.restart();
    }

    // ── Power profile (power-profiles-daemon) ───────────────────────
    property string powerProfile: ""
    property var availableProfiles: []

    Process {
        id: profileRead
        command: ["sh", "-c", "powerprofilesctl list 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const names = [];
                let active = "";
                for (const line of this.text.split("\n")) {
                    const m = line.match(/^([* ]) (\S+):\s*$/);
                    if (m) {
                        names.push(m[2]);
                        if (m[1] === "*")
                            active = m[2];
                    }
                }
                panel.availableProfiles = names;
                panel.powerProfile = active;
            }
        }
    }

    function setProfile(name) {
        powerProfile = name;
        Quickshell.execDetached(["powerprofilesctl", "set", name]);
        settleTimer.restart();
    }

    // ── Battery (UPower) ────────────────────────────────────────────
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBattery: bat ? bat.isLaptopBattery === true : false
    readonly property int batPercent: bat ? Math.round(bat.percentage * 100) : 0
    readonly property bool charging: bat ? bat.state === UPowerDeviceState.Charging : false
    readonly property string batGlyph: batPercent >= 88 ? "\uf240"
        : batPercent >= 63 ? "\uf241"
        : batPercent >= 38 ? "\uf242"
        : batPercent >= 13 ? "\uf243" : "\uf244"

    // ════════════════════════════════════════════════════════════════
    //  Dropdown: Wi-Fi networks / Bluetooth devices
    // ════════════════════════════════════════════════════════════════
    property string openMenu: ""             // "" | "wifi" | "bt"

    property var wifiNets: []
    property bool wifiMissing: false         // NetworkManager isn't installed
    property string wifiPrompt: ""           // the network that is asking for a password
    property string connectingSsid: ""
    property string wifiMsg: ""

    property var btDevs: []
    property bool btMissing: false           // bluetoothctl isn't installed
    property string connectingMac: ""
    property string btMsg: ""

    // the dropdown's size follows whichever list is open; the card remembers its last
    // content size so it can still draw itself while it closes
    readonly property real ddTarget: openMenu === "wifi" ? wifiSection.contentH
        : (openMenu === "bt" ? btSection.contentH : 0)
    property real ddH: ddTarget
    property real ddContentH: 300
    readonly property real ddSpace: ddH + gap * Math.min(1, ddH / 28)
    readonly property real mediaY: topH + gap + ddSpace

    Behavior on ddH {
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutCubic
        }
    }

    onDdTargetChanged: {
        if (ddTarget > 0)
            ddContentH = ddTarget;
    }

    function toggleMenu(name) {
        openMenu = (openMenu === name) ? "" : name;
    }

    onOpenMenuChanged: {
        wifiPrompt = "";
        wifiMsg = "";
        btMsg = "";
        if (openMenu === "wifi")
            refreshWifi(true);
        else if (openMenu === "bt")
            refreshBt(true);
    }

    function refreshWifi(scan) {
        if (scan) {
            Quickshell.execDetached(["sh", wifiScript, "rescan"]);
            wifiAgain.restart();
        }
        wifiList.running = true;
    }

    function refreshBt(scan) {
        if (scan && btOn) {
            Quickshell.execDetached(["sh", btScript, "scan"]);
            btAgain.restart();
        }
        btList.running = true;
    }

    // ── Wi-Fi networks ──────────────────────────────────────────────
    function parseWifi(raw) {
        const out = [];
        wifiMissing = false;
        const lines = raw.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const l = lines[i];
            if (l === "!nmcli") {
                wifiMissing = true;
                continue;
            }
            const p = l.split("\t");
            if (p.length < 5)
                continue;
            out.push({
                "inUse": p[0] === "1",
                "signal": parseInt(p[1]) || 0,
                "secured": p[2] === "1",
                "saved": p[3] === "1",
                "ssid": p.slice(4).join("\t")
            });
        }
        wifiNets = out;
    }

    function runWifi(args, ssid) {
        connectingSsid = ssid;
        wifiPrompt = "";
        wifiAct.command = ["sh", wifiScript].concat(args);
        wifiAct.running = true;
    }

    // click on a network: leave it, join it, or ask for its password first
    function pickWifi(net) {
        if (connectingSsid !== "")
            return;
        wifiMsg = "";
        if (net.inUse)
            runWifi(["disconnect"], net.ssid);
        else if (net.secured && !net.saved)
            wifiPrompt = (wifiPrompt === net.ssid) ? "" : net.ssid;
        else
            runWifi(["connect", net.ssid], net.ssid);
    }

    function joinWifi(ssid, password) {
        if (password === "" || connectingSsid !== "")
            return;
        runWifi(["connect", ssid, password], ssid);
    }

    function wifiFinished(raw) {
        const line = raw.trim();
        connectingSsid = "";
        if (line !== "ok") {
            const reason = line.startsWith("fail ") ? line.substring(5) : "";
            wifiMsg = reason.indexOf("Secrets") >= 0 ? "Wrong password" : "Couldn't connect";
            msgClear.restart();
        }
        wifiList.running = true;
        wifiRead.running = true;
    }

    Process {
        id: wifiList
        command: ["sh", panel.wifiScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: panel.parseWifi(this.text)
        }
    }

    Process {
        id: wifiAct
        stdout: StdioCollector {
            onStreamFinished: panel.wifiFinished(this.text)
        }
    }

    // ── Bluetooth devices ───────────────────────────────────────────
    function parseBt(raw) {
        const out = [];
        btMissing = false;
        const lines = raw.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const l = lines[i];
            if (l === "!bluetoothctl") {
                btMissing = true;
                continue;
            }
            const p = l.split("\t");
            if (p.length < 4)
                continue;
            out.push({
                "mac": p[0],
                "paired": p[1] === "1",
                "connected": p[2] === "1",
                "name": p.slice(3).join("\t")
            });
        }
        btDevs = out;
    }

    // a rough icon from the device's name
    function btGlyph(name) {
        if (/buds|pods|headphone|headset|earbud|earphone|wh-|wf-|soundcore|jabra|bose|airdots/i.test(name))
            return "\uf025";
        if (/keyboard|keychron|keys|k2|k8/i.test(name))
            return "\uf11c";
        if (/mouse|trackpad|trackball|mx master|pointer/i.test(name))
            return "\uf245";
        if (/speaker|soundbar|boom|charge|flip|echo|homepod/i.test(name))
            return "\uf028";
        return "\uf293";
    }

    function runBt(args, mac) {
        connectingMac = mac;
        btAct.command = ["sh", btScript].concat(args);
        btAct.running = true;
    }

    // click on a device: disconnect it, or connect it (pairing first if needed)
    function pickBt(dev) {
        if (connectingMac !== "")
            return;
        btMsg = "";
        runBt([dev.connected ? "disconnect" : "connect", dev.mac], dev.mac);
    }

    function btFinished(raw) {
        const line = raw.trim();
        connectingMac = "";
        if (line !== "ok") {
            btMsg = "Couldn't connect";
            msgClear.restart();
        }
        btList.running = true;
        btRead.running = true;
    }

    Process {
        id: btList
        command: ["sh", panel.btScript, "list"]
        stdout: StdioCollector {
            onStreamFinished: panel.parseBt(this.text)
        }
    }

    Process {
        id: btAct
        stdout: StdioCollector {
            onStreamFinished: panel.btFinished(this.text)
        }
    }

    // scanning finds new things for a few seconds: look again
    Timer {
        id: wifiAgain
        interval: 2500
        onTriggered: wifiList.running = true
    }

    Timer {
        id: btAgain
        interval: 2500
        repeat: true
        property int shots: 0
        onTriggered: {
            btList.running = true;
            shots += 1;
            if (shots >= 5) {
                stop();
                shots = 0;
            }
        }
    }

    // and keep the open list fresh
    Timer {
        interval: 4000
        running: panel.openMenu !== ""
        repeat: true
        onTriggered: {
            if (panel.openMenu === "wifi")
                wifiList.running = true;
            else
                btList.running = true;
        }
    }

    Timer {
        id: msgClear
        interval: 5000
        onTriggered: {
            panel.wifiMsg = "";
            panel.btMsg = "";
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Media (MPRIS)
    // ════════════════════════════════════════════════════════════════
    // the player that is playing, otherwise the first one that has a track
    function pickPlayer() {
        const list = Mpris.players.values;
        let fallback = null;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p.identity === "playerctld")
                continue;
            if (p.isPlaying)
                return p;
            if (fallback === null && (p.trackTitle || "") !== "")
                fallback = p;
        }
        return fallback;
    }

    readonly property var player: pickPlayer()
    readonly property bool hasPlayer: player !== null
    readonly property bool playing: player ? player.isPlaying : false
    readonly property string trackTitle: player ? (player.trackTitle || "") : ""
    readonly property string trackArtist: player ? (player.trackArtist || "") : ""
    readonly property string trackArt: player ? (player.trackArtUrl || "") : ""
    readonly property real trackLen: (player && player.lengthSupported) ? player.length : 0
    readonly property real trackPos: (player && player.positionSupported) ? player.position : 0
    readonly property bool canSeekNow: player ? (player.canSeek && player.positionSupported && player.lengthSupported) : false

    // 3:07 (or 1:03:07)
    function fmtTime(sec) {
        const s = Math.max(0, Math.floor(sec));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = s % 60;
        const mm = (h > 0 && m < 10 ? "0" : "") + m;
        return (h > 0 ? h + ":" : "") + mm + ":" + (r < 10 ? "0" : "") + r;
    }

    // the position isn't pushed by the player: ask for it once a second while playing
    Timer {
        interval: 1000
        running: panel.playing
        repeat: true
        onTriggered: {
            if (panel.player)
                panel.player.positionChanged();
        }
    }

    // ── Refresh ─────────────────────────────────────────────────────
    function refresh() {
        wifiRead.running = true;
        btRead.running = true;
        brightnessRead.running = true;
        airplaneRead.running = true;
        profileRead.running = true;
        if (openMenu === "wifi")
            wifiList.running = true;
        else if (openMenu === "bt")
            btList.running = true;
    }

    Timer {
        id: settleTimer
        interval: 700
        onTriggered: panel.refresh()
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: panel.refresh()
    }

    Component.onCompleted: refresh()

    // ── Hover hint: the name at the top swaps to what you're pointing at ──
    property string hintKey: ""        // what the pointer is over ("" = nothing)
    property string armedKey: ""       // reboot / shutdown waiting for a second click
    property string shownHint: ""      // last non-empty hint, so it can fade out

    function tip(on, key) {
        if (on)
            hintKey = key;
        else if (hintKey === key)
            hintKey = "";
    }

    function setArmed(on, key) {
        if (on)
            armedKey = key;
        else if (armedKey === key)
            armedKey = "";
    }

    readonly property string hintText: {
        switch (hintKey) {
        case "wifi": return "Wi-Fi \u00b7 " + (wifiOn ? (wifiName !== "" ? wifiName : "On") : "Off");
        case "bt": return "Bluetooth \u00b7 " + (btOn ? (btName !== "" ? btName : "On") : "Off");
        case "mic": return "Mic \u00b7 " + (!mic ? "No input" : (micMuted ? "Muted" : "On"));
        case "airplane": return "Airplane \u00b7 " + (airplane ? "On" : "Off");
        case "caffeine": return "Caffeine \u00b7 " + (caffeine ? "On" : "Off");
        case "night": return "Night light \u00b7 " + (nightLight ? "On" : "Off");
        case "volume": return "Volume \u00b7 " + (spkMuted ? "Muted" : Math.round(volume * 100) + "%");
        case "brightness": return "Brightness \u00b7 " + Math.round(brightness * 100) + "%";
        case "saver": return "Power saver";
        case "balanced": return "Balanced";
        case "boost": return "Performance";
        case "lock": return "Lock";
        case "sleep": return "Sleep";
        case "reboot": return armedKey === "reboot" ? "Reboot \u00b7 confirm" : "Reboot";
        case "shutdown": return armedKey === "shutdown" ? "Shut down \u00b7 confirm" : "Shut down";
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

    // Icon-only toggle tile. Left click = clicked(), right click = rightClicked().
    // A tile with a menu shows a little chevron and lights its border while the menu is open.
    component Tile: Rectangle {
        id: tile

        property string glyph: ""
        property bool active: false
        property bool hasMenu: false
        property bool menuOpen: false
        readonly property bool hot: tileMouse.containsMouse
        signal clicked()
        signal rightClicked()

        radius: 16
        color: active ? Theme.accent : (hot ? Theme.glassHover : Theme.glassDark)
        border.width: 1
        border.color: menuOpen ? Theme.accent : (active ? Theme.accent : (hot ? "#30ffffff" : "#1affffff"))
        scale: tileMouse.pressed ? 0.93 : 1.0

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
            id: icon
            anchors.centerIn: parent
            anchors.verticalCenterOffset: tile.hasMenu ? -4 : 0
            text: tile.glyph
            color: tile.active ? "#0e0e0e" : (tile.hot ? Theme.accent : "#ffffff")
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 22

            Behavior on color { ColorAnimation { duration: 160 } }
        }

        // chevron: points down when closed, up when the menu is open
        Text {
            visible: tile.hasMenu
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: "\uf078"
            color: tile.active ? "#0e0e0e" : "#888888"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 8
            rotation: tile.menuOpen ? 180 : 0

            Behavior on rotation {
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.OutBack
                    easing.overshoot: 2
                }
            }
        }

        SequentialAnimation {
            id: pop
            NumberAnimation { target: icon; property: "scale"; to: 1.3; duration: 110; easing.type: Easing.OutCubic }
            NumberAnimation { target: icon; property: "scale"; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 3 }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    tile.rightClicked();
                else
                    tile.clicked();
            }
        }
    }

    // Pill slider: icon on the left, fill grows from it
    component PillSlider: Item {
        id: row

        property string glyph: ""
        property real value: 0
        property bool dim: false
        property real dragValue: 0
        property real shown: sliderMouse.pressed ? dragValue : value
        readonly property bool hot: sliderMouse.containsMouse || sliderMouse.pressed || iconMouse.containsMouse
        signal moved(real amount)
        signal iconClicked()

        height: 42
        opacity: enabled ? 1 : 0.4

        Behavior on shown {
            enabled: !sliderMouse.pressed
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        Rectangle {
            id: track
            anchors.fill: parent
            radius: height / 2
            color: Theme.glassTrack
            border.width: 1
            border.color: row.hot ? "#30ffffff" : "#1affffff"

            Behavior on border.color { ColorAnimation { duration: 160 } }

            // the circle at the left is always there; the rest grows with the value
            Rectangle {
                width: row.height + row.shown * (row.width - row.height)
                height: parent.height
                radius: height / 2
                color: row.dim ? "#555555" : Theme.accent

                Behavior on color { ColorAnimation { duration: 160 } }
            }
        }

        Text {
            x: 0
            width: row.height
            height: row.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: row.glyph
            color: row.dim ? "#ffffff" : "#0e0e0e"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 17
            scale: iconMouse.containsMouse ? 1.15 : 1.0

            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
        }

        MouseArea {
            id: sliderMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            function applyX(mx) {
                const v = Math.max(0, Math.min(1, (mx - row.height / 2) / (row.width - row.height)));
                row.dragValue = v;
                row.moved(v);
            }

            onPressed: mouse => applyX(mouse.x)
            onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
            onWheel: wheel => {
                const v = Math.max(0, Math.min(1, row.value + (wheel.angleDelta.y > 0 ? 0.04 : -0.04)));
                row.moved(v);
            }
        }

        // tap the icon (e.g. to mute)
        MouseArea {
            id: iconMouse
            x: 0
            width: row.height
            height: row.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.iconClicked()
        }
    }

    // Icon-only power button (optionally needs a second click to confirm)
    component PowerButton: Rectangle {
        id: btn

        property string glyph: ""
        property bool confirm: false
        property bool danger: false
        property bool armed: false
        readonly property bool hot: btnMouse.containsMouse
        readonly property color tint: danger ? "#ff6b6b" : Theme.accent
        signal triggered()

        radius: height / 2
        color: armed ? Qt.rgba(tint.r, tint.g, tint.b, 0.18) : (hot ? Theme.glassHover : Theme.glassDark)
        border.width: 1
        border.color: armed ? tint : (hot ? "#30ffffff" : "#1affffff")
        scale: btnMouse.pressed ? 0.93 : 1.0

        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 160 } }
        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 2.5
            }
        }

        Timer {
            id: disarmTimer
            interval: 2500
            onTriggered: btn.armed = false
        }

        Text {
            anchors.centerIn: parent
            text: btn.armed ? "\uf00c" : btn.glyph
            color: (btn.armed || btn.hot) ? btn.tint : "#ffffff"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 18

            Behavior on color { ColorAnimation { duration: 160 } }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (btn.confirm && !btn.armed) {
                    btn.armed = true;
                    disarmTimer.restart();
                } else {
                    btn.armed = false;
                    disarmTimer.stop();
                    btn.triggered();
                }
            }
        }
    }

    // On / off switch for the dropdown headers
    component SwitchToggle: Rectangle {
        id: sw

        property bool on: false
        signal toggled()

        width: 42
        height: 24
        radius: 12
        color: on ? Theme.accent : Theme.glassTrack

        Behavior on color { ColorAnimation { duration: 180 } }

        Rectangle {
            x: sw.on ? sw.width - width - 3 : 3
            y: 3
            width: 18
            height: 18
            radius: 9
            color: sw.on ? "#0e0e0e" : "#888888"

            Behavior on x {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutBack
                    easing.overshoot: 1.6
                }
            }
            Behavior on color { ColorAnimation { duration: 180 } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled()
        }
    }

    // small round icon button (refresh, scan)
    component MiniButton: Rectangle {
        id: mb

        property string glyph: ""
        property bool spinning: false
        signal clicked()

        width: 28
        height: 28
        radius: 14
        color: mbMouse.containsMouse ? Theme.glassHover : Theme.glassHover
        scale: mbMouse.pressed ? 0.9 : 1.0

        Behavior on color { ColorAnimation { duration: 140 } }
        Behavior on scale { NumberAnimation { duration: 120 } }

        Text {
            id: mbIcon
            anchors.centerIn: parent
            text: mb.glyph
            color: mbMouse.containsMouse ? Theme.accent : "#ffffff"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 12

            RotationAnimator on rotation {
                from: 0
                to: 360
                duration: 900
                loops: Animation.Infinite
                running: mb.spinning
            }
        }

        MouseArea {
            id: mbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: mb.clicked()
        }
    }

    // four little bars, like a signal indicator (level 1..4)
    component SignalBars: Item {
        id: bars

        property int level: 0
        property color tint: "#ffffff"

        width: 18
        height: 14

        Repeater {
            model: 4

            delegate: Rectangle {
                required property int index

                x: index * 5
                y: bars.height - height
                width: 3
                height: 4 + index * 3
                radius: 1
                color: index < bars.level ? bars.tint : "#3a3a3a"

                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Top section: two columns (left = who + toggles, right = levels + power)
    // ════════════════════════════════════════════════════════════════
    Item {
        id: layout

        readonly property int leftW: 300
        readonly property int sideGap: 18                    // space on each side of the divider
        readonly property int rightX: leftW + sideGap * 2 + 1

        x: 0
        y: 0
        width: parent.width
        height: panel.topH

        // ── Left column: header + toggles ───────────────────────────
        Column {
            id: leftCol
            x: 0
            y: 0
            width: layout.leftW
            height: layout.height
            spacing: 14

            // header: avatar, name (swaps to a hint on hover), battery
            Item {
                id: header
                width: parent.width
                height: 44

                Rectangle {
                    id: avatar
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 40
                    radius: 20
                    color: Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: panel.userName.charAt(0).toUpperCase()
                        color: "#0e0e0e"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 18
                        font.weight: Font.Bold
                    }
                }

                Item {
                    anchors.left: avatar.right
                    anchors.leftMargin: 12
                    anchors.right: panel.hasBattery ? batChip.left : parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22

                    Text {
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        text: panel.userName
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

                Rectangle {
                    id: batChip
                    visible: panel.hasBattery
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 30
                    width: batRow.implicitWidth + 22
                    radius: 15
                    color: Theme.glassDark
                    border.width: 1
                    border.color: "#1affffff"

                    Row {
                        id: batRow
                        anchors.centerIn: parent
                        spacing: 7

                        Text {
                            visible: panel.charging
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uf0e7"
                            color: Theme.accent
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: panel.batGlyph
                            color: panel.charging ? Theme.accent : (panel.batPercent <= 15 ? "#ff6b6b" : "#ffffff")
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 14
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: panel.batPercent + "%"
                            color: "#ffffff"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            // toggles: 3 x 2, filling the rest of the column
            Grid {
                id: tileGrid
                width: parent.width
                height: leftCol.height - header.height - leftCol.spacing
                columns: 3
                spacing: 10

                readonly property real tileW: (width - 2 * spacing) / 3
                readonly property real tileH: (height - spacing) / 2

                // Wi-Fi: click opens the network list, right-click switches the radio
                Tile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    glyph: "\uf1eb"
                    active: panel.wifiOn
                    hasMenu: true
                    menuOpen: panel.openMenu === "wifi"
                    onClicked: panel.toggleMenu("wifi")
                    onRightClicked: panel.toggleWifi()
                    onHotChanged: panel.tip(hot, "wifi")
                }

                // Bluetooth: click opens the device list, right-click switches the radio
                Tile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    glyph: "\uf293"
                    active: panel.btOn
                    hasMenu: true
                    menuOpen: panel.openMenu === "bt"
                    onClicked: panel.toggleMenu("bt")
                    onRightClicked: panel.toggleBluetooth()
                    onHotChanged: panel.tip(hot, "bt")
                }

                Tile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    glyph: panel.micMuted ? "\uf131" : "\uf130"
                    active: !!panel.mic && !panel.micMuted
                    onClicked: panel.toggleMic()
                    onHotChanged: panel.tip(hot, "mic")
                }

                Tile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    glyph: "\uf072"
                    active: panel.airplane
                    onClicked: panel.toggleAirplane()
                    onHotChanged: panel.tip(hot, "airplane")
                }

                Tile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    glyph: "\uf0f4"
                    active: panel.caffeine
                    onClicked: panel.toggleCaffeine()
                    onHotChanged: panel.tip(hot, "caffeine")
                }

                Tile {
                    width: tileGrid.tileW
                    height: tileGrid.tileH
                    glyph: "\uf186"
                    active: panel.nightLight
                    onClicked: panel.toggleNightLight()
                    onHotChanged: panel.tip(hot, "night")
                }
            }
        }

        // ── Divider (fades out at both ends) ────────────────────────
        Rectangle {
            x: layout.leftW + layout.sideGap
            y: 6
            width: 1
            height: layout.height - 12

            gradient: Gradient {
                GradientStop { position: 0.0; color: "#00ffffff" }
                GradientStop { position: 0.5; color: "#26ffffff" }
                GradientStop { position: 1.0; color: "#00ffffff" }
            }
        }

        // ── Right column: sliders, power profile, power buttons ─────
        Column {
            id: rightCol
            x: layout.rightX
            y: 0
            width: layout.width - layout.rightX
            height: layout.height
            spacing: 14

            // sliders
            Column {
                id: sliders
                width: parent.width
                spacing: 8

                PillSlider {
                    width: parent.width
                    glyph: (panel.spkMuted || panel.volume <= 0) ? "\uf026" : (panel.volume < 0.5 ? "\uf027" : "\uf028")
                    value: panel.volume
                    dim: panel.spkMuted
                    enabled: !!panel.spk
                    onMoved: amount => panel.setVolume(amount)
                    onIconClicked: panel.toggleSpkMute()
                    onHotChanged: panel.tip(hot, "volume")
                }

                PillSlider {
                    width: parent.width
                    glyph: "\uf185"
                    value: panel.brightness
                    enabled: panel.brightnessAvailable
                    onMoved: amount => panel.setBrightness(amount)
                    onHotChanged: panel.tip(hot, "brightness")
                }
            }

            // power profile (icons only)
            Rectangle {
                id: profileBar
                width: parent.width
                height: 40
                radius: 20
                color: Theme.glassDark
                border.width: 1
                border.color: "#1affffff"

                readonly property var profiles: [
                    { "id": "power-saver", "key": "saver",    "glyph": "\uf06c" },
                    { "id": "balanced",    "key": "balanced", "glyph": "\uf24e" },
                    { "id": "performance", "key": "boost",    "glyph": "\uf135" }
                ]
                readonly property int currentIndex: {
                    for (let i = 0; i < profiles.length; i++) {
                        if (profiles[i].id === panel.powerProfile)
                            return i;
                    }
                    return -1;
                }
                readonly property real segW: (width - 8) / 3

                // sliding highlight (with a little overshoot)
                Rectangle {
                    visible: profileBar.currentIndex >= 0
                    x: 4 + Math.max(0, profileBar.currentIndex) * profileBar.segW
                    y: 4
                    width: profileBar.segW
                    height: profileBar.height - 8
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
                    y: 4

                    Repeater {
                        model: profileBar.profiles

                        delegate: Item {
                            id: seg

                            readonly property bool selected: index === profileBar.currentIndex
                            readonly property bool available: panel.availableProfiles.indexOf(modelData.id) >= 0

                            width: profileBar.segW
                            height: profileBar.height - 8
                            opacity: available ? 1 : 0.35

                            Text {
                                anchors.centerIn: parent
                                text: modelData.glyph
                                color: seg.selected ? "#0e0e0e" : (segMouse.containsMouse ? Theme.accent : "#ffffff")
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 16
                                scale: segMouse.containsMouse ? 1.15 : 1.0

                                Behavior on color { ColorAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                            }

                            MouseArea {
                                id: segMouse
                                anchors.fill: parent
                                enabled: seg.available
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.setProfile(modelData.id)
                                onContainsMouseChanged: panel.tip(containsMouse, modelData.key)
                            }
                        }
                    }
                }
            }

            // power buttons: take whatever height is left
            Row {
                width: parent.width
                height: rightCol.height - sliders.height - profileBar.height - 2 * rightCol.spacing
                spacing: 10

                PowerButton {
                    width: (parent.width - 3 * parent.spacing) / 4
                    height: parent.height
                    glyph: "\uf023"
                    onTriggered: {
                        if (panel.shell)
                            panel.shell.lockScreen();
                        else
                            Quickshell.execDetached(panel.lockCmd);
                    }
                    onHotChanged: panel.tip(hot, "lock")
                }

                PowerButton {
                    width: (parent.width - 3 * parent.spacing) / 4
                    height: parent.height
                    glyph: "\uf236"
                    onTriggered: Quickshell.execDetached(panel.suspendCmd)
                    onHotChanged: panel.tip(hot, "sleep")
                }

                PowerButton {
                    width: (parent.width - 3 * parent.spacing) / 4
                    height: parent.height
                    glyph: "\uf021"
                    confirm: true
                    danger: true
                    onTriggered: Quickshell.execDetached(panel.rebootCmd)
                    onHotChanged: panel.tip(hot, "reboot")
                    onArmedChanged: panel.setArmed(armed, "reboot")
                }

                PowerButton {
                    width: (parent.width - 3 * parent.spacing) / 4
                    height: parent.height
                    glyph: "\uf011"
                    confirm: true
                    danger: true
                    onTriggered: Quickshell.execDetached(panel.poweroffCmd)
                    onHotChanged: panel.tip(hot, "shutdown")
                    onArmedChanged: panel.setArmed(armed, "shutdown")
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Dropdown card: slides open under the controls
    // ════════════════════════════════════════════════════════════════
    Item {
        id: dd
        x: 0
        y: panel.topH + panel.gap
        width: parent.width
        height: panel.ddH
        clip: true
        visible: height > 0.5

        Rectangle {
            id: ddCard
            width: parent.width
            height: panel.ddContentH
            radius: 16
            color: Theme.glassDark
            border.width: 1
            border.color: "#1affffff"

            // ── Wi-Fi networks ──────────────────────────────────────
            Item {
                id: wifiSection
                anchors.fill: parent
                opacity: panel.openMenu === "wifi" ? 1 : 0
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: 200 } }

                readonly property bool empty: !panel.wifiOn || panel.wifiMissing || panel.wifiNets.length === 0
                readonly property real listH: empty ? 52 : Math.min(wifiView.contentHeight, panel.maxRows * 40 + (panel.maxRows - 1) * 4)
                readonly property real contentH: 12 + 32 + 10 + listH + 14

                // header: icon, title, refresh, switch
                Item {
                    x: 16
                    y: 12
                    width: parent.width - 32
                    height: 32

                    Rectangle {
                        id: wifiHeadIcon
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 14
                        color: panel.wifiOn ? Theme.accent : Theme.glassTrack

                        Behavior on color { ColorAnimation { duration: 180 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf1eb"
                            color: panel.wifiOn ? "#0e0e0e" : "#888888"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                        }
                    }

                    Column {
                        anchors.left: wifiHeadIcon.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Wi-Fi"
                            color: "#ffffff"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        Text {
                            visible: text !== ""
                            text: panel.wifiMsg !== "" ? panel.wifiMsg : (panel.wifiOn ? panel.wifiName : "Off")
                            color: panel.wifiMsg !== "" ? "#ff6b6b" : "#888888"
                            elide: Text.ElideRight
                            width: 260
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        MiniButton {
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: "\uf021"
                            spinning: wifiList.running
                            onClicked: panel.refreshWifi(true)
                        }

                        SwitchToggle {
                            anchors.verticalCenter: parent.verticalCenter
                            on: panel.wifiOn
                            onToggled: panel.toggleWifi()
                        }
                    }
                }

                ListView {
                    id: wifiView
                    x: 10
                    y: 54
                    width: parent.width - 20
                    height: wifiSection.listH
                    clip: true
                    spacing: 4
                    visible: !wifiSection.empty
                    model: panel.wifiNets
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: net

                        required property var modelData

                        readonly property bool isPrompt: panel.wifiPrompt === modelData.ssid
                        readonly property bool isBusy: panel.connectingSsid === modelData.ssid
                        readonly property int level: modelData.signal >= 75 ? 4 : (modelData.signal >= 50 ? 3 : (modelData.signal >= 25 ? 2 : 1))

                        width: wifiView.width
                        height: 40 + (isPrompt ? 46 : 0)
                        clip: true

                        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        onIsPromptChanged: {
                            if (isPrompt) {
                                pwInput.text = "";
                                pwInput.forceActiveFocus();
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 40
                            radius: 12
                            color: netMouse.containsMouse ? Theme.glassHover : (net.modelData.inUse ? Theme.accentDim : "transparent")
                            border.width: net.modelData.inUse ? 1 : 0
                            border.color: Theme.accent40

                            Behavior on color { ColorAnimation { duration: 140 } }

                            SignalBars {
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                level: net.level
                                tint: net.modelData.inUse ? Theme.accent : "#ffffff"
                            }

                            Text {
                                x: 46
                                width: parent.width - 46 - 80
                                anchors.verticalCenter: parent.verticalCenter
                                text: net.modelData.ssid
                                color: net.modelData.inUse ? Theme.accent : "#ffffff"
                                elide: Text.ElideRight
                                font.family: "JetBrains Mono"
                                font.pixelSize: 13
                                font.weight: net.modelData.inUse ? Font.DemiBold : Font.Normal
                            }

                            // lock for secured networks
                            Text {
                                x: parent.width - 66
                                anchors.verticalCenter: parent.verticalCenter
                                visible: net.modelData.secured && !net.isBusy && !net.modelData.inUse
                                text: "\uf023"
                                color: "#777777"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            // connected: check mark
                            Text {
                                x: parent.width - 32
                                anchors.verticalCenter: parent.verticalCenter
                                visible: net.modelData.inUse && !net.isBusy
                                text: "\uf00c"
                                color: Theme.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                            }

                            // connecting: spinner
                            Text {
                                x: parent.width - 32
                                anchors.verticalCenter: parent.verticalCenter
                                visible: net.isBusy
                                text: "\uf110"
                                color: Theme.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13

                                RotationAnimator on rotation {
                                    from: 0
                                    to: 360
                                    duration: 900
                                    loops: Animation.Infinite
                                    running: net.isBusy
                                }
                            }

                            MouseArea {
                                id: netMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.pickWifi(net.modelData)
                            }
                        }

                        // password for a new secured network
                        Rectangle {
                            y: 44
                            width: parent.width
                            height: 40
                            radius: 12
                            color: "#0e0e0e"
                            border.width: 1
                            border.color: pwInput.activeFocus ? Theme.accent60 : "#1affffff"

                            TextInput {
                                id: pwInput
                                x: 14
                                width: parent.width - 14 - 84
                                anchors.verticalCenter: parent.verticalCenter
                                clip: true
                                echoMode: TextInput.Password
                                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                color: "#ffffff"
                                selectionColor: Theme.accent
                                selectedTextColor: "#0e0e0e"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 13

                                onAccepted: panel.joinWifi(net.modelData.ssid, text)
                                Keys.onEscapePressed: panel.wifiPrompt = ""
                            }

                            Text {
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                visible: pwInput.text === ""
                                text: "Password"
                                color: "#666666"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 13
                            }

                            Rectangle {
                                x: parent.width - width - 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 66
                                height: 28
                                radius: 14
                                color: joinMouse.containsMouse ? Theme.accentHover : Theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "Join"
                                    color: "#0e0e0e"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: joinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.joinWifi(net.modelData.ssid, pwInput.text)
                                }
                            }
                        }
                    }
                }

                Text {
                    x: 16
                    y: 54
                    width: parent.width - 32
                    height: 52
                    visible: wifiSection.empty
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: panel.wifiMissing ? "NetworkManager not found" : (!panel.wifiOn ? "Wi-Fi is off" : "Looking for networks\u2026")
                    color: "#777777"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                }
            }

            // ── Bluetooth devices ───────────────────────────────────
            Item {
                id: btSection
                anchors.fill: parent
                opacity: panel.openMenu === "bt" ? 1 : 0
                visible: opacity > 0.01

                Behavior on opacity { NumberAnimation { duration: 200 } }

                readonly property bool empty: !panel.btOn || panel.btMissing || panel.btDevs.length === 0
                readonly property real listH: empty ? 52 : Math.min(btView.contentHeight, panel.maxRows * 40 + (panel.maxRows - 1) * 4)
                readonly property real contentH: 12 + 32 + 10 + listH + 14

                Item {
                    x: 16
                    y: 12
                    width: parent.width - 32
                    height: 32

                    Rectangle {
                        id: btHeadIcon
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 14
                        color: panel.btOn ? Theme.accent : Theme.glassTrack

                        Behavior on color { ColorAnimation { duration: 180 } }

                        Text {
                            anchors.centerIn: parent
                            text: "\uf293"
                            color: panel.btOn ? "#0e0e0e" : "#888888"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 13
                        }
                    }

                    Column {
                        anchors.left: btHeadIcon.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "Bluetooth"
                            color: "#ffffff"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        Text {
                            visible: text !== ""
                            text: panel.btMsg !== "" ? panel.btMsg : (panel.btOn ? panel.btName : "Off")
                            color: panel.btMsg !== "" ? "#ff6b6b" : "#888888"
                            elide: Text.ElideRight
                            width: 260
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        // look for new devices
                        MiniButton {
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: "\uf002"
                            spinning: btAgain.running
                            onClicked: panel.refreshBt(true)
                        }

                        SwitchToggle {
                            anchors.verticalCenter: parent.verticalCenter
                            on: panel.btOn
                            onToggled: panel.toggleBluetooth()
                        }
                    }
                }

                ListView {
                    id: btView
                    x: 10
                    y: 54
                    width: parent.width - 20
                    height: btSection.listH
                    clip: true
                    spacing: 4
                    visible: !btSection.empty
                    model: panel.btDevs
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: dev

                        required property var modelData

                        readonly property bool isBusy: panel.connectingMac === modelData.mac

                        width: btView.width
                        height: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: devMouse.containsMouse ? Theme.glassHover : (dev.modelData.connected ? Theme.accentDim : "transparent")
                            border.width: dev.modelData.connected ? 1 : 0
                            border.color: Theme.accent40

                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                x: 14
                                width: 20
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignHCenter
                                text: panel.btGlyph(dev.modelData.name)
                                color: dev.modelData.connected ? Theme.accent : (dev.modelData.paired ? "#ffffff" : "#888888")
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                            }

                            Text {
                                x: 46
                                width: parent.width - 46 - 56
                                anchors.verticalCenter: parent.verticalCenter
                                text: dev.modelData.name
                                color: dev.modelData.connected ? Theme.accent : (dev.modelData.paired ? "#ffffff" : "#aaaaaa")
                                elide: Text.ElideRight
                                font.family: "JetBrains Mono"
                                font.pixelSize: 13
                                font.weight: dev.modelData.connected ? Font.DemiBold : Font.Normal
                            }

                            // connected: check mark
                            Text {
                                x: parent.width - 32
                                anchors.verticalCenter: parent.verticalCenter
                                visible: dev.modelData.connected && !dev.isBusy
                                text: "\uf00c"
                                color: Theme.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                            }

                            // not paired yet: a plus (click pairs it)
                            Text {
                                x: parent.width - 32
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !dev.modelData.paired && !dev.isBusy
                                text: "\uf067"
                                color: devMouse.containsMouse ? Theme.accent : "#666666"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            // working: spinner
                            Text {
                                x: parent.width - 32
                                anchors.verticalCenter: parent.verticalCenter
                                visible: dev.isBusy
                                text: "\uf110"
                                color: Theme.accent
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13

                                RotationAnimator on rotation {
                                    from: 0
                                    to: 360
                                    duration: 900
                                    loops: Animation.Infinite
                                    running: dev.isBusy
                                }
                            }

                            MouseArea {
                                id: devMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.pickBt(dev.modelData)
                            }
                        }
                    }
                }

                Text {
                    x: 16
                    y: 54
                    width: parent.width - 32
                    height: 52
                    visible: btSection.empty
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: panel.btMissing ? "bluetoothctl not found" : (!panel.btOn ? "Bluetooth is off" : "No devices yet \u00b7 press search")
                    color: "#777777"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 12
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Media card: blurred cover art as the background
    // ════════════════════════════════════════════════════════════════
    Item {
        id: media
        x: 0
        y: panel.mediaY
        width: parent.width
        height: panel.mediaH

        // base color (also what you see when there's no art)
        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Theme.glassDark
        }

        // the cover art again, blurred and darkened, rounded by the mask
        Image {
            id: artBg
            anchors.fill: parent
            visible: false
            source: panel.trackArt
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: 400
            sourceSize.height: 400
        }

        // The blur grows past the item's edges (auto padding), which throws off a mask applied
        // in the same effect. So the blur is drawn inside a frame, and the frame is masked.
        Item {
            id: artFrame
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mediaMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            MultiEffect {
                anchors.fill: parent
                source: artBg
                opacity: artBg.status === Image.Ready ? 1 : 0
                blurEnabled: true
                blurMax: 64
                blur: 1.0
                brightness: -0.38
                saturation: 0.25

                Behavior on opacity { NumberAnimation { duration: 500 } }
            }
        }

        Item {
            id: mediaMask
            anchors.fill: parent
            layer.enabled: true
            visible: false

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: "black"
            }
        }

        // darker on the left where the text sits
        Rectangle {
            anchors.fill: parent
            radius: 16
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "#990e0e0e" }
                GradientStop { position: 1.0; color: "#4d0e0e0e" }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: "transparent"
            border.width: 1
            border.color: "#1affffff"
        }

        // ── cover ───────────────────────────────────────────────────
        Item {
            id: cover
            x: 12
            y: 12
            width: 88
            height: 88
            scale: panel.hasPlayer ? 1.0 : 0.9
            opacity: panel.hasPlayer ? 1 : 0.5

            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 300 } }

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: Theme.glassHover
            }

            Item {
                anchors.fill: parent
                visible: coverImg.status === Image.Ready
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: coverMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Image {
                    id: coverImg
                    anchors.fill: parent
                    source: panel.trackArt
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    sourceSize.width: 256
                    sourceSize.height: 256
                }
            }

            Item {
                id: coverMask
                anchors.fill: parent
                layer.enabled: true
                visible: false

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: "black"
                }
            }

            // no art: a music note
            Text {
                anchors.centerIn: parent
                visible: coverImg.status !== Image.Ready
                text: "\uf001"
                color: "#555555"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 30
            }

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: "transparent"
                border.width: 1
                border.color: "#30ffffff"
            }
        }

        // ── nothing is playing ──────────────────────────────────────
        Text {
            x: 112
            anchors.verticalCenter: parent.verticalCenter
            visible: !panel.hasPlayer
            text: "Nothing playing"
            color: "#777777"
            font.family: "JetBrains Mono"
            font.pixelSize: 14
        }

        // ── title, artist, progress ─────────────────────────────────
        Item {
            id: info
            x: 112
            y: 0
            width: parent.width - 112 - 150
            height: parent.height
            visible: panel.hasPlayer

            Text {
                y: 18
                width: parent.width
                text: panel.trackTitle !== "" ? panel.trackTitle : "Unknown title"
                color: "#ffffff"
                elide: Text.ElideRight
                font.family: "JetBrains Mono"
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }

            Text {
                y: 42
                width: parent.width
                text: panel.trackArtist
                color: "#c4c4c4"
                elide: Text.ElideRight
                font.family: "JetBrains Mono"
                font.pixelSize: 12
            }

            // progress: time, bar, time (click or drag to seek)
            Item {
                id: progress
                y: 70
                width: parent.width
                height: 22
                visible: panel.trackLen > 0

                readonly property real frac: panel.trackLen > 0 ? Math.max(0, Math.min(1, panel.trackPos / panel.trackLen)) : 0

                Text {
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.fmtTime(panel.trackPos)
                    color: "#b4b4b4"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                }

                Text {
                    x: parent.width - width
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.fmtTime(panel.trackLen)
                    color: "#b4b4b4"
                    font.family: "JetBrains Mono"
                    font.pixelSize: 10
                }

                Item {
                    id: barArea
                    x: 38
                    width: parent.width - 76
                    height: parent.height

                    Rectangle {
                        id: barTrack
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: seekMouse.containsMouse || seekMouse.pressed ? 6 : 4
                        radius: height / 2
                        color: "#33ffffff"

                        Behavior on height { NumberAnimation { duration: 140 } }

                        Rectangle {
                            width: Math.max(barTrack.height, progress.frac * parent.width)
                            height: parent.height
                            radius: height / 2
                            color: Theme.accent
                        }
                    }

                    // the knob only shows while you point at the bar
                    Rectangle {
                        x: progress.frac * (barArea.width - width)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: "#ffffff"
                        opacity: (seekMouse.containsMouse || seekMouse.pressed) && panel.canSeekNow ? 1 : 0

                        Behavior on opacity { NumberAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: seekMouse
                        anchors.fill: parent
                        enabled: panel.canSeekNow
                        hoverEnabled: true
                        cursorShape: panel.canSeekNow ? Qt.PointingHandCursor : Qt.ArrowCursor

                        function seekTo(mx) {
                            const f = Math.max(0, Math.min(1, mx / width));
                            panel.player.position = f * panel.trackLen;
                        }

                        onPressed: mouse => seekTo(mouse.x)
                        onPositionChanged: mouse => { if (pressed) seekTo(mouse.x); }
                    }
                }
            }
        }

        // ── controls ────────────────────────────────────────────────
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            visible: panel.hasPlayer

            // previous
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                radius: 17
                color: prevMouse.containsMouse ? "#40ffffff" : "#26ffffff"
                opacity: (panel.player && panel.player.canGoPrevious) ? 1 : 0.35
                scale: prevMouse.pressed ? 0.9 : 1.0

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

                Text {
                    anchors.centerIn: parent
                    text: "\uf048"
                    color: "#ffffff"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                }

                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (panel.player && panel.player.canGoPrevious) panel.player.previous()
                }
            }

            // play / pause
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 46
                height: 46
                radius: 23
                color: playMouse.containsMouse ? Theme.accentHover : Theme.accent
                scale: playMouse.pressed ? 0.92 : 1.0

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on scale {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutBack
                        easing.overshoot: 2.5
                    }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: panel.playing ? 0 : 1
                    text: panel.playing ? "\uf04c" : "\uf04b"
                    color: "#0e0e0e"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 16
                }

                MouseArea {
                    id: playMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (panel.player) panel.player.togglePlaying()
                }
            }

            // next
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                radius: 17
                color: nextMouse.containsMouse ? "#40ffffff" : "#26ffffff"
                opacity: (panel.player && panel.player.canGoNext) ? 1 : 0.35
                scale: nextMouse.pressed ? 0.9 : 1.0

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

                Text {
                    anchors.centerIn: parent
                    text: "\uf051"
                    color: "#ffffff"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 12
                }

                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (panel.player && panel.player.canGoNext) panel.player.next()
                }
            }
        }
    }
}
