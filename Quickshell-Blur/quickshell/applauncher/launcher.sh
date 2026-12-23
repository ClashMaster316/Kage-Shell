#!/bin/sh
# Launch counts for the Quickshell app launcher (so the apps you use most come first).
#
#   launcher.sh list         one "<app id><TAB><launch count>" per line
#   launcher.sh bump <id>    count one more launch of <id>
#
# Counts are stored in ~/.cache/quickshell/launcher-usage and capped, so an app you
# used a lot a year ago doesn't stay on top forever.

state_dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
file="$state_dir/launcher-usage"
cap=40

cmd_list() {
    [ -f "$file" ] && cat "$file"
    return 0
}

cmd_bump() {
    id="$1"
    [ -n "$id" ] || exit 1
    mkdir -p "$state_dir"
    [ -f "$file" ] || : > "$file"

    tmp="$file.tmp.$$"
    awk -F'\t' -v OFS='\t' -v id="$id" -v cap="$cap" '
        $1 == id { $2 = ($2 + 1 > cap) ? cap : $2 + 1; found = 1 }
        { print }
        END { if (!found) print id, 1 }
    ' "$file" > "$tmp" && mv "$tmp" "$file"
}

case "$1" in
    list)
        cmd_list
        ;;
    bump)
        cmd_bump "$2"
        ;;
    *)
        echo "usage: launcher.sh list | bump <id>" >&2
        exit 2
        ;;
esac

exit 0
