#!/bin/bash
# Run on client and attacker: the edge does not answer ARP for the VIP, so pin
# it to the edge MAC. Usage: arp-vip.sh <edge_mac> [vip]
set -euo pipefail
MAC="${1:?edge mac}"; VIP="${2:-10.10.1.100}"
IF=$(ip -o -4 addr show | awk '/10\.10\.1\./{print $2; exit}')
sudo ip neigh replace "${VIP}" lladdr "${MAC}" dev "${IF}" nud permanent
echo "pinned ${VIP} -> ${MAC} on ${IF}"
