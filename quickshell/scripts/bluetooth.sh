#!/bin/sh
# Bluetooth helper for the Quickshell control panel (BlueZ / bluetoothctl).
#
#   bluetooth.sh list                 known and discovered devices, connected first. Tab-separated:
#                                     mac, paired (1/0), connected (1/0), name
#   bluetooth.sh scan                 look for nearby devices for ~12 seconds (runs in the background)
#   bluetooth.sh connect <mac>        pairs and trusts first if the device isn't paired yet, then
#                                     connects. Prints "ok" or "fail <reason>"
#   bluetooth.sh disconnect <mac>     prints "ok" or "fail <reason>"
#
# Needs: bluez (bluetoothctl)

tab=$(printf '\t')

have() {
    command -v "$1" >/dev/null 2>&1
}

# MAC addresses from "Device AA:BB:... Name" lines
macs_of() {
    grep '^Device' | awk '{ print $2 }'
}

paired_macs() {
    out=$(bluetoothctl devices Paired 2>/dev/null | macs_of)
    if [ -z "$out" ]; then
        out=$(bluetoothctl paired-devices 2>/dev/null | macs_of)   # older BlueZ
    fi
    printf '%s\n' "$out"
}

connected_macs() {
    bluetoothctl devices Connected 2>/dev/null | macs_of
}

cmd_list() {
    if ! have bluetoothctl; then
        echo "!bluetoothctl"
        return 0
    fi

    paired=$(paired_macs)
    connected=$(connected_macs)

    bluetoothctl devices 2>/dev/null | grep '^Device' | while read -r _ mac name; do
        [ -n "$mac" ] || continue

        # nearby gadgets that never announce a name show up as their own address: skip those
        dashed=$(printf '%s' "$mac" | tr ':' '-')
        [ -n "$name" ] || continue
        [ "$name" = "$dashed" ] && continue

        p=0
        c=0
        printf '%s\n' "$paired" | grep -qxF -- "$mac" && p=1
        printf '%s\n' "$connected" | grep -qxF -- "$mac" && c=1

        printf '%s\t%s\t%s\t%s\n' "$mac" "$p" "$c" "$name"
    done | sort -t "$tab" -k3,3nr -k2,2nr -k4,4f
}

cmd_scan() {
    have bluetoothctl || exit 0
    # setsid so the scan keeps going after this script exits
    if have setsid; then
        setsid -f bluetoothctl --timeout 12 scan on >/dev/null 2>&1
    else
        nohup bluetoothctl --timeout 12 scan on >/dev/null 2>&1 &
    fi
    return 0
}

cmd_connect() {
    mac="$1"
    if ! have bluetoothctl; then
        echo "fail bluetoothctl is not installed"
        return 0
    fi
    [ -n "$mac" ] || { echo "fail no device"; return 0; }

    if ! paired_macs | grep -qxF -- "$mac"; then
        if ! timeout 30 bluetoothctl pair "$mac" >/dev/null 2>&1; then
            echo "fail pairing failed"
            return 0
        fi
        bluetoothctl trust "$mac" >/dev/null 2>&1
    fi

    out=$(timeout 20 bluetoothctl connect "$mac" 2>&1)
    case "$out" in
        *"Connection successful"*)
            echo ok
            ;;
        *)
            echo "fail $(printf '%s' "$out" | tail -n 1)"
            ;;
    esac
}

cmd_disconnect() {
    mac="$1"
    have bluetoothctl || { echo "fail bluetoothctl is not installed"; return 0; }
    [ -n "$mac" ] || { echo "fail no device"; return 0; }

    out=$(timeout 15 bluetoothctl disconnect "$mac" 2>&1)
    case "$out" in
        *"Successful disconnected"*|*"Successfully disconnected"*)
            echo ok
            ;;
        *)
            echo "fail $(printf '%s' "$out" | tail -n 1)"
            ;;
    esac
}

case "$1" in
    list)
        cmd_list
        ;;
    scan)
        cmd_scan
        ;;
    connect)
        cmd_connect "$2"
        ;;
    disconnect)
        cmd_disconnect "$2"
        ;;
    *)
        echo "usage: bluetooth.sh list | scan | connect <mac> | disconnect <mac>" >&2
        exit 2
        ;;
esac

exit 0
