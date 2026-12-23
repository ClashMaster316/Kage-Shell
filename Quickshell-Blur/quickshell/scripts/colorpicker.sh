#!/bin/sh
# Color picker helper for the Quickshell color picker popup (uses hyprpicker).
#
#   colorpicker.sh pick [hex|rgb|hsl]   pick a color from the screen, remember it, copy it
#   colorpicker.sh list                 recent colors, newest first ("#rrggbb"); first line is
#                                       "!hyprpicker" if hyprpicker isn't installed
#   colorpicker.sh copy <text>          put text on the clipboard
#   colorpicker.sh remove <#rrggbb>     forget one color
#   colorpicker.sh clear                forget all colors
#
# Needs: hyprpicker, wl-clipboard.  Optional: notify-send
# Environment: COLORPICKER_SETTLE = seconds to wait before picking, so the popup is gone (default 0.5)

state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
history_file="$state_dir/colors"
max_colors=20
settle="${COLORPICKER_SETTLE:-0.5}"

have() {
    command -v "$1" >/dev/null 2>&1
}

notify() {   # notify <title> <body>
    have notify-send || return 0
    notify-send -a "Color picker" "$1" "$2"
}

# format_color <#rrggbb> <hex|rgb|hsl>
format_color() {
    awk -v hex="$1" -v fmt="$2" '
    function hv(c) { return index("0123456789abcdef", tolower(c)) - 1 }
    function byte(s) { return hv(substr(s, 1, 1)) * 16 + hv(substr(s, 2, 1)) }
    function round(x) { return int(x + 0.5) }
    BEGIN {
        h = substr(hex, 2)
        r = byte(substr(h, 1, 2))
        g = byte(substr(h, 3, 2))
        b = byte(substr(h, 5, 2))
        if (fmt == "rgb") {
            printf "rgb(%d, %d, %d)", r, g, b
            exit
        }
        if (fmt == "hsl") {
            rf = r / 255; gf = g / 255; bf = b / 255
            mx = rf; if (gf > mx) mx = gf; if (bf > mx) mx = bf
            mn = rf; if (gf < mn) mn = gf; if (bf < mn) mn = bf
            l = (mx + mn) / 2
            d = mx - mn
            hh = 0
            s = 0
            if (d != 0) {
                if (l > 0.5) s = d / (2 - mx - mn); else s = d / (mx + mn)
                if (mx == rf) { hh = (gf - bf) / d; if (gf < bf) hh += 6 }
                else if (mx == gf) hh = (bf - rf) / d + 2
                else hh = (rf - gf) / d + 4
                hh *= 60
            }
            printf "hsl(%d, %d%%, %d%%)", round(hh) % 360, round(s * 100), round(l * 100)
            exit
        }
        printf "%s", tolower(hex)
    }'
}

# newest first, no duplicates, capped
add_history() {
    mkdir -p "$state_dir"
    tmp="$history_file.tmp"
    {
        printf '%s\n' "$1"
        [ -f "$history_file" ] && grep -vix "$1" "$history_file"
    } | head -n "$max_colors" > "$tmp"
    mv "$tmp" "$history_file"
}

cmd_pick() {
    fmt="${1:-hex}"
    if ! have hyprpicker; then
        notify "Color picker" "hyprpicker is not installed"
        exit 1
    fi

    # let the popup finish closing before the screen is frozen
    sleep "$settle"

    # hyprpicker colors its output; pull the plain hex value out of it
    hex=$(NO_COLOR=1 hyprpicker -f hex 2>/dev/null | grep -oE '#[0-9a-fA-F]{6}' | head -n 1 | tr 'A-F' 'a-f')
    [ -n "$hex" ] || exit 0     # cancelled

    add_history "$hex"
    text=$(format_color "$hex" "$fmt")
    if have wl-copy; then
        printf '%s' "$text" | wl-copy
    fi
    notify "Color copied" "$text"
}

cmd_list() {
    have hyprpicker || echo "!hyprpicker"
    if [ -f "$history_file" ]; then
        grep -iE '^#[0-9a-f]{6}$' "$history_file"
    fi
    return 0
}

cmd_copy() {
    [ -n "$1" ] || exit 1
    have wl-copy || exit 1
    printf '%s' "$1" | wl-copy
}

cmd_remove() {
    [ -n "$1" ] || exit 1
    [ -f "$history_file" ] || exit 0
    grep -vix "$1" "$history_file" > "$history_file.tmp"
    mv "$history_file.tmp" "$history_file"
}

cmd_clear() {
    rm -f "$history_file"
}

case "$1" in
    pick)
        cmd_pick "$2"
        ;;
    list)
        cmd_list
        ;;
    copy)
        cmd_copy "$2"
        ;;
    remove)
        cmd_remove "$2"
        ;;
    clear)
        cmd_clear
        ;;
    *)
        echo "usage: colorpicker.sh pick [hex|rgb|hsl] | list | copy <text> | remove <#rrggbb> | clear" >&2
        exit 2
        ;;
esac

exit 0