pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// One place for the accent color. Every file imports this (see qmldir), so changing
// `current` recolors the whole shell at once. The choice is remembered between sessions.
Singleton {
    id: root

    // Pastel accents so the dark text drawn on top of them stays readable.
    readonly property var themes: [
        { "name": "red",    "label": "Red",    "color": "#ff8585" },
        { "name": "yellow", "label": "Yellow", "color": "#ffe27a" },
        { "name": "blue",   "label": "Blue",   "color": "#8ab8ff" },
        { "name": "purple", "label": "Purple", "color": "#c4a1ff" },
        { "name": "orange", "label": "Orange", "color": "#ffb070" },
        { "name": "green",  "label": "Green",  "color": "#8ff0a4" }
    ]

    property string current: "blue"

    readonly property string stateFile: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/quickshell/theme"

    function colorOf(name) {
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].name === name)
                return themes[i].color;
        }
        return "";
    }

    function labelOf(name) {
        for (let i = 0; i < themes.length; i++) {
            if (themes[i].name === name)
                return themes[i].label;
        }
        return "";
    }

    function set(name) {
        if (colorOf(name) === "")
            return;
        current = name;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"", "sh", stateFile, name]);
    }

    // ── Colors used everywhere ──────────────────────────────────────
    readonly property color accent: {
        const c = colorOf(current);
        return c !== "" ? c : "#8ab8ff";
    }

    // lighter, for hovered accent-filled buttons
    readonly property color accentHover: Qt.rgba(accent.r + (1 - accent.r) * 0.3, accent.g + (1 - accent.g) * 0.3, accent.b + (1 - accent.b) * 0.3, 1)

    // the accent at a few fixed opacities (borders, glows, badges)
    readonly property color accent60: Qt.rgba(accent.r, accent.g, accent.b, 0.376)
    readonly property color accent40: Qt.rgba(accent.r, accent.g, accent.b, 0.251)
    readonly property color accent26: Qt.rgba(accent.r, accent.g, accent.b, 0.149)
    readonly property color accent12: Qt.rgba(accent.r, accent.g, accent.b, 0.07)

    // very dark tint of the accent (background of the connected network / device row)
    readonly property color accentDim: Qt.rgba(0.055 + (accent.r - 0.055) * 0.1, 0.055 + (accent.g - 0.055) * 0.1, 0.055 + (accent.b - 0.055) * 0.1, 1)

    // restore the saved theme on start
    Process {
        running: true
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null", "sh", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = this.text.trim();
                if (root.colorOf(t) !== "")
                    root.current = t;
            }
        }
    }
}
