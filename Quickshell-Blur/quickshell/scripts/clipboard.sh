#!/bin/sh
# Clipboard history helper for the Quickshell clipboard popup (uses cliphist).
#
#   clipboard.sh list [N]     newest first. Tab-separated: id, kind, text-or-image-path, extra
#                             kind is "text" or "image"; for images the 3rd column is the path of a
#                             decoded copy (for thumbnails) and extra is "png|800x600|1.2 KiB"
#   clipboard.sh copy <id>    put an entry back on the clipboard
#   clipboard.sh delete <id>  remove one entry
#   clipboard.sh wipe         clear the whole history
#
# Needs: cliphist, wl-clipboard (cliphist also wants xdg-utils to recognise image types)
# The history is filled by:  wl-paste --type text --watch cliphist store
#                            wl-paste --type image --watch cliphist store

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/clipboard"
tab=$(printf '\t')
cr=$(printf '\r')

have() {
    command -v "$1" >/dev/null 2>&1
}

# the exact "<id><tab><preview>" line cliphist expects back for an id
entry_line() {
    cliphist list | awk -F'\t' -v id="$1" '$1 == id { print; exit }'
}

cmd_list() {
    if ! have cliphist; then
        echo "!cliphist"
        return 0
    fi

    limit="${1:-40}"
    case "$limit" in
        ''|*[!0-9]*) limit=40 ;;
    esac

    mkdir -p "$cache_dir"
    seen="$cache_dir/.seen"
    : > "$seen"

    cliphist list | head -n "$limit" | while IFS= read -r line; do
        id=${line%%"$tab"*}
        preview=${line#*"$tab"}
        printf '%s\n' "$id" >> "$seen"

        kind=text
        extra=""

        case "$preview" in
            "[[ binary data "*)
                # "[[ binary data 1.2 KiB png 800x600 ]]"  ->  size, format, dimensions
                set -f
                set -- $preview
                set +f
                size="$4 $5"
                ext=""
                dims=""
                while [ $# -gt 0 ]; do
                    case "$1" in
                        png|jpg|jpeg|bmp|gif|webp|tif|tiff)
                            ext="$1"
                            dims="$2"
                            break
                            ;;
                    esac
                    shift
                done

                if [ -n "$ext" ]; then
                    file="$cache_dir/$id.$ext"
                    if [ ! -s "$file" ]; then
                        printf '%s\n' "$line" | cliphist decode > "$file" 2>/dev/null
                    fi
                    if [ -s "$file" ]; then
                        kind=image
                        preview="$file"
                        extra="$ext|$dims|$size"
                    fi
                fi
                ;;
        esac

        if [ "$kind" = text ]; then
            case "$preview" in
                *"$tab"*|*"$cr"*) preview=$(printf '%s' "$preview" | tr '\t\r' '  ') ;;
            esac
        fi

        printf '%s\t%s\t%s\t%s\n' "$id" "$kind" "$preview" "$extra"
    done

    # forget decoded images that are no longer in the list
    for f in "$cache_dir"/*; do
        [ -f "$f" ] || continue
        b=${f##*/}
        b=${b%.*}
        grep -qx "$b" "$seen" || rm -f "$f"
    done
}

cmd_copy() {
    id="$1"
    [ -n "$id" ] || exit 1
    have cliphist || exit 1
    line=$(entry_line "$id")
    [ -n "$line" ] || exit 1

    # a decoded copy in the cache means it's an image: tell wl-copy the type
    for f in "$cache_dir/$id".*; do
        [ -f "$f" ] || continue
        ext=${f##*.}
        case "$ext" in
            jpg) ext=jpeg ;;
            tif) ext=tiff ;;
        esac
        printf '%s\n' "$line" | cliphist decode | wl-copy --type "image/$ext"
        return 0
    done

    printf '%s\n' "$line" | cliphist decode | wl-copy
}

cmd_delete() {
    id="$1"
    [ -n "$id" ] || exit 1
    have cliphist || exit 1
    line=$(entry_line "$id")
    if [ -n "$line" ]; then
        printf '%s\n' "$line" | cliphist delete
    fi
    rm -f "$cache_dir/$id".* 2>/dev/null
}

cmd_wipe() {
    have cliphist || exit 1
    cliphist wipe
    rm -rf "$cache_dir"
}

case "$1" in
    list)
        cmd_list "$2"
        ;;
    copy)
        cmd_copy "$2"
        ;;
    delete)
        cmd_delete "$2"
        ;;
    wipe)
        cmd_wipe
        ;;
    *)
        echo "usage: clipboard.sh list [N] | copy <id> | delete <id> | wipe" >&2
        exit 2
        ;;
esac

exit 0
