# Quickshell Shell for Hyprland

A complete desktop shell for [Hyprland](https://hypr.land), built with [Quickshell](https://quickshell.org) and QML. It replaces the usual stack of bar, notification daemon, app launcher, lock screen, OSD and a pile of helper scripts with a single, consistent, themeable config.

<!--
Add screenshots here, for example:
![Bar and control panel](screenshots/control-panel.png)
![App launcher](screenshots/launcher.png)
-->

## Features

**Bar**
- A floating clock pill at the top of the screen that expands on hover into quick actions: calendar, control panel, wallpaper, notifications, screenshot, clipboard and color picker.
- A workspace pill with one shape per workspace (workspaces 1-5 always visible, 6-10 only while they hold windows). Click or scroll to switch.
- Popups grow out of the pill and slide past each other when you switch between them. Click outside to close.

**Control panel**
- Wi-Fi and Bluetooth toggles with network and device lists: scan, connect (asks for a password when needed), disconnect.
- Airplane mode, Caffeine (blocks idling), Night light.
- Volume, microphone and brightness sliders; power profile switcher; battery status.
- Media card with blurred cover art (any MPRIS player).
- Lock, suspend, reboot and power off buttons.

**App launcher**
- Fuzzy app search, ranked by how often you launch each app.
- Built-in calculator (press Enter to copy the result) and a "search the web" fallback.
- Terminal apps open in your `$TERMINAL`.

**Notifications**
- Built-in notification server (no `mako`/`dunst` needed): history list, action buttons, images, urgency, badge on the bar.

**Screenshots and screen recording**
- Region, window or full screen; copy to clipboard and/or save; optional annotation; cursor capture; countdown timer.
- Screen or region recording with one-click stop.

**Clipboard history**
- Text and image history with search, re-copy, delete and wipe.

**Color picker**
- Pick any color on screen, copy it as HEX, RGB or HSL, and keep a history of the last 20 colors.

**Wallpapers and theming**
- Thumbnail grid of `~/Pictures/Wallpapers`, random pick, restored automatically at login.
- Six accent colors (red, yellow, blue, purple, orange, green) that recolor the whole shell and are remembered between sessions.

**Lock screen**
- Native Wayland session lock on every monitor, with your wallpaper, avatar (`~/.face`), battery and a password prompt.

**OSD**
- A slim bar on the right edge that slides in whenever volume or brightness changes, including changes made from keybinds.

## Requirements

- Arch Linux (other distros work if you install the equivalent packages)
- Hyprland **0.55 or newer**. Workspace switching uses the new Lua dispatcher syntax (`hl.dsp.focus(...)`).
- systemd (for `loginctl`, `systemctl`) and PipeWire

## Installation

### 1. Install packages

Everything is in the official repositories, so no AUR helper is needed.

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
  kitty
```

| Package | Used for |
| --- | --- |
| `quickshell`, `qt6-*` | The shell runtime and QML modules |
| `ttf-jetbrains-mono`, `ttf-jetbrains-mono-nerd` | Text and icon glyphs (both are required) |
| `pipewire`, `wireplumber` | Volume and microphone control |
| `upower` | Battery state |
| `networkmanager` | Wi-Fi (`nmcli`) |
| `bluez`, `bluez-utils` | Bluetooth (`bluetoothctl`) |
| `brightnessctl` | Brightness slider and OSD |
| `power-profiles-daemon` | Power profile switcher |
| `wl-clipboard`, `cliphist`, `xdg-utils` | Clipboard history |
| `grim`, `slurp`, `jq`, `wf-recorder`, `satty`, `libnotify` | Screenshots, recording, annotation, notifications |
| `hyprpicker` | Color picker |
| `awww` | Wallpaper daemon (the script also supports `swww`, `hyprpaper` and `swaybg`) |
| `gammastep` | Night light |
| `kitty` | Default terminal for terminal apps (override with `$TERMINAL`) |

Optional: `hypridle` if you want the screen to lock automatically on idle or suspend.

### 2. Enable services

```bash
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon upower
systemctl --user enable --now pipewire pipewire-pulse wireplumber
```

### 3. Install the config

The scripts expect the shell to live in `~/.config/quickshell`.

```bash
# back up an existing config first, if you have one
[ -d ~/.config/quickshell ] && mv ~/.config/quickshell ~/.config/quickshell.bak

git clone https://github.com/<your-username>/<your-repo>.git ~/.config/quickshell
mkdir -p ~/Pictures/Wallpapers
```

Put some images in `~/Pictures/Wallpapers` (png, jpg, webp, bmp or gif) for the wallpaper popup.

### 4. Start it

Run `qs` in a terminal to try it. Quickshell reloads automatically when you edit a file.

To start it with Hyprland and bind the launcher, add this to your Hyprland config.

**Lua (Hyprland 0.55+):**

```lua
hl.on("hyprland.start", function()
  hl.exec_cmd("qs")
end)

hl.bind("SUPER + SPACE", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
```

**Classic `hyprland.conf` syntax:**

```ini
exec-once = qs
bind = SUPER, SPACE, exec, qs ipc call launcher toggle
```

Stop the shell with `qs kill`.

## Usage

### IPC commands

| Command | Action |
| --- | --- |
| `qs ipc call launcher toggle` | Open or close the app launcher (also `open`, `close`) |
| `qs ipc call lock lock` | Lock the screen (bind it, or use it as `hypridle`'s `lock_cmd`) |
| `qs ipc call lock unlock` | Recovery hatch: run from a TTY if you ever get stuck |
| `qs ipc call lock isLocked` | Print whether the session is locked |

### Launcher keys

| Key | Action |
| --- | --- |
| `Down`, `Tab`, `Ctrl+N`, `Ctrl+J` | Next result |
| `Up`, `Shift+Tab`, `Ctrl+P`, `Ctrl+K` | Previous result |
| `Enter` | Launch, copy the calculator result, or search the web |
| `Esc` | Close |

## Configuration

Most settings are plain properties near the top of each file.

| File | Setting | What it does |
| --- | --- | --- |
| `shell.qml` | `nightLightCmd` | Command run while Night light is on (default `gammastep -O 4000`; `hyprsunset -t 4000` also works) |
| `shell.qml` | `restoreWallpaper` | Re-apply the last wallpaper at startup |
| `shell.qml` | `watchClipboard` | Record copies into `cliphist`. Set to `false` if you already run `wl-paste --watch cliphist store` |
| `shell.qml` | `closeOnOutsideClick` | Close popups when you click elsewhere |
| `shell.qml` | `maxNotifications` | How many notifications to keep (default 50) |
| `applauncher/AppLauncher.qml` | `terminal`, `searchUrl` | Terminal for terminal apps (defaults to `$TERMINAL`, then `kitty`) and the web search URL (DuckDuckGo) |
| `popups/ControlPanelPopup.qml` | `lockCmd`, `suspendCmd`, `rebootCmd`, `poweroffCmd` | Commands behind the power buttons |
| `lockscreen/Lockscreen.qml` | `testUnlockSeconds`, `useSystemPam` | Lock screen test mode and PAM stack (see below) |
| `Theme.qml` | `themes` | The accent colors on offer |

### Environment variables

| Variable | Default | Effect |
| --- | --- | --- |
| `TERMINAL` | `kitty` | Terminal used for terminal apps in the launcher |
| `SCREENSHOT_DIR` | `~/Pictures/Screenshots` | Where screenshots are saved |
| `RECORDING_DIR` | `~/Videos/Recordings` | Where recordings are saved |
| `SCREENSHOT_SETTLE` | `0.5` | Seconds to wait so the popup is gone before capturing |
| `COLORPICKER_SETTLE` | `0.5` | Same, for the color picker |
| `WALLPAPER_BACKEND` | auto-detect | `awww`, `swww`, `hyprpaper` or `swaybg` |
| `WALLPAPER_TRANSITION` | `grow` | `grow`, `fade`, `wipe`, `center`, `outer`, `any`, `random`, `simple` or `none` (awww/swww only) |

### Saved state

The shell keeps its small bits of state in `~/.cache/quickshell/`: the chosen theme, the current wallpaper, launcher usage counts, color history and decoded clipboard images.

## Lock screen: read this first

A broken lock screen can lock you out of your own session, so test it safely:

1. Open `lockscreen/Lockscreen.qml` and set `testUnlockSeconds` to something like `20`. The lock will unlock itself after that many seconds.
2. Lock the screen and confirm that typing your password unlocks it.
3. Set `testUnlockSeconds` back to `0`.

By default the lock uses its own password-only PAM config (`lockscreen/pam/password.conf`). Set `useSystemPam` to `true` to use your system `login` stack instead, which enables things like faillock and fingerprint prompts.

If you ever get stuck, switch to a TTY, log in and run `qs ipc call lock unlock`. Once you trust the lock you can delete the `unlock` function from `Lockscreen.qml`.

## Project structure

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

## Troubleshooting

- **Icons show as empty boxes.** Install both `ttf-jetbrains-mono` and `ttf-jetbrains-mono-nerd`, then restart the shell.
- **Clicking workspaces does nothing.** Your Hyprland is older than 0.55. Update it.
- **Notifications do not appear.** Another notification daemon is probably running. Stop `mako`, `dunst` or `swaync`.
- **Wi-Fi or Bluetooth shows "not found".** Install `networkmanager` or `bluez-utils` and make sure the services are running.
- **No battery info.** Make sure `upower.service` is enabled.
- **Wallpaper does not change.** Install one of `awww`, `swww`, `hyprpaper` or `swaybg`, or set `WALLPAPER_BACKEND`.
- **Clipboard history is empty.** Install `cliphist` and `wl-clipboard`, and check that `watchClipboard` is `true` in `shell.qml`.
- **Night light switches itself off.** The command in `nightLightCmd` is missing or crashed. Install `gammastep` or change the command.
- **Anything else.** Run `qs` from a terminal and read the errors it prints.

## Credits

Built on [Quickshell](https://quickshell.org). Screenshots use [grim](https://sr.ht/~emersion/grim/), [slurp](https://github.com/emersion/slurp) and [satty](https://github.com/Satty-org/Satty); clipboard history uses [cliphist](https://github.com/sentriz/cliphist); the color picker uses [hyprpicker](https://github.com/hyprwm/hyprpicker).
