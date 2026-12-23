#!/bin/sh
# Wallpaper helper for the Quickshell wallpaper popup.
#
#   set-wallpaper.sh <image>     set the wallpaper and remember it
#   set-wallpaper.sh --restore   re-apply the remembered wallpaper (run at login)
#   set-wallpaper.sh --current   print the remembered wallpaper path
#
# Environment overrides:
#   WALLPAPER_BACKEND     awww | swww | hyprpaper | swaybg   (default: auto-detect)
#   WALLPAPER_TRANSITION  grow | fade | wipe | center | outer | any | random | simple | none
#                         (awww / swww only, default: grow)

state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
state_file="$state_dir/wallpaper"
transition="${WALLPAPER_TRANSITION:-grow}"

case "$1" in
    --current)
        if [ -f "$state_file" ]; then
            cat "$state_file"
        else
            for tool in awww swww; do
                if command -v "$tool" >/dev/null 2>&1; then
                    "$tool" query 2>/dev/null | sed -n 's/.*image: //p' | head -n 1
                    break
                fi
            done
        fi
        exit 0
        ;;
    --restore)
        [ -f "$state_file" ] || exit 0
        img=$(cat "$state_file")
        transition=none
        ;;
    *)
        img="$1"
        ;;
esac

if [ -z "$img" ] || [ ! -f "$img" ]; then
    echo "set-wallpaper: image not found: $img" >&2
    exit 1
fi

mkdir -p "$state_dir"
printf '%s' "$img" > "$state_file"

# ── Pick a backend: a running daemon wins, then whatever is installed ──
backend="$WALLPAPER_BACKEND"
if [ -z "$backend" ]; then
    if   pgrep -x hyprpaper   >/dev/null 2>&1; then backend=hyprpaper
    elif pgrep -x awww-daemon >/dev/null 2>&1; then backend=awww
    elif pgrep -x swww-daemon >/dev/null 2>&1; then backend=swww
    elif pgrep -x swaybg      >/dev/null 2>&1; then backend=swaybg
    elif command -v awww      >/dev/null 2>&1; then backend=awww
    elif command -v swww      >/dev/null 2>&1; then backend=swww
    elif command -v hyprpaper >/dev/null 2>&1; then backend=hyprpaper
    elif command -v swaybg    >/dev/null 2>&1; then backend=swaybg
    fi
fi

# start the awww / swww daemon if it isn't running yet
ensure_daemon() {
    "$1" query >/dev/null 2>&1 && return 0
    nohup "$1-daemon" >/dev/null 2>&1 &
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        sleep 0.2
        "$1" query >/dev/null 2>&1 && return 0
    done
    return 1
}

case "$backend" in
    awww|swww)
        if ! ensure_daemon "$backend"; then
            echo "set-wallpaper: $backend-daemon did not start" >&2
            exit 1
        fi
        "$backend" img "$img" \
            --transition-type "$transition" \
            --transition-duration 1.2 \
            --transition-fps 60
        ;;
    hyprpaper)
        pgrep -x hyprpaper >/dev/null 2>&1 || { nohup hyprpaper >/dev/null 2>&1 & sleep 1; }
        monitors=$(hyprctl monitors 2>/dev/null | awk '$1 == "Monitor" { print $2 }')
        if [ -z "$monitors" ]; then
            hyprctl hyprpaper wallpaper ",$img" >/dev/null 2>&1
        else
            for mon in $monitors; do
                hyprctl hyprpaper wallpaper "$mon,$img" >/dev/null 2>&1
            done
        fi
        ;;
    swaybg)
        old=$(pgrep -x swaybg)
        nohup swaybg -i "$img" -m fill >/dev/null 2>&1 &
        sleep 0.3
        [ -n "$old" ] && kill $old 2>/dev/null
        ;;
    *)
        echo "set-wallpaper: no wallpaper tool found (install awww, swww, hyprpaper or swaybg)" >&2
        exit 1
        ;;
esac

exit 0