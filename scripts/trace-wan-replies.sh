#!/bin/sh
# Runs ON THE ROUTER. Shows what the firewall does with packets arriving on the
# WAN port from a given UDP source port (for example a WireGuard endpoint's
# port). This is the check that found the problem described in docs/06: the
# replies were arriving addressed to the router's OLD private address.
#
#   ssh flint 'sh -s 51820' < scripts/trace-wan-replies.sh
#
# It adds a temporary table, traces for 15 seconds and removes the table.
PORT=${1:?usage: trace-wan-replies.sh <remote-udp-port> [wan-device]}
DEV=${2:-eth1}
nft add table inet dbg
nft "add chain inet dbg pre { type filter hook prerouting priority -350; }"
nft add rule inet dbg pre iifname "$DEV" udp sport "$PORT" meta nftrace set 1
nft monitor trace > /tmp/trace.txt 2>&1 & P=$!
sleep 15; kill $P
nft delete table inet dbg
# One line per distinct step; packet ids and checksums removed so repeats collapse.
grep 'trace id' /tmp/trace.txt | sed -E 's/trace id [0-9a-f]+ //; s/ip id [0-9]+ //; s/udp checksum [0-9]+ //; s/ether saddr [0-9a-f:]+ ether daddr [0-9a-f:]+ //' | sort | uniq -c | sort -rn | head -30
rm -f /tmp/trace.txt
