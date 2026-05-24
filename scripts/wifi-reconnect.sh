#!/usr/bin/env bash
# Monitors WiFi and reconnects automatically when the connection drops.
# Requires: nmcli (pre-installed on Ubuntu 18.04+)
# Usage: ./wifi-reconnect.sh [interface] [check_interval_seconds]

IFACE="${1:-}"           # e.g. wlan0, wlp2s0 — auto-detected if blank
INTERVAL="${2:-10}"      # seconds between connectivity checks
PING_HOST="8.8.8.8"     # host used to verify actual internet access
PING_TIMEOUT=3           # seconds before ping gives up
LOG_TAG="wifi-reconnect"

log() { logger -t "$LOG_TAG" "$*"; echo "[$(date '+%H:%M:%S')] $*"; }

# Detect the first active wireless interface if not provided
detect_iface() {
    nmcli -t -f DEVICE,TYPE device status 2>/dev/null \
        | awk -F: '$2=="wifi"{print $1; exit}'
}

is_connected() {
    ping -c1 -W"$PING_TIMEOUT" -I"$IFACE" "$PING_HOST" &>/dev/null
}

reconnect() {
    log "WiFi down on $IFACE — attempting reconnect…"
    # Bring the interface down then up so NetworkManager retries
    nmcli device disconnect "$IFACE" &>/dev/null
    sleep 2
    nmcli device connect "$IFACE" &>/dev/null
    sleep 5

    if is_connected; then
        log "Reconnected successfully on $IFACE."
    else
        log "Reconnect attempt failed. Will retry in ${INTERVAL}s."
    fi
}

# ── main ────────────────────────────────────────────────────────────────────

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo (nmcli needs root to reconnect)."
    exit 1
fi

if [[ -z "$IFACE" ]]; then
    IFACE="$(detect_iface)"
    if [[ -z "$IFACE" ]]; then
        echo "No wireless interface found. Pass one explicitly: $0 wlan0"
        exit 1
    fi
fi

log "Watching $IFACE every ${INTERVAL}s (ping $PING_HOST)."

while true; do
    if ! is_connected; then
        reconnect
    fi
    sleep "$INTERVAL"
done
