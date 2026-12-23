#!/bin/sh
# Screenshot / screen-recording helper for the Quickshell screenshot popup.
#
#   screenshot.sh region|window|screen [--copy] [--save] [--edit] [--cursor] [--delay N]
#   screenshot.sh rec-screen | rec-region   start recording (stops it if one is running)
#   screenshot.sh stop                      stop the running recording
#   screenshot.sh status                    print "idle" or "recording <start-epoch>"
#
# Needs:    grim, slurp, wl-clipboard
# Window mode and "focused screen" also need: jq (and Hyprland)
# Optional: satty or swappy (--edit), wf-recorder (recording), notify-send
#
# Environment overrides:
#   SCREENSHOT_DIR     where screenshots are saved  (default ~/Pictures/Screenshots)
#   RECORDING_DIR      where recordings are saved   (default ~/Videos/Recordings)
#   SCREENSHOT_SETTLE  seconds to wait before starting, so the popup is gone (default 0.5)

shots_dir="${SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
videos_dir="${RECORDING_DIR:-$HOME/Videos/Recordings}"
settle="${SCREENSHOT_SETTLE:-0.5}"
state_dir="${XDG_RUNTIME_DIR:-/tmp}/quickshell-screenshot"
rec_state="$state_dir/recording"

mkdir -p "$state_dir"

have() {
    command -v "$1" >/dev/null 2>&1
}

notify() {   # notify <title> <body>
    have notify-send || return 0
    # no -i icon on purpose: a theme without that icon shows a checkerboard placeholder,
    # while without one the notification list falls back to a clean letter tile
    notify-send -a Screenshot "$1" "$2"
}

# accent color of the current shell theme (hex without #), falls back to blue
accent_hex() {
    t=$(cat "${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/theme" 2>/dev/null)
    case "$t" in
        red)    echo ff8585 ;;
        yellow) echo ffe27a ;;
        purple) echo c4a1ff ;;
        orange) echo ffb070 ;;
        green)  echo 8ff0a4 ;;
        *)      echo 8ab8ff ;;
    esac
}

# region picker, styled to match the shell
pick_region() {
    a=$(accent_hex)
    slurp -d -b '#00000066' -c "#${a}ff" -s "#${a}1a" -w 2
}

# window picker: click a window on any visible workspace (Hyprland + jq)
pick_window() {
    if ! have jq || ! have hyprctl; then
        notify "Screenshot" "Window mode needs hyprctl and jq"
        return 1
    fi
    ws=$(hyprctl monitors -j | jq -c '[.[].activeWorkspace.id]')
    hyprctl clients -j \
        | jq -r --argjson ws "$ws" '.[] | select(.mapped and (.workspace.id as $w | $ws | index($w) != null)) | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' \
        | { a=$(accent_hex); slurp -r -b '#00000066' -c "#${a}ff" -s "#${a}1a" -w 2; }
}

# name of the focused monitor (empty = capture everything)
focused_output() {
    have jq || return 0
    have hyprctl || return 0
    hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' | head -n 1
}

# grab <dest>   uses $geom $out $cursor
grab() {
    dest="$1"
    set --
    [ "$cursor" = 1 ] && set -- "$@" -c
    [ -n "$geom" ] && set -- "$@" -g "$geom"
    [ -n "$out" ] && set -- "$@" -o "$out"
    grim "$@" "$dest"
}

# edit_image <src> <file-or-empty> <copy 0|1>
edit_image() {
    src="$1"
    dest="$2"
    want_copy="$3"
    if have satty; then
        set -- --filename "$src" --early-exit
        [ -n "$dest" ] && set -- "$@" --output-filename "$dest"
        [ "$want_copy" = 1 ] && set -- "$@" --copy-command wl-copy
        satty "$@"
    elif have swappy; then
        if [ -n "$dest" ]; then
            swappy -f "$src" -o "$dest"
        else
            swappy -f "$src"
        fi
    else
        notify "Screenshot" "No annotator found (install satty or swappy)"
        [ -n "$dest" ] && cp "$src" "$dest"
        [ "$want_copy" = 1 ] && have wl-copy && wl-copy --type image/png < "$src"
    fi
}

