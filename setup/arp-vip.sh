#!/bin/bash
# Pin the VIP to the edge MAC (the edge does not answer ARP for it).
# Usage: arp-vip.sh [edge_mac] [vip]   (no MAC: learn it from the edge's own IP)
# Retries until the edge answers, so it is safe to start at boot.
set -uo pipefail
EDGE_IP="${EDGE_IP:-10.10.1.2}"
MAC="${1:-}"; VIP="${2:-10.10.1.100}"
IF=$(ip -o -4 addr show | awk '/10\.10\.1\./{print $2; exit}')
for _ in $(seq 1 120); do
    if [ -z "${MAC}" ]; then
        ping -c1 -W1 "${EDGE_IP}" >/dev/null 2>&1 || true
        M=$(ip neigh show "${EDGE_IP}" dev "${IF}" | awk '/lladdr/{print $3; exit}')
    else
        M="${MAC}"
    fi
    if [ -n "${M}" ]; then
        ip neigh replace "${VIP}" lladdr "${M}" dev "${IF}" nud permanent
        echo "pinned ${VIP} -> ${M} on ${IF}"
        exit 0
    fi
    sleep 5
done
echo "arp-vip: edge ${EDGE_IP} never answered" >&2
exit 1
