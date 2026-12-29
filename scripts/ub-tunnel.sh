#!/usr/bin/env bash
# ub-tunnel — route Universitas Brawijaya-only traffic through alpine-arun.
#
# alpine-arun egresses from 175.45.191.0/24, a UB public range, so services
# that accept any UB source IP become reachable from home. We use an SSH
# SOCKS5 tunnel instead of a Tailscale exit node: no admin approval, and the
# proxy is scoped to UB domains so all other traffic stays direct.
#
#   ub-tunnel.sh on        # start the SOCKS tunnel (systemd user service)
#   ub-tunnel.sh off       # stop the SOCKS tunnel
#   ub-tunnel.sh restart   # restart it
#   ub-tunnel.sh status    # tunnel/PAC state + egress IP
#   ub-tunnel.sh env       # print exports for the current shell
#   ub-tunnel.sh run CMD.. # run CMD with the UB proxy env set
#   ub-tunnel.sh pac-url   # print the PAC URL for a browser launch flag
#
# Two user services own the moving parts:
#   ub-tunnel.service  ssh -N -D 127.0.0.1:1080 alpine-arun (starts at login)
#   ub-pac.service     serves ub-proxy.pac on 127.0.0.1:8899 (always on)
#
# Browsers: Chromium/Brave/Vivaldi ignore GSettings here, so their desktop
# entries and the Vivaldi CLI wrapper pass
# --proxy-pac-url=http://127.0.0.1:8899/ub-proxy.pac. Firefox takes the PAC
# directly (Settings -> Network -> Automatic proxy configuration URL).
# Scope: *.ub.ac.id / *.brawijaya.ac.id and 175.45.184.0/21 (ub-proxy.pac).
set -uo pipefail

readonly PORT="${UB_SOCKS_PORT:-1080}"
readonly PAC_PORT="${UB_PAC_PORT:-8899}"
readonly PAC_URL="http://127.0.0.1:$PAC_PORT/ub-proxy.pac"

notify() {
    command -v notify-send >/dev/null 2>&1 && notify-send --transient --hint=boolean:swaync-bypass-dnd:true -a "UB Tunnel" "$@" >/dev/null 2>&1
    return 0
}

port_open() {
    (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

svc() { systemctl --user "$@" ub-tunnel.service 2>/dev/null; }

svc_active() { svc is-active --quiet; }

egress_ip() {
    local ip
    ip="$(timeout 12 curl -fsS --socks5-hostname "127.0.0.1:$PORT" \
        https://api.ipify.org 2>/dev/null)" || return 1
    printf '%s\n' "$ip"
}

cmd_on() {
    svc start || { printf 'failed to start ub-tunnel.service\n' >&2; return 1; }
    local ip
    if ip="$(egress_ip)"; then
        printf 'tunnel up (socks 127.0.0.1:%s)\n' "$PORT"
        printf 'egress via tunnel: %s\n' "$ip"
        notify "UB tunnel active" "egress ${ip} · scoped to ub.ac.id"
    else
        printf 'tunnel service started but egress check failed; see:\n' >&2
        printf '  journalctl --user -u ub-tunnel.service -n 20\n' >&2
        return 1
    fi
}

cmd_off() {
    svc stop || true
    printf 'tunnel stopped\n'
    notify "UB tunnel off" "traffic is direct again"
}

cmd_status() {
    local ip
    if svc_active; then printf 'tunnel:  running (ub-tunnel.service)\n'; else printf 'tunnel:  stopped\n'; fi
    if systemctl --user is-active --quiet ub-pac.service 2>/dev/null; then
        printf 'pac:     running (ub-pac.service)\n'
    else
        printf 'pac:     stopped\n'
    fi
    printf 'socks:   127.0.0.1:%s\n' "$PORT"
    printf 'pac url: %s\n' "$PAC_URL"
    if port_open "$PAC_PORT"; then printf 'pac port: open\n'; else printf 'pac port: closed\n'; fi
    if ip="$(egress_ip)"; then printf 'egress:  %s\n' "$ip"; else printf 'egress:  unreachable\n'; fi
}

cmd_env() {
    printf 'export ALL_PROXY=socks5h://127.0.0.1:%s\n' "$PORT"
    printf 'export all_proxy=socks5h://127.0.0.1:%s\n' "$PORT"
}

cmd_run() {
    [[ $# -gt 0 ]] || { printf 'usage: %s run CMD [ARGS...]\n' "${0##*/}" >&2; return 2; }
    port_open "$PORT" || { printf 'tunnel is not running; start it with `%s on`\n' "${0##*/}" >&2; return 1; }
    ALL_PROXY="socks5h://127.0.0.1:$PORT" all_proxy="socks5h://127.0.0.1:$PORT" "$@"
}

case "${1:-status}" in
    on)      cmd_on ;;
    off)     cmd_off ;;
    restart) svc restart >/dev/null 2>&1; sleep 1; cmd_status ;;
    status)  cmd_status ;;
    env)     cmd_env ;;
    pac-url) printf '%s\n' "$PAC_URL" ;;
    run)     shift; cmd_run "$@" ;;
    -h|--help|help)
        sed -n '2,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
        ;;
    *)
        printf 'unknown command: %s\n' "$1" >&2
        printf 'usage: %s {on|off|restart|status|env|pac-url|run CMD...}\n' "${0##*/}" >&2
        exit 2
        ;;
esac
