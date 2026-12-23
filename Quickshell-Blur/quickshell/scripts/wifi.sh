#!/bin/sh
# Wi-Fi helper for the Quickshell control panel (NetworkManager / nmcli).
#
#   wifi.sh list                       networks in range, best first. Tab-separated:
#                                      in-use (1/0), signal (0-100), secured (1/0), saved (1/0), ssid
#   wifi.sh rescan                     ask NetworkManager to scan again
#   wifi.sh connect <ssid> [password]  connect; saved and open networks need no password.
#                                      Prints "ok" or "fail <reason>"
#   wifi.sh disconnect                 disconnect the Wi-Fi device. Prints "ok" or "fail <reason>"
#
# Needs: NetworkManager (nmcli)

tab=$(printf '\t')

have() {
    command -v "$1" >/dev/null 2>&1
}

# nmcli's terse mode writes a literal colon in a name as "\:"
unescape() {
    sed 's/\\:/:/g; s/\\\\/\\/g'
}

# names of the Wi-Fi networks you have a saved profile for, one per line
saved_names() {
    nmcli -t -f NAME,TYPE connection show 2>/dev/null \
        | awk -F: '$NF == "802-11-wireless" || $NF == "wifi" { sub(/:[^:]*$/, ""); print }' \
        | unescape
}

cmd_list() {
    if ! have nmcli; then
        echo "!nmcli"
        return 0
    fi

    saved=$(saved_names)

    nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list 2>/dev/null | while IFS=: read -r inuse signal security ssid; do
        ssid=$(printf '%s' "$ssid" | unescape)
        [ -n "$ssid" ] || continue

        use=0
        [ "$inuse" = "*" ] && use=1

        sec=1
        case "$security" in
            ""|"--") sec=0 ;;
        esac

        sav=0
        if printf '%s\n' "$saved" | grep -qxF -- "$ssid"; then
            sav=1
        fi

        printf '%s\t%s\t%s\t%s\t%s\n' "$use" "${signal:-0}" "$sec" "$sav" "$ssid"
    done | sort -t "$tab" -k1,1nr -k2,2nr | awk -F'\t' '!seen[$5]++'
}

cmd_rescan() {
    have nmcli || exit 0
    nmcli dev wifi rescan >/dev/null 2>&1
    return 0
}

cmd_connect() {
    ssid="$1"
    pw="$2"
    if ! have nmcli; then
        echo "fail nmcli is not installed"
        return 0
    fi
    [ -n "$ssid" ] || { echo "fail no network"; return 0; }

    if [ -n "$pw" ]; then
        out=$(nmcli --wait 25 dev wifi connect "$ssid" password "$pw" 2>&1)
    else
        out=$(nmcli --wait 25 dev wifi connect "$ssid" 2>&1)
    fi
    status=$?

    if [ "$status" -eq 0 ]; then
        echo ok
    else
        echo "fail $(printf '%s' "$out" | tail -n 1)"
    fi
}

cmd_disconnect() {
    if ! have nmcli; then
        echo "fail nmcli is not installed"
        return 0
    fi
    dev=$(nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: '$2 == "wifi" { print $1; exit }')
    [ -n "$dev" ] || { echo "fail no Wi-Fi device"; return 0; }

    if out=$(nmcli dev disconnect "$dev" 2>&1); then
        echo ok
    else
        echo "fail $(printf '%s' "$out" | tail -n 1)"
    fi
}

case "$1" in
    list)
        cmd_list
        ;;
    rescan)
        cmd_rescan
        ;;
    connect)
        cmd_connect "$2" "$3"
        ;;
    disconnect)
        cmd_disconnect
        ;;
    *)
        echo "usage: wifi.sh list | rescan | connect <ssid> [password] | disconnect" >&2
        exit 2
        ;;
esac

exit 0
