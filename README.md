<div align="center">

# 🐚 Quickshell Shell for Hyprland

### A complete desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org) and QML

![Hyprland](https://img.shields.io/badge/Hyprland-0.55%2B-58E1FF?style=for-the-badge&logo=hyprland&logoColor=black)
![Quickshell](https://img.shields.io/badge/Quickshell-QML-41CD52?style=for-the-badge&logo=qt&logoColor=white)
![Wayland](https://img.shields.io/badge/Wayland-FFBC00?style=for-the-badge&logo=wayland&logoColor=black)
![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?style=for-the-badge&logo=arch-linux&logoColor=white)

</div>

It replaces the usual stack of **bar, notification daemon, app launcher, lock screen, OSD** and a pile of helper scripts with a single, consistent, themeable config.

https://github.com/user-attachments/assets/1422a0a4-aeaf-4723-a926-67fa4e1a77f9

---

## 📑 Contents

- [✨ Features](#-features)
- [📋 Requirements](#-requirements)
- [🚨 Disclaimer](#-disclaimer)
- [📦 Installation](#-installation)
- [💊 Expanding Pill Mode (New)](#-expanding-pill-mode-new)
- [🎮 Usage](#-usage)
- [🔩 Configuration](#-configuration)
- [🔒 Lock Screen: Read This First](#-lock-screen-read-this-first)
- [📁 Project Structure](#-project-structure)
- [🩺 Troubleshooting](#-troubleshooting)
- [🙏 Credits](#-credits)

---

## ✨ Features

> [!TIP]
> **New:** the pill itself can now expand to show each page, instead of opening a separate popup. See [Expanding Pill Mode](#-expanding-pill-mode-new).

### 🕐 Bar

- A floating clock pill at the top of the screen expands on hover into quick actions: calendar, control panel, wallpaper, notifications, screenshot, clipboard and color picker.
- A workspace pill shows one shape per workspace (1-5 always visible, 6-10 only while they hold windows). Click to switch.
- Popups grow out of the pill and slide past each other when you switch between them. Click outside to close.

### 🧰 Control Panel

- Wi-Fi and Bluetooth toggles with network and device lists: scan, connect (asks for a password when needed) and disconnect.
- Airplane mode, Caffeine (blocks idling) and Night light.
- Volume, microphone and brightness sliders, power profile switcher and battery status.
- Media card with blurred cover art (any MPRIS player).
- Lock, suspend, reboot and power off buttons.

### 🚀 App Launcher

- Fuzzy app search, ranked by how often you launch each app.
- Built-in calculator (press Enter to copy the result) and a "search the web" fallback.
- Terminal apps open in your `$TERMINAL`.

### 🔔 Notifications

- Built-in notification server (no `mako` or `dunst` needed) with history, action buttons, images, urgency and a badge on the bar.

### 📸 Screenshots and Screen Recording

- Capture a region, window or full screen, then copy and/or save it. Optional annotation, cursor capture and countdown timer.
- Screen or region recording with one-click stop.

### 📋 Clipboard History

- Text and image history with search, re-copy, delete and wipe.

### 🎨 Color Picker

- Pick any color on screen, copy it as HEX, RGB or HSL, and keep a history of the last 20 colors.

### 🌆 Wallpapers and Theming

- Thumbnail grid of `~/Pictures/Wallpapers` with random pick, restored automatically at login.
- Six accent colors (red, yellow, blue, purple, orange, green) that recolor the whole shell and are remembered between sessions.

### 🔒 Lock Screen

- Native Wayland session lock on every monitor, with your wallpaper, avatar (`~/.face`), battery and a password prompt.

### 🔊 OSD

- A slim bar on the right edge slides in whenever volume or brightness changes, including changes made from keybinds.

---

## 📋 Requirements

- Arch Linux (other distros work if you install the equivalent packages)
- Hyprland **0.55 or newer**
- systemd (for `loginctl` and `systemctl`) and PipeWire

> [!IMPORTANT]
> Hyprland older than 0.55 won't work. Workspace switching depends on the new Lua dispatcher syntax (`hl.dsp.focus(...)`).

---

## 🚨 Disclaimer

This project is provided **"as is"**, without warranty of any kind. Use it at your own risk. The author accepts no responsibility for any damage, data loss, lockouts or other issues arising from its installation or use.

Before installing, back up your existing configuration and review the code. Please also [test the lock screen safely](#-lock-screen-read-this-first) before relying on it.

> [!NOTE]
> This shell was developed with the help of AI.

---

## 📦 Installation

### 1. Install Packages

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

### 2. Enable Services

```bash
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon upower
systemctl --user enable --now pipewire pipewire-pulse wireplumber
```

### 3. Install the Config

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

### 4. Start It

Run `qs` in a terminal to try it. Quickshell **reloads automatically** when you edit a file.

To start it with Hyprland and bind keys, add one of these to your Hyprland config.

**Lua (Hyprland 0.55+):**

```lua
hl.on("hyprland.start", function()
  hl.exec_cmd("qs")
end)

hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind("SUPER + L", hl.dsp.exec_cmd("qs ipc call lock lock"))
```

**Classic `hyprland.conf` syntax:**

```ini
exec-once = qs
bind = SUPER, SPACE, exec, qs ipc call launcher toggle
bind = SUPER, L, exec, qs ipc call lock lock
```

Stop the shell with `qs kill`.

---

## 💊 Expanding Pill Mode (New)

By default, popups grow out of the clock pill. With this alternative `shell.qml`, **the pill itself expands** and shows the page inside it. This step is optional and comes after [Installation](#-installation).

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
// PASTE YOUR FULL EXPANDING-PILL shell.qml HERE
```

</details>

To switch back, restore the backup:

```bash
cp ~/.config/quickshell/shell.qml.bak ~/.config/quickshell/shell.qml
```

---

## 🎮 Usage

### IPC Commands

| Command | Action |
| --- | --- |
| `qs ipc call launcher toggle` | Open or close the app launcher (also `open`, `close`) |
| `qs ipc call lock lock` | Lock the screen (bind it, or use it as `hypridle`'s `lock_cmd`) |
| `qs ipc call lock unlock` | Recovery hatch: run from a TTY if you ever get stuck |
| `qs ipc call lock isLocked` | Print whether the session is locked |

### Launcher Keys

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
| `lockscreen/Lockscreen.qml` | `testUnlockSeconds`, `useSystemPam` | Lock screen test mode and PAM stack (see [Lock Screen](#-lock-screen-read-this-first)) |
| `Theme.qml` | `themes` | Accent colors on offer |

### Environment Variables

| Variable | Default | Effect |
| --- | --- | --- |
| `TERMINAL` | `kitty` | Terminal used for terminal apps in the launcher |
| `SCREENSHOT_DIR` | `~/Pictures/Screenshots` | Where screenshots are saved |
| `RECORDING_DIR` | `~/Videos/Recordings` | Where recordings are saved |
| `SCREENSHOT_SETTLE` | `0.5` | Seconds to wait so the popup is gone before capturing |
| `COLORPICKER_SETTLE` | `0.5` | Same, for the color picker |
| `WALLPAPER_BACKEND` | auto-detect | `awww`, `swww`, `hyprpaper` or `swaybg` |
| `WALLPAPER_TRANSITION` | `grow` | `grow`, `fade`, `wipe`, `center`, `outer`, `any`, `random`, `simple` or `none` (awww/swww only) |

### Saved State

The shell keeps its state in `~/.cache/quickshell/`: the chosen theme, current wallpaper, launcher usage counts, color history and decoded clipboard images.

---

## 🔒 Lock Screen: Read This First

> [!WARNING]
> A broken lock screen can lock you out of your own session. Test it safely before relying on it!

1. Open `lockscreen/Lockscreen.qml` and set `testUnlockSeconds` to something like `20`. The lock will unlock itself after that many seconds.
2. Lock the screen and confirm that typing your password unlocks it.
3. Set `testUnlockSeconds` back to `0`.

By default the lock uses its own password-only PAM config (`lockscreen/pam/password.conf`). Set `useSystemPam` to `true` to use your system `login` stack instead, which enables things like faillock and fingerprint prompts.

> [!TIP]
> If you ever get stuck, switch to a TTY, log in and run `qs ipc call lock unlock`. Once you trust the lock you can delete the `unlock` function from `Lockscreen.qml`.

---

## 📁 Project Structure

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

## 🙏 Credits

Built on [Quickshell](https://quickshell.org).

- Screenshots use [grim](https://sr.ht/~emersion/grim/), [slurp](https://github.com/emersion/slurp) and [satty](https://github.com/Satty-org/Satty)
- Clipboard history uses [cliphist](https://github.com/sentriz/cliphist)
- The color picker uses [hyprpicker](https://github.com/hyprwm/hyprpicker)
