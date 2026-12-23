<div align="center">

# 🐚 Kage Shell ✨

### A complete desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org) and QML

![Hyprland](https://img.shields.io/badge/Hyprland-0.55%2B-58E1FF?style=for-the-badge&logo=hyprland&logoColor=black)
![Quickshell](https://img.shields.io/badge/Quickshell-QML-41CD52?style=for-the-badge&logo=qt&logoColor=white)
![Wayland](https://img.shields.io/badge/Wayland-FFBC00?style=for-the-badge&logo=wayland&logoColor=black)
![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?style=for-the-badge&logo=arch-linux&logoColor=white)

</div>

🧩 It replaces the usual stack of **bar, notification daemon, app launcher, lock screen, OSD** and a pile of helper scripts with a single, consistent, themeable config.


https://github.com/user-attachments/assets/1422a0a4-aeaf-4723-a926-67fa4e1a77f9

---

## 📑 Contents

- [✨ Features](#-features)
- [📋 Requirements](#-requirements)
- [📦 Installation](#-installation)
- [🧊 Blur version](#-blur-version)
- [💊 Expanding Pill Mode](#-expanding-pill-mode)
- [🎮 Usage](#-usage)
- [🔩 Configuration](#-configuration)
- [🔒 Lock screen safety](#-lock-screen-safety)
- [🩺 Troubleshooting](#-troubleshooting)
- [📁 Project structure](#-project-structure)
- [🚨 Disclaimer](#-disclaimer)
- [🙏 Credits](#-credits)
- [📜 License](#-license)

---

## ✨ Features

> [!TIP]
> **New:** the pill itself can now expand to show each page, instead of opening a separate popup. See [Expanding Pill Mode](#-expanding-pill-mode).

### 🕐 Bar

- 🕐 A floating clock pill at the top of the screen expands on hover into quick actions: calendar, control panel, wallpaper, notifications, screenshot, clipboard and color picker.
- 🟢 A workspace pill shows one shape per workspace (1-5 always visible, 6-10 only while they hold windows). Click to switch.
- 🪟 Popups grow out of the pill and slide past each other when you switch between them. Click outside to close.

### 🧰 Control Panel

- 📶 Wi-Fi and Bluetooth toggles with network and device lists: scan, connect (asks for a password when needed) and disconnect.
- ✈️ Airplane mode, Caffeine (blocks idling) and Night light.
- 🔊 Volume, microphone and brightness sliders, power profile switcher and battery status.
- 🎵 Media card with blurred cover art (any MPRIS player).
- ⏻ Lock, suspend, reboot and power off buttons.

### 🚀 App Launcher

- 🔍 Fuzzy app search, ranked by how often you launch each app.
- 🧮 Built-in calculator (press Enter to copy the result) and a "search the web" fallback.
- 💻 Terminal apps open in your `$TERMINAL`.

### 🔔 Notifications

- 📬 Built-in notification server (no `mako` or `dunst` needed) with history, action buttons, images, urgency and a badge on the bar.

### 📸 Screenshots and Screen Recording

- ✂️ Capture a region, window or full screen, then copy and/or save it. Optional annotation, cursor capture and countdown timer.
- 🎥 Screen or region recording with one-click stop.

### 📋 Clipboard History

- 🗂️ Text and image history with search, re-copy, delete and wipe.

### 🎨 Color Picker

- 🌈 Pick any color on screen, copy it as HEX, RGB or HSL, and keep a history of the last 20 colors.

### 🌆 Wallpapers and Theming

- 🖼️ Thumbnail grid of `~/Pictures/Wallpapers` with random pick, restored automatically at login.
- 🎨 Six accent colors (red, yellow, blue, purple, orange, green) that recolor the whole shell and are remembered between sessions.

### 🔒 Lock Screen

- 🛡️ Native Wayland session lock on every monitor, with your wallpaper, avatar (`~/.face`), battery and a password prompt.

### 🔊 OSD

- 📊 A slim bar on the right edge slides in whenever volume or brightness changes, including changes made from keybinds.

---

## 📋 Requirements

- 🐧 Arch Linux (other distros work if you install the equivalent packages)
- 🪟 Hyprland **0.55 or newer**
- 🔧 systemd (for `loginctl` and `systemctl`) and PipeWire

> [!IMPORTANT]
> Hyprland older than 0.55 won't work. Workspace switching depends on the new Lua dispatcher syntax (`hl.dsp.focus(...)`).

---

## 📦 Installation

### 1️⃣ Install packages

Everything is in the official repositories, so **no AUR helper is needed**.

```bash
sudo pacman -S --needed \
  quickshell hyprland \
  qt6-declarative qt6-wayland qt6-svg qt6-imageformats \
  ttf-jetbrains-mono ttf-jetbrains-mono-nerd \
  pipewire pipewire-pulse wireplumber upower \
  networkmanager bluez bluez-utils brightnessctl power-profiles-daemon \
  wl-clipboard cliphist xdg-utils \
  grim slurp jq wf-recorder satty libnotify \
  hyprpicker awww gammastep \
  kitty git
```

| Package | Used for |
| --- | --- |
| `quickshell`, `qt6-*` | Shell runtime and QML modules |
| `ttf-jetbrains-mono`, `ttf-jetbrains-mono-nerd` | Text and icon glyphs (both are required) |
| `pipewire`, `wireplumber` | Volume and microphone control |
| `upower` | Battery state |
| `networkmanager` | Wi-Fi (`nmcli`) |
| `bluez`, `bluez-utils` | Bluetooth (`bluetoothctl`) |
| `brightnessctl` | Brightness slider and OSD |
| `power-profiles-daemon` | Power profile switcher |
| `wl-clipboard`, `cliphist`, `xdg-utils` | Clipboard history |
| `grim`, `slurp`, `jq`, `wf-recorder`, `satty`, `libnotify` | Screenshots, recording, annotation and notifications |
| `hyprpicker` | Color picker |
| `awww` | Wallpaper daemon (`swww`, `hyprpaper` and `swaybg` also work) |
| `gammastep` | Night light |
| `kitty` | Default terminal for terminal apps (override with `$TERMINAL`) |

> [!TIP]
> Optional: install `hypridle` if you want the screen to lock automatically on idle or suspend.

### 2️⃣ Enable services

```bash
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon upower
systemctl --user enable --now pipewire pipewire-pulse wireplumber
```

### 3️⃣ Install the config

The scripts expect the shell to live in `~/.config/quickshell`.

First, clone the repository:

```bash
git clone https://github.com/ClashMaster316/Kage-Shell.git ~/Kage-Shell
```

Once that succeeds, back up any existing config and copy in the new one:

```bash
# back up any existing config first
[ -e ~/.config/quickshell ] && mv ~/.config/quickshell ~/.config/quickshell.bak-$(date +%s)

mkdir -p ~/.config
cp -r ~/Kage-Shell/quickshell ~/.config
```

Put some images in `~/Pictures/Wallpapers` (png, jpg, webp, bmp or gif) for the wallpaper popup.

### 4️⃣ Start it

Run `qs` in a terminal to try it. Quickshell **reloads automatically** when you edit a file.

To start it with Hyprland and bind keys, add these to your Hyprland config.

**Lua (Hyprland 0.55+):**

```lua
hl.on("hyprland.start", function()
  hl.exec_cmd("qs")
end)

hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind("SUPER + L", hl.dsp.exec_cmd("qs ipc call lock lock"))
```

Stop the shell with `qs kill`.

---


## 💊 Expanding Pill Mode

> [!WARNING]
> This `shell.qml` is made for the standard version. Using it with the blur version removes the blur from the two pills.

By default, popups grow out of the clock pill. With this alternative `shell.qml`, **the pill itself expands** and shows the page inside it. This step is optional and comes after [installation](#-installation).


https://github.com/user-attachments/assets/302f30f6-68dd-41b0-b5c5-ea02a2edfc7d


**1. Back up the current file:**

```bash
cp ~/.config/quickshell/shell.qml ~/.config/quickshell/shell.qml.bak
```

**2. Open it in your editor:**

```bash
nvim ~/.config/quickshell/shell.qml
```

**3. Replace its entire contents** with the code below, then save. Quickshell reloads automatically.

<details>
<summary>📋 <b>Click to expand the full <code>shell.qml</code></b></summary>

```qml
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "applauncher"
import "lockscreen"
import "osd"

ShellRoot {
    // is the popup window mapped

    id: root

    // ── Popup state ─────────────────────────────────────────────────
    property string activePopup: ""
    // popup the user wants open ("" = none)
    property string shownPopup: ""
    // popup whose content is on screen (kept alive while closing)
    property bool popupVisible: false
    // Horizontal page transition between popups
    property string previousPopup: ""
    // content size of the page that is sliding out (kept so it doesn't get re-laid-out while the card resizes)
    property int prevPageW: 300
    property int prevPageH: 260
    // the page that is sliding out
    property int switchDirection: 1
    // 1 = new page enters from the right, -1 = from the left
    property real pageProgress: 1
    // 0 -> 1 while the pages slide
    property bool switchingPopup: false
    // true while the island is changing size; turns its size animations on
    property bool morphing: false
    // ── State that must outlive the popups ──────────────────────────
    // Control panel
    property bool caffeine: false
    property bool nightLight: false
    // Screenshot options
    property bool shotCopy: true
    property bool shotSave: true
    property bool shotEdit: false
    property bool shotCursor: false
    property int shotDelay: 0
    // Color picker: what a pick copies to the clipboard (hex | rgb | hsl)
    property string colorFormat: "hex"
    // ── Popup look (one place for every popup) ──────────────────────
    // Space between the card edge and the popup content
    readonly property int popupPadding: 16
    // Corner radius of the blocks sitting in the corners of the content
    readonly property int popupInnerRadius: 16
    // Concentric corners: outer radius = inner radius + padding
    readonly property int popupRadius: popupInnerRadius + popupPadding
    // ── Settings ────────────────────────────────────────────────────
    // Night light command. Needs a program that keeps running while it's active.
    // hyprsunset alternative: ["hyprsunset", "-t", "4000"]
    readonly property var nightLightCmd: ["gammastep", "-O", "4000"]
    // Re-apply the last wallpaper picked in the wallpaper popup when the shell starts.
    // Set to false if something else already sets your wallpaper at login.
    readonly property bool restoreWallpaper: true
    // Remember everything you copy (needs cliphist + wl-clipboard).
    // Set to false if you already run "wl-paste --watch cliphist store" yourself.
    readonly property bool watchClipboard: true
    // Close the open popup when you click anywhere outside it (Hyprland).
    // Also gives the popup a chance at keyboard input. Set to false to turn it off.
    readonly property bool closeOnOutsideClick: true
    // How many notifications to keep in the list (oldest are dropped first)
    readonly property int maxNotifications: 50
    // Popups that read shared state or close themselves get a reference to root
    readonly property var shellPopups: ["control-panel", "notifications", "screenshot", "clipboard", "color-picker"]
    // Notification list (the server below fills it)
    property alias notifFeed: feedModel
    readonly property int notifCount: feedModel.count

    function lockScreen() {
        activePopup = "";
        lockscreen.lock();
    }

    // ── Popups ──────────────────────────────────────────────────────
    function togglePopup(actionId) {
        activePopup = (activePopup === actionId) ? "" : actionId;
    }

    // position in the pill; decides which way pages slide
    function popupIndex(id) {
        const ids = ["calendar", "control-panel", "wallpaper", "notifications", "screenshot", "clipboard", "color-picker"];
        return ids.indexOf(id);
    }

    function popupSource(id) {
        switch (id) {
        case "calendar":
            return Qt.resolvedUrl("popups/CalendarPopup.qml");
        case "control-panel":
            return Qt.resolvedUrl("popups/ControlPanelPopup.qml");
        case "wallpaper":
            return Qt.resolvedUrl("popups/WallpaperPopup.qml");
        case "notifications":
            return Qt.resolvedUrl("popups/NotificationsPopup.qml");
        case "screenshot":
            return Qt.resolvedUrl("popups/ScreenshotPopup.qml");
        case "clipboard":
            return Qt.resolvedUrl("popups/ClipboardPopup.qml");
        case "color-picker":
            return Qt.resolvedUrl("popups/ColorPickerPopup.qml");
        default:
            return "";
        }
    }

    // ── Notifications ───────────────────────────────────────────────
    // The server lives here so it keeps receiving notifications while the popup is closed.
    // notifFeed holds one snapshot row per notification, newest first.
    // The live Notification object is looked up by id when you dismiss it or press an action.
    function notifById(nid) {
        const list = notifServer.trackedNotifications.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === nid)
                return list[i];
        }
        return null;
    }

    function feedRemove(nid) {
        for (let i = 0; i < feedModel.count; i++) {
            if (feedModel.get(i).nid === nid) {
                feedModel.remove(i);
                return;
            }
        }
    }

    function dismissNotif(nid) {
        const n = notifById(nid);
        if (n)
            n.dismiss();

        feedRemove(nid);
    }

    function invokeNotif(nid, actionId) {
        const n = notifById(nid);
        if (!n)
            return;

        for (let i = 0; i < n.actions.length; i++) {
            if (n.actions[i].identifier === actionId) {
                n.actions[i].invoke();
                return;
            }
        }
    }

    function clearNotifications() {
        const list = notifServer.trackedNotifications.values.slice();
        for (let i = 0; i < list.length; i++)
            list[i].dismiss();
        feedModel.clear();
    }

    onActivePopupChanged: {
        // must be set before anything that changes the island's size
        morphing = true;
        morphTimer.restart();
        pageSlideAnim.stop();

        if (activePopup === "") {
            switchingPopup = false;
            previousPopup = "";
            popupVisible = false; // island shrinks back into the pill
            unloadTimer.restart(); // keep the page until it has finished
            return;
        }

        unloadTimer.stop();
        if (popupVisible && shownPopup !== "" && shownPopup !== activePopup) {
            previousPopup = shownPopup;
            prevPageW = clockActionPill.pageW;
            prevPageH = clockActionPill.pageH;
            switchDirection = popupIndex(activePopup) >= popupIndex(shownPopup) ? 1 : -1;
            pageProgress = 0;
            switchingPopup = true;
            shownPopup = activePopup;
            pageSlideAnim.start();
        } else {
            previousPopup = "";
            switchingPopup = false;
            pageProgress = 1;
            shownPopup = activePopup;
            popupVisible = true;
        }
    }

    Timer {
        id: morphTimer
        interval: 450
        onTriggered: root.morphing = false
    }

    Timer {
        id: unloadTimer
        interval: 340
        onTriggered: root.shownPopup = ""
    }

    NumberAnimation {
        id: pageSlideAnim
        target: root
        property: "pageProgress"
        from: 0
        to: 1
        duration: 420
        easing.type: Easing.OutCubic
        onFinished: {
            root.switchingPopup = false;
            root.previousPopup = "";
        }
    }

    // ── App launcher (SUPER + Space) ────────────────────────────────
    AppLauncher {
        id: launcher

        onOpening: root.activePopup = "" // close any open popup first
    }

    // ── Lock screen ─────────────────────────────────────────────────
    Lockscreen {
        id: lockscreen
    }

    // ── Volume / brightness OSD ─────────────────────────────────────
    Osd {}

    ListModel {
        id: feedModel
    }

    NotificationServer {
        id: notifServer

        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;
            const nid = n.id;
            const acts = [];
            for (let i = 0; i < n.actions.length; i++)
                acts.push({
                    "id": n.actions[i].identifier,
                    "text": n.actions[i].text
                });
            // a notification that replaces an older one moves back to the top
            root.feedRemove(nid);
            feedModel.insert(0, {
                "nid": nid,
                "time": Math.floor(Date.now() / 1000),
                "appName": n.appName || "",
                "appIcon": n.appIcon || "",
                "desktopEntry": n.desktopEntry || "",
                "summary": n.summary || "",
                "body": n.body || "",
                "image": n.image || "",
                "urgency": Number(n.urgency),
                "actions": JSON.stringify(acts)
            });
            // the app closed it, or it was dismissed elsewhere
            n.closed.connect(() => {
                return root.feedRemove(nid);
            });
            while (feedModel.count > root.maxNotifications)
                root.dismissNotif(feedModel.get(feedModel.count - 1).nid);
        }
    }

    // ── Caffeine: stops the compositor from idling while on ─────────
    IdleInhibitor {
        window: mainBar
        enabled: root.caffeine
    }

    // ── Night light: runs the command while on ──────────────────────
    Process {
        id: nightLightProc

        command: root.nightLightCmd
        running: root.nightLight
        // command missing or crashed: flip the toggle back off
        onRunningChanged: {
            if (!running && root.nightLight)
                root.nightLight = false;
        }
    }

    // ── Wallpaper: restore the last chosen one on start ─────────────
    Process {
        id: wallpaperRestore

        command: ["sh", Quickshell.env("HOME") + "/.config/quickshell/scripts/set-wallpaper.sh", "--restore"]
        running: root.restoreWallpaper
    }

    // ── Clipboard history: store everything you copy ────────────────
    Process {
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
        running: root.watchClipboard
    }

    Process {
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
        running: root.watchClipboard
    }

    // ── Click outside to close; also lets a popup take keyboard input ──
    // ── Click outside to close; also lets a popup take keyboard input ──
    HyprlandFocusGrab {
        windows: [mainBar]
        active: root.popupVisible && root.closeOnOutsideClick && !lockscreen.locked
        onCleared: root.activePopup = ""
    }

    // ── The bar ─────────────────────────────────────────────────────
    PanelWindow {
        id: mainBar

        // tall enough for the biggest page; never resizes
        implicitHeight: 10 + 36 + 640 + root.popupPadding
        exclusiveZone: 46
        color: "transparent"
        WlrLayershell.keyboardFocus: root.popupVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // clicks pass through everywhere except the two pills
        mask: Region {
            item: clockActionPill

            Region {
                item: workspacePill
            }
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "clock-action-pill"

        anchors {
            top: true
            left: true
            right: true
        }

        // ── Clock / actions pill ────────────────────────────────────
        Rectangle {
            id: clockActionPill

            property bool hovered: hoverHandler.hovered
            property bool expanded: hovered || root.activePopup !== ""
            readonly property int horizontalPadding: 36
            readonly property int collapsedWidth: Math.max(140, primaryGroup.implicitWidth + horizontalPadding)
            readonly property int expandedWidth: Math.max(collapsedWidth, actionRow.implicitWidth + horizontalPadding)
            // Font Awesome codepoints (Nerd Font). Swap for your own if you like.
            // The order here is also the order popups slide in (see popupIndex above).
            readonly property var actions: [
                {
                    "name": "Calendar",
                    "icon": "\uf073",
                    "actionId": "calendar"
                },
                {
                    "name": "Control Panel",
                    "icon": "\uf1de",
                    "actionId": "control-panel"
                },
                {
                    "name": "Wallpaper Switcher",
                    "icon": "\uf03e",
                    "actionId": "wallpaper"
                },
                {
                    "name": "Notification Center",
                    "icon": "\uf0f3",
                    "actionId": "notifications"
                },
                {
                    "name": "Screenshot",
                    "icon": "\uf030",
                    "actionId": "screenshot"
                },
                {
                    "name": "Clipboard",
                    "icon": "\uf0ea",
                    "actionId": "clipboard"
                },
                {
                    "name": "Color Picker",
                    "icon": "\uf1fb",
                    "actionId": "color-picker"
                }
            ]

            // page size per popup
            readonly property int controlContentH: (root.shownPopup === "control-panel" && contentLoader.item) ? Math.min(640, Math.round(contentLoader.item.implicitHeight)) : 338
            readonly property int pageW: ({ "calendar": 640, "control-panel": 600, "wallpaper": 560, "notifications": 380, "screenshot": 400, "clipboard": 380, "color-picker": 560 })[root.shownPopup] || 300
            readonly property int pageH: ({ "calendar": 340, "control-panel": controlContentH, "wallpaper": 456, "notifications": 440, "screenshot": 228, "clipboard": 460, "color-picker": 256 })[root.shownPopup] || 260
            readonly property bool open: root.popupVisible

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 10
            width: open ? Math.max(expandedWidth, pageW + 2 * root.popupPadding) : (expanded ? expandedWidth : collapsedWidth)
            height: open ? 36 + pageH + root.popupPadding : 36
            radius: open ? root.popupRadius : 18
            color: "#0e0e0e"
            border.color: root.activePopup !== "" ? Theme.accent60 : "#30ffffff"
            border.width: 1

            HoverHandler {
                id: hoverHandler
            }

            SystemClock {
                id: sysClock

                precision: SystemClock.Minutes
            }

            Row {
                id: mainRow

                // stays in the top strip while the island grows downward
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                height: 36
                spacing: 0

                // collapsed: clock
                Row {
                    id: primaryGroup

                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    width: clockActionPill.expanded ? 0 : implicitWidth
                    opacity: clockActionPill.expanded ? 0 : 1
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\uf017"
                        color: Theme.accent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 16
                    }

                    Text {
                        id: clockText

                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDateTime(sysClock.date, "HH:mm")
                        color: "#ffffff"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 240
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: 380
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                // expanded: action icons
                Row {
                    id: actionRow

                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 25
                    width: clockActionPill.expanded ? implicitWidth : 0
                    opacity: clockActionPill.expanded ? 1 : 0
                    clip: true

                    Repeater {
                        model: clockActionPill.actions

                        delegate: Item {
                            id: actionItem

                            property bool isActive: root.activePopup === modelData.actionId

                            width: glyph.implicitWidth
                            height: 36 // full-height click target

                            Text {
                                id: glyph

                                anchors.centerIn: parent
                                text: modelData.icon
                                color: (actionItem.isActive || iconMouse.containsMouse) ? Theme.accent : "#ffffff"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                scale: actionItem.isActive ? 1.15 : 1

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            // dot on the bell while there are notifications
                            Rectangle {
                                readonly property bool on: modelData.actionId === "notifications" && root.notifCount > 0

                                anchors.right: glyph.right
                                anchors.top: glyph.top
                                anchors.rightMargin: -3
                                anchors.topMargin: -1
                                width: 7
                                height: 7
                                radius: 3.5
                                color: Theme.accent
                                border.width: 1
                                border.color: "#0e0e0e"
                                opacity: on ? 1 : 0
                                scale: on ? 1 : 0.2

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 180
                                    }
                                }

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 300
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            MouseArea {
                                id: iconMouse

                                anchors.fill: parent
                                anchors.leftMargin: -8
                                anchors.rightMargin: -8
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.togglePopup(modelData.actionId)
                            }
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: 400
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            // ── The open page, inside the island itself ─────────────────
            Item {
                id: pageViewport

                property real contentOpacity: clockActionPill.open ? 1 : 0

                anchors.fill: parent
                anchors.topMargin: 36
                anchors.leftMargin: root.popupPadding
                anchors.rightMargin: root.popupPadding
                anchors.bottomMargin: Math.min(root.popupPadding, Math.max(0, parent.height - 36))
                clip: true

                Behavior on contentOpacity {
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }

                Item {
                    id: pageHolder

                    // how far the pages travel sideways when you switch
                    readonly property real travel: width * 0.3

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: clockActionPill.pageW
                    height: clockActionPill.pageH

                    // previous popup slides out and fades away
                    Loader {
                        id: previousPage

                        width: root.prevPageW
                        height: root.prevPageH
                        active: root.switchingPopup && root.previousPopup !== ""
                        source: root.popupSource(root.previousPopup)
                        x: (pageHolder.width - width) / 2 - (root.switchingPopup ? root.switchDirection * root.pageProgress * pageHolder.travel : 0)
                        opacity: pageViewport.contentOpacity * (root.switchingPopup ? Math.max(0, 1 - root.pageProgress * 1.8) : 0)
                        onLoaded: {
                            if (root.shellPopups.indexOf(root.previousPopup) >= 0)
                                item.shell = root;
                        }
                        onStatusChanged: {
                            if (status === Loader.Error)
                                console.error("Failed to load previous popup:", source);
                        }
                    }

                    // new popup slides in and fades up
                    Loader {
                        id: contentLoader

                        width: clockActionPill.pageW
                        height: clockActionPill.pageH
                        active: root.shownPopup !== ""
                        source: root.popupSource(root.shownPopup)
                        x: (pageHolder.width - width) / 2 + (root.switchingPopup ? root.switchDirection * (1 - root.pageProgress) * pageHolder.travel : 0)
                        opacity: pageViewport.contentOpacity * (root.switchingPopup ? Math.min(1, root.pageProgress * 1.8) : 1)
                        onLoaded: {
                            if (root.shellPopups.indexOf(root.shownPopup) >= 0)
                                item.shell = root;
                        }
                        onStatusChanged: {
                            if (status === Loader.Error)
                                console.error("Failed to load popup:", source);
                        }
                    }
                }
            }

            Behavior on height {
                enabled: root.morphing

                NumberAnimation {
                    duration: root.popupVisible ? 420 : 340
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on radius {
                NumberAnimation {
                    duration: 340
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on width {
                enabled: root.morphing || !root.popupVisible

                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutCubic
                }
            }

        }

        // ── Workspace pill (left of the clock pill) ─────────────────
        Rectangle {
            id: workspacePill

            readonly property int total: 10 // workspaces 1..total
            readonly property int alwaysShown: 5 // 1..alwaysShown are always visible; the rest only while they have windows
            // One shape per workspace. The list repeats, so 6 = triangle, 7 = square, 8 = star, ...
            // Available: triangle, square, star, circle, diamond, hexagon
            readonly property var shapeNames: ["triangle", "square", "star", "circle", "diamond"]
            readonly property int shapeSize: 12 // base size of each shape
            readonly property int slotWidth: 26 // shape + gap; also the click area
            readonly property int dividerSlot: 10 // room the divider takes between the two groups
            readonly property int edgePadding: 13
            readonly property real strokeW: 1.6
            property bool expanded: wsHover.hovered
            readonly property int focusedId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
            readonly property int collapsedWidth: 32
            readonly property int visibleCount: countShown()
            readonly property bool showDivider: anyExtraShown() // any of 6..10 visible?
            readonly property int expandedWidth: visibleCount * slotWidth + (showDivider ? dividerSlot : 0) + edgePadding * 2

            // does Hyprland currently have this workspace (it has windows, or you're on it)?
            // Hyprland drops empty workspaces, so this doubles as "has windows".
            function hasWorkspace(wsId) {
                const list = Hyprland.workspaces.values;
                for (let i = 0; i < list.length; i++) {
                    if (list[i].id === wsId)
                        return true;
                }
                return false;
            }

            // is this workspace's shape visible right now?
            function isShown(wsId) {
                return wsId <= alwaysShown || wsId === focusedId || hasWorkspace(wsId);
            }

            function countShown() {
                let n = 0;
                for (let id = 1; id <= total; id++) {
                    if (isShown(id))
                        n++;
                }
                return n;
            }

            function anyExtraShown() {
                for (let id = alwaysShown + 1; id <= total; id++) {
                    if (isShown(id))
                        return true;
                }
                return false;
            }

            function shownIds() {
                const out = [];
                for (let id = 1; id <= total; id++) {
                    if (isShown(id))
                        out.push(id);
                }
                return out;
            }

            // SVG path for a shape that fits inside an (s x s) box, with room for the stroke
            function shapePath(kind, s, sw) {
                const c = s / 2;
                const w = s - sw;
                const poly = pts => {
                    return "M " + pts.map(p => {
                        return p[0].toFixed(2) + " " + p[1].toFixed(2);
                    }).join(" L ") + " Z";
                };
                if (kind === "triangle") {
                    const top = sw / 2 + w * 0.06;
                    const bot = top + w * 0.88;
                    return poly([[c, top], [s - sw / 2, bot], [sw / 2, bot]]);
                }
                if (kind === "square") {
                    const h = w * 0.41;
                    return poly([[c - h, c - h], [c + h, c - h], [c + h, c + h], [c - h, c + h]]);
                }
                if (kind === "diamond") {
                    const h = w * 0.54;
                    return poly([[c, c - h], [c + h, c], [c, c + h], [c - h, c]]);
                }
                if (kind === "hexagon") {
                    const pts = [];
                    for (let k = 0; k < 6; k++) {
                        const a = -Math.PI / 2 + k * Math.PI / 3;
                        pts.push([c + w * 0.52 * Math.cos(a), c + w * 0.52 * Math.sin(a)]);
                    }
                    return poly(pts);
                }
                if (kind === "star") {
                    const outer = w * 0.56;
                    const inner = outer * 0.48;
                    const pts = [];
                    for (let k = 0; k < 10; k++) {
                        const a = -Math.PI / 2 + k * Math.PI / 5;
                        const rad = (k % 2 === 0) ? outer : inner;
                        // small downward shift so the star looks vertically centered
                        pts.push([c + rad * Math.cos(a), c + outer * 0.09 + rad * Math.sin(a)]);
                    }
                    return poly(pts);
                }
                // circle (also the fallback)
                const rc = w / 2;
                return "M " + (c - rc) + " " + c + " A " + rc + " " + rc + " 0 1 0 " + (c + rc) + " " + c + " A " + rc + " " + rc + " 0 1 0 " + (c - rc) + " " + c + " Z";
            }

            // sits to the left of the clock pill and follows it when it expands
            anchors.right: clockActionPill.left
            anchors.rightMargin: 10
            anchors.top: clockActionPill.top
            anchors.topMargin: 2
            width: expanded ? expandedWidth : collapsedWidth
            height: 32
            radius: height / 2
            color: expanded ? '#e20e0e0e' : "#0e0e0e"
            border.color: "#30ffffff"
            border.width: 1
            clip: true

            HoverHandler {
                id: wsHover
            }

            // scroll over the pill to step through the visible workspaces
            // (scroll up = previous, scroll down = next; works collapsed or expanded)
            WheelHandler {
                id: wsWheel

                property real acc: 0 // collects wheel movement (one mouse notch = 120)
                property int pending: -1 // workspace we last asked for, until Hyprland catches up

                onWheel: event => {
                    acc += event.angleDelta.y;
                    const steps = Math.trunc(acc / 120);
                    if (steps === 0)
                        return;

                    acc -= steps * 120;
                    const ids = workspacePill.shownIds();
                    if (ids.length === 0)
                        return;

                    const cur = pending > 0 ? pending : workspacePill.focusedId;
                    const pos = Math.max(0, ids.indexOf(cur));
                    const next = ids[Math.max(0, Math.min(ids.length - 1, pos - steps))];
                    pendingReset.restart();
                    if (next === cur)
                        return;

                    pending = next;
                    Hyprland.dispatch('hl.dsp.focus({ workspace = "' + next + '" })');
                }
            }

            Timer {
                id: pendingReset

                interval: 300
                onTriggered: wsWheel.pending = -1
            }

            // collapsed: a single dot
            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: 4
                color: Theme.accent
                opacity: workspacePill.expanded ? 0 : 1
                scale: workspacePill.expanded ? 0.4 : 1

                Behavior on opacity {
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // expanded: one item per visible workspace
            Row {
                id: shapeRow

                anchors.centerIn: parent
                spacing: 0
                opacity: workspacePill.expanded ? 1 : 0

                Repeater {
                    model: workspacePill.total

                    delegate: Item {
                        id: wsItem

                        readonly property int wsId: index + 1
                        readonly property string kind: workspacePill.shapeNames[index % workspacePill.shapeNames.length]
                        readonly property bool shown: workspacePill.isShown(wsId)
                        readonly property bool isActive: workspacePill.focusedId === wsId
                        readonly property bool isOccupied: workspacePill.hasWorkspace(wsId)
                        readonly property bool hot: wsMouse.containsMouse && !isActive
                        // active or has windows -> real shape; empty -> small grey dot
                        readonly property bool showShape: isActive || isOccupied
                        // the divider lives on the right edge of the last "always shown" workspace,
                        // and only appears while any of the extra workspaces are visible
                        readonly property bool hasDivider: wsId === workspacePill.alwaysShown && workspacePill.showDivider
                        // accent for the current workspace, white for ones with windows
                        readonly property color tint: isActive ? Theme.accent : "#ffffff"

                        // hidden workspaces take no room; they slide open when they appear
                        width: shown ? workspacePill.slotWidth + (hasDivider ? workspacePill.dividerSlot : 0) : 0
                        height: workspacePill.height // full-height click target
                        opacity: shown ? 1 : 0

                        // divider between the first group and the extra workspaces
                        Rectangle {
                            x: wsItem.width - workspacePill.dividerSlot / 2 - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: 14
                            radius: 1
                            color: "#40ffffff"
                            opacity: wsItem.hasDivider ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        // empty workspace: small grey dot (turns accent + grows on hover)
                        Rectangle {
                            // stays centered in the shape's own slot, even when the item grows to fit the divider
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.horizontalCenterOffset: -Math.max(0, wsItem.width - workspacePill.slotWidth) / 2
                            width: 5
                            height: 5
                            radius: 2.5
                            color: wsItem.hot ? Theme.accent : "#666666"
                            opacity: wsItem.showShape ? 0 : 1
                            scale: (!wsItem.shown || wsItem.showShape) ? 0.4 : (wsItem.hot ? 1.5 : 1)

                            Behavior on color {
                                ColorAnimation {
                                    duration: 220
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 300
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        // workspace with windows / current workspace: the shape
                        Shape {
                            id: wsGlyph

                            anchors.verticalCenter: parent.verticalCenter
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.horizontalCenterOffset: -Math.max(0, wsItem.width - workspacePill.slotWidth) / 2
                            width: workspacePill.shapeSize
                            height: workspacePill.shapeSize
                            preferredRendererType: Shape.CurveRenderer
                            opacity: wsItem.showShape ? 1 : 0
                            scale: (!wsItem.shown || !wsItem.showShape) ? 0.4 : (wsItem.isActive ? 1.35 : (wsItem.hot ? 1.2 : 1))

                            ShapePath {
                                fillColor: wsItem.tint
                                strokeColor: wsItem.tint
                                strokeWidth: workspacePill.strokeW
                                joinStyle: ShapePath.RoundJoin // softly rounded corners

                                PathSvg {
                                    path: workspacePill.shapePath(wsItem.kind, wsGlyph.width, workspacePill.strokeW)
                                }

                                Behavior on fillColor {
                                    ColorAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on strokeColor {
                                    ColorAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 240
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 320
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        // click area covers the shape's slot only (not the divider)
                        MouseArea {
                            id: wsMouse

                            x: 0
                            width: Math.min(wsItem.width, workspacePill.slotWidth)
                            height: parent.height
                            enabled: workspacePill.expanded && wsItem.shown
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = "' + wsItem.wsId + '" })')
                        }

                        Behavior on width {
                            NumberAnimation {
                                duration: 380
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 240
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 350
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
```

</details>

**To switch back, restore the backup:**

```bash
cp ~/.config/quickshell/shell.qml.bak ~/.config/quickshell/shell.qml
```

---

## 🧊 Blur version

Want frosted glass? 🧊 The blur version adds see-through panels with background blur, and matches your Hyprland window border to the chosen theme. 🎨



https://github.com/user-attachments/assets/f1386d12-9774-4c77-a5b4-7bcdbf9cb756



> [!IMPORTANT]
> Blur needs **Hyprland 0.56 or newer** and **Quickshell 0.3 or newer**, with blur enabled in Hyprland.

Finish the [installation](#-installation) first, then run:

```bash
# back up any existing config first
[ -e ~/.config/quickshell ] && mv ~/.config/quickshell ~/.config/quickshell.bak-$(date +%s)

mkdir -p ~/.config
cp -r ~/Kage-Shell/Quickshell-Blur/quickshell ~/.config
```
Add these to your Hyprland config.

```lua
hl.layer_rule({
  match = { namespace = "^ (clock-action-pill|app-launcher|osd)$" },
  blur = true,
  ignore_alpha = 0.6,
})
```

---


## 🎮 Usage

### 📡 IPC commands

| Command | Action |
| --- | --- |
| `qs ipc call launcher toggle` | Open or close the app launcher (also `open`, `close`) |
| `qs ipc call lock lock` | Lock the screen (bind it, or use it as `hypridle`'s `lock_cmd`) |
| `qs ipc call lock unlock` | Recovery hatch: run from a TTY if you ever get stuck |
| `qs ipc call lock isLocked` | Print whether the session is locked |

### ⌨️ Launcher keys

| Key | Action |
| --- | --- |
| `Down`, `Tab`, `Ctrl+N`, `Ctrl+J` | Next result |
| `Up`, `Shift+Tab`, `Ctrl+P`, `Ctrl+K` | Previous result |
| `Enter` | Launch, copy the calculator result, or search the web |
| `Esc` | Close |

---

## 🔩 Configuration

Most settings are plain properties near the top of each file.

| File | Setting | What it does |
| --- | --- | --- |
| `shell.qml` | `nightLightCmd` | Command run while Night light is on (default `gammastep -O 4000`; `hyprsunset -t 4000` also works) |
| `shell.qml` | `restoreWallpaper` | Re-apply the last wallpaper at startup |
| `shell.qml` | `watchClipboard` | Record copies into `cliphist`. Set to `false` if you already run `wl-paste --watch cliphist store` |
| `shell.qml` | `closeOnOutsideClick` | Close popups when you click elsewhere |
| `shell.qml` | `maxNotifications` | How many notifications to keep (default 50) |
| `applauncher/AppLauncher.qml` | `terminal`, `searchUrl` | Terminal for terminal apps (`$TERMINAL`, then `kitty`) and the web search URL (DuckDuckGo) |
| `popups/ControlPanelPopup.qml` | `lockCmd`, `suspendCmd`, `rebootCmd`, `poweroffCmd` | Commands behind the power buttons |
| `lockscreen/Lockscreen.qml` | `testUnlockSeconds`, `useSystemPam` | Lock screen test mode and PAM stack (see [Lock Screen](#-lock-screen-safety)) |
| `Theme.qml` | `themes` | Accent colors on offer |

### 🌱 Environment variables

| Variable | Default | Effect |
| --- | --- | --- |
| `TERMINAL` | `kitty` | Terminal used for terminal apps in the launcher |
| `SCREENSHOT_DIR` | `~/Pictures/Screenshots` | Where screenshots are saved |
| `RECORDING_DIR` | `~/Videos/Recordings` | Where recordings are saved |
| `SCREENSHOT_SETTLE` | `0.5` | Seconds to wait so the popup is gone before capturing |
| `COLORPICKER_SETTLE` | `0.5` | Same, for the color picker |
| `WALLPAPER_BACKEND` | auto-detect | `awww`, `swww`, `hyprpaper` or `swaybg` |
| `WALLPAPER_TRANSITION` | `grow` | `grow`, `fade`, `wipe`, `center`, `outer`, `any`, `random`, `simple` or `none` (awww/swww only) |

### 💾 Saved state

The shell keeps its state in `~/.cache/quickshell/`: the chosen theme, current wallpaper, launcher usage counts, color history and decoded clipboard images.

---

## 🔒 Lock screen safety

> [!WARNING]
> A broken lock screen can lock you out of your own session. Test it safely before relying on it!

1. Open `lockscreen/Lockscreen.qml` and set `testUnlockSeconds` to something like `20`. The lock will unlock itself after that many seconds.
2. Lock the screen and confirm that typing your password unlocks it.
3. Set `testUnlockSeconds` back to `0`.

By default the lock uses its own password-only PAM config (`lockscreen/pam/password.conf`). Set `useSystemPam` to `true` to use your system `login` stack instead, which enables things like faillock and fingerprint prompts.

> [!TIP]
> If you ever get stuck, switch to a TTY, log in and run `qs ipc call lock unlock`. Once you trust the lock you can delete the `unlock` function from `Lockscreen.qml`.

---

## 🩺 Troubleshooting

| Problem | Fix |
| --- | --- |
| **Icons show as empty boxes** | Install both `ttf-jetbrains-mono` and `ttf-jetbrains-mono-nerd`, then restart the shell. |
| **Clicking workspaces does nothing** | Your Hyprland is older than 0.55. Update it. |
| **Notifications do not appear** | Another notification daemon is probably running. Stop `mako`, `dunst` or `swaync`. |
| **Wi-Fi or Bluetooth shows "not found"** | Install `networkmanager` or `bluez-utils` and make sure the services are running. |
| **No battery info** | Make sure `upower.service` is enabled. |
| **Wallpaper does not change** | Install one of `awww`, `swww`, `hyprpaper` or `swaybg`, or set `WALLPAPER_BACKEND`. |
| **Clipboard history is empty** | Install `cliphist` and `wl-clipboard`, and check that `watchClipboard` is `true` in `shell.qml`. |
| **Night light switches itself off** | The command in `nightLightCmd` is missing or crashed. Install `gammastep` or change the command. |
| **Anything else** | Run `qs` from a terminal and read the errors it prints. |

---

## 📁 Project structure

```
.
├── shell.qml                 # Entry point: bar, popups, notification server, settings
├── Theme.qml                 # Accent color singleton (registered in qmldir)
├── qmldir
├── applauncher/
│   ├── AppLauncher.qml       # Launcher UI, calculator, web search
│   └── launcher.sh           # Launch-count tracking
├── popups/
│   ├── CalendarPopup.qml
│   ├── ControlPanelPopup.qml
│   ├── WallpaperPopup.qml
│   ├── NotificationsPopup.qml
│   ├── ScreenshotPopup.qml
│   ├── ClipboardPopup.qml
│   └── ColorPickerPopup.qml
├── lockscreen/
│   ├── Lockscreen.qml        # Session lock + PAM
│   ├── LockSurface.qml       # Per-monitor lock UI
│   └── pam/password.conf
├── osd/
│   └── Osd.qml               # Volume / brightness OSD
└── scripts/                  # POSIX sh helpers called by the popups
    ├── bluetooth.sh
    ├── clipboard.sh
    ├── colorpicker.sh
    ├── screenshot.sh
    ├── set-wallpaper.sh
    └── wifi.sh
```

---

## 🚨 Disclaimer

This project is provided **"as is"**, without warranty of any kind. Use it at your own risk. The author accepts no responsibility for any damage, data loss, lockouts or other issues arising from its installation or use.

Before installing, back up your existing configuration and review the code. Please also [test the lock screen safely](#-lock-screen-safety) before relying on it.

> [!NOTE]
> This shell was developed with the help of AI 🤖.

---

## 🙏 Credits

Built on [Quickshell](https://quickshell.org).

- Screenshots use [grim](https://sr.ht/~emersion/grim/), [slurp](https://github.com/emersion/slurp) and [satty](https://github.com/Satty-org/Satty)
- Clipboard history uses [cliphist](https://github.com/sentriz/cliphist)
- The color picker uses [hyprpicker](https://github.com/hyprwm/hyprpicker)

---

## 📜 License

See [LICENSE](LICENSE). ⚖️