take_shot() {
    mode="$1"
    shift
    copy=0
    save=0
    edit=0
    cursor=0
    delay=0
    while [ $# -gt 0 ]; do
        case "$1" in
            --copy) copy=1 ;;
            --save) save=1 ;;
            --edit) edit=1 ;;
            --cursor) cursor=1 ;;
            --delay) [ $# -gt 1 ] && { shift; delay="$1"; } ;;
        esac
        [ $# -gt 0 ] && shift
    done
    case "$delay" in
        ''|*[!0-9]*) delay=0 ;;
    esac
    [ "$copy" = 0 ] && [ "$save" = 0 ] && copy=1

    if ! have grim; then
        notify "Screenshot failed" "grim is not installed"
        exit 1
    fi

    # let the popup finish closing before anything is captured
    sleep "$settle"

    geom=""
    out=""
    case "$mode" in
        region)
            have slurp || { notify "Screenshot failed" "slurp is not installed"; exit 1; }
            geom=$(pick_region) || exit 0
            [ -n "$geom" ] || exit 0
            ;;
        window)
            have slurp || { notify "Screenshot failed" "slurp is not installed"; exit 1; }
            geom=$(pick_window) || exit 0
            [ -n "$geom" ] || exit 0
            ;;
        screen)
            out=$(focused_output)
            ;;
    esac

    # countdown happens after the selection, so the picker overlay is gone
    if [ "$delay" -gt 0 ]; then
        sleep "$delay"
    elif [ "$mode" != screen ]; then
        sleep 0.15
    fi

    tmp="$state_dir/shot-$$.png"
    if ! grab "$tmp"; then
        notify "Screenshot failed" "Could not capture the screen"
        rm -f "$tmp"
        exit 1
    fi

    file=""
    if [ "$save" = 1 ]; then
        mkdir -p "$shots_dir"
        file="$shots_dir/Screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"
    fi

    if [ "$edit" = 1 ]; then
        edit_image "$tmp" "$file" "$copy"
    else
        [ -n "$file" ] && cp "$tmp" "$file"
        if [ "$copy" = 1 ]; then
            have wl-copy && wl-copy --type image/png < "$tmp"
        fi
        if [ -n "$file" ] && [ "$copy" = 1 ]; then
            notify "Screenshot saved and copied" "$file" "$file"
        elif [ -n "$file" ]; then
            notify "Screenshot saved" "$file" "$file"
        else
            notify "Screenshot copied" "It's on your clipboard"
        fi
    fi

    rm -f "$tmp"
}

rec_running() {
    pgrep -x wf-recorder >/dev/null 2>&1
}

rec_status() {
    if rec_running; then
        start=$(cut -f1 "$rec_state" 2>/dev/null)
        echo "recording ${start:-0}"
    else
        rm -f "$rec_state"
        echo idle
    fi
}

rec_stop() {
    if ! rec_running; then
        rm -f "$rec_state"
        return 0
    fi
    pkill -INT -x wf-recorder
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        sleep 0.2
        rec_running || break
    done
    file=$(cut -f2 "$rec_state" 2>/dev/null)
    rm -f "$rec_state"
    notify "Recording saved" "$file" "media-record"
}

rec_start() {
    kind="$1"
    if ! have wf-recorder; then
        notify "Recording failed" "wf-recorder is not installed"
        exit 1
    fi

    sleep "$settle"

    geom=""
    out=""
    if [ "$kind" = region ]; then
        have slurp || { notify "Recording failed" "slurp is not installed"; exit 1; }
        geom=$(pick_region) || exit 0
        [ -n "$geom" ] || exit 0
    else
        out=$(focused_output)
    fi

    mkdir -p "$videos_dir"
    file="$videos_dir/Recording_$(date +%Y-%m-%d_%H-%M-%S).mp4"

    set -- -f "$file"
    [ -n "$geom" ] && set -- "$@" -g "$geom"
    [ -n "$out" ] && set -- "$@" -o "$out"

    printf '%s\t%s\n' "$(date +%s)" "$file" > "$rec_state"

    # setsid (not "&") so the recorder keeps its default SIGINT handling and survives this script
    if have setsid; then
        setsid -f wf-recorder "$@" >/dev/null 2>&1
    else
        nohup wf-recorder "$@" >/dev/null 2>&1 &
    fi
    notify "Recording started" "Open the screenshot menu to stop" "media-record"
}

case "$1" in
    region|window|screen)
        take_shot "$@"
        ;;
    rec-screen|rec-region)
        if rec_running; then
            rec_stop
        else
            rec_start "${1#rec-}"
        fi
        ;;
    stop)
        rec_stop
        ;;
    status)
        rec_status
        ;;
    *)
        echo "usage: screenshot.sh region|window|screen [--copy] [--save] [--edit] [--cursor] [--delay N]" >&2
        echo "       screenshot.sh rec-screen|rec-region|stop|status" >&2
        exit 2
        ;;
esac

exit 0