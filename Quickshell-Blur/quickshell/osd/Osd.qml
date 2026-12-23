import ".."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Volume / brightness OSD: a very thin vertical bar on the right edge that slides in
// whenever the volume or the brightness changes, then slides away again.
Scope {
    id: root

    // ── Settings ────────────────────────────────────────────────────
    readonly property int hideDelay: 1400      // ms the OSD stays after the last change
    readonly property int edgeMargin: 14       // gap between the OSD and the screen edge
    readonly property int pollInterval: 250    // ms between brightness checks
    readonly property int barHeight: 130       // length of the bar
    readonly property int barWidth: 6          // thickness of the bar
    readonly property int padding: 8           // half of the popups' padding (16)

    // ── State ───────────────────────────────────────────────────────
    property bool armed: false         // false right after startup / sink change, so nothing pops up by itself
    property bool shown: false         // window is mapped (stays true while it slides out)
    property real progress: 0          // 0 = hidden, 1 = fully in
    property var targetScreen: null

    property string kind: "volume"     // "volume" | "brightness"
    property real level: 0             // 0..1, drives the fill
    property int percent: 0
    property bool muted: false

    onKindChanged: popAnim.restart()
    onMutedChanged: popAnim.restart()

    readonly property string iconGlyph: {
        if (kind === "brightness")
            return "\uf185";
        if (muted || percent <= 0)
            return "\uf026";
        return percent < 50 ? "\uf027" : "\uf028";
    }

    // ════════════════════════════════════════════════════════════════
    //  Showing / hiding
    // ════════════════════════════════════════════════════════════════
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

    function show(k, value, isMuted) {
        kind = k;
        level = Math.max(0, Math.min(1, value));
        percent = Math.round(value * 100);
        muted = isMuted;

        if (!shown)
            targetScreen = focusedScreen();
        shown = true;

        closeAnim.stop();
        if (progress < 1)
            openAnim.restart();
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: root.hideDelay
        onTriggered: {
            openAnim.stop();
            closeAnim.restart();
        }
    }

    // open: one smooth ease out with a soft overshoot (same as the popups)
    NumberAnimation {
        id: openAnim
        target: root
        property: "progress"
        to: 1
        duration: 480
        easing.type: Easing.OutBack
        easing.overshoot: 0.7
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "progress"
        to: 0
        duration: 320
        easing.type: Easing.InOutCubic
        onFinished: root.shown = false
    }

    // ════════════════════════════════════════════════════════════════
    //  Volume (PipeWire)
    // ════════════════════════════════════════════════════════════════
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink ? sink.audio : null

    PwObjectTracker {
        objects: [root.sink]
    }

    function volumeEvent() {
        if (!armed || !audio)
            return;
        show("volume", audio.volume || 0, !!audio.muted);
    }

    // a new default output (headphones connected, ...) reports its volume: don't pop up for that
    onSinkChanged: {
        armed = false;
        armTimer.restart();
    }

    Timer {
        id: armTimer
        interval: 1500
        running: true
        onTriggered: root.armed = true
    }

    Connections {
        target: root.audio
        ignoreUnknownSignals: true

        function onVolumeChanged() {
            root.volumeEvent();
        }

        function onMutedChanged() {
            root.volumeEvent();
        }
    }

    // ════════════════════════════════════════════════════════════════
    //  Brightness (sysfs backlight, checked a few times a second)
    //  Works for keybinds, brightnessctl in a terminal and the control panel slider.
    // ════════════════════════════════════════════════════════════════
    property string blDir: ""
    property real blMax: 0
    property real blLast: -1

    Process {
        id: blFind
        running: true
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -r \"$d/brightness\" ] && { echo \"$d\"; cat \"$d/max_brightness\"; break; }; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split("\n");
                if (p.length >= 2) {
                    root.blMax = parseInt(p[1]) || 0;
                    root.blDir = p[0];
                }
            }
        }
    }

    FileView {
        id: blFile
        path: root.blDir !== "" ? root.blDir + "/brightness" : ""

        onLoaded: {
            const raw = parseInt(text());
            if (isNaN(raw) || root.blMax <= 0)
                return;
            if (root.blLast < 0) {          // first reading: just remember it
                root.blLast = raw;
                return;
            }
            if (raw === root.blLast)
                return;
            root.blLast = raw;
            root.show("brightness", raw / root.blMax, false);
        }
    }

    Timer {
        interval: root.pollInterval
        running: root.blDir !== "" && root.blMax > 0
        repeat: true
        onTriggered: blFile.reload()
    }

    // ════════════════════════════════════════════════════════════════
    //  Window: click-through, centred vertically on the right edge
    // ════════════════════════════════════════════════════════════════
    PanelWindow {
        id: win

        visible: root.shown
        screen: root.targetScreen
        color: "transparent"
        mask: Region {}                         // empty input region: clicks go straight through
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "osd"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Computed by hand because a Region doesn't follow the card's Scale transform
        BackgroundEffect.blurRegion: Region {
            readonly property real sx: 0.25 + 0.75 * Math.max(0, root.progress)
            readonly property real sy: 0.12 + 0.88 * Math.max(0, root.progress)

            x: Math.round(card.x + card.width * (1 - sx))
            y: Math.round(card.y + card.height / 2 * (1 - sy))
            width: Math.round(card.width * sx)
            height: Math.round(card.height * sy)
            radius: Math.round(card.radius * Math.min(sx, sy))
        }

        anchors {
            right: true                         // only one edge: the compositor centres it vertically
        }

        implicitWidth: card.width + root.edgeMargin
        implicitHeight: card.height + 16     // room for the overshoot

        // One card with the icon on top and the bar below, sliding in from beyond the right edge.
        Rectangle {
            id: card

            readonly property int slot: 16      // the icon's square
            readonly property int gap: 8        // between the icon and the bar

            width: slot + root.padding * 2
            height: root.padding * 2 + slot + gap + root.barHeight
            // concentric corners: card radius = inner radius (half the icon slot) + padding
            radius: slot / 2 + root.padding
            color: Theme.glass
            border.width: 1
            border.color: "#30ffffff"

            x: win.implicitWidth - width - root.edgeMargin + (1 - root.progress) * (width + root.edgeMargin)
            y: 8
            opacity: Math.min(1, Math.max(0, root.progress) * 2.5)

            // grows out of the screen edge, like the popups grow out of the pill
            transform: Scale {
                origin.x: card.width
                origin.y: card.height / 2
                xScale: 0.25 + 0.75 * Math.max(0, root.progress)
                yScale: 0.12 + 0.88 * Math.max(0, root.progress)
            }

            // little pop when the icon changes (same as the toggle tiles)
            SequentialAnimation {
                id: popAnim

                NumberAnimation {
                    target: icon
                    property: "scale"
                    to: 1.3
                    duration: 110
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    target: icon
                    property: "scale"
                    to: 1.0
                    duration: 240
                    easing.type: Easing.OutBack
                    easing.overshoot: 3
                }
            }

            Text {
                id: icon
                x: root.padding
                y: root.padding
                width: card.slot
                height: card.slot
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.iconGlyph
                color: root.muted ? "#888888" : Theme.accent
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 14

                Behavior on color {
                    ColorAnimation {
                        duration: 160
                    }
                }
            }

            Rectangle {
                id: track

                // animated level, so the fill glides instead of jumping
                property real shownLevel: root.level

                x: (card.width - width) / 2
                y: root.padding + card.slot + card.gap
                width: root.barWidth
                height: root.barHeight
                radius: width / 2
                color: "#26ffffff"

                Behavior on shownLevel {
                    NumberAnimation {
                        duration: 140
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.max(width, track.shownLevel * track.height)
                    radius: width / 2
                    color: root.muted ? "#666666" : Theme.accent

                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                        }
                    }
                }
            }
        }
    }
}
