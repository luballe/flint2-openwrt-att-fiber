#!/bin/sh
# Runs ON THE ROUTER. Logs every change of WAN state for 20 minutes: which kind
# of address the WAN holds, whether the internet answers, and how many packets
# the private-WAN guard has dropped. Use it to watch a modem restart:
#
#   scp scripts/wan-watch.sh flint:/root/ && ssh flint '(/root/wan-watch.sh &)'
#
# To cover a restart of the router itself, add this line to /etc/rc.local before
# `exit 0`, and remove it afterwards:
#   (echo "--- boot $(date +%T)" >> /root/wan-watch.log; /root/wan-watch.sh >/dev/null 2>&1 &)
#
# BusyBox notes: no `timeout`, no `pkill`. Stop it with: kill $(pgrep -f wan-watch.sh)
MODEM_PREFIX=${MODEM_PREFIX:-192.168.50.}
L=/root/wan-watch.log; prev=""; i=0; c=0
while [ $i -lt 600 ]; do
  a=$(ifstatus wan | jsonfilter -e '@["ipv4-address"][0].address' 2>/dev/null)
  case "$a" in "$MODEM_PREFIX"*) t="PRIVATE $a";; "") t="no-address";; *) t="PUBLIC";; esac
  c=$(nft list chain inet fw4 private_wan_guard 2>/dev/null | grep -oE 'counter packets [0-9]+' | cut -d' ' -f3)
  ping -c1 -W1 1.1.1.1 >/dev/null 2>&1 && n=internet-yes || n=internet-no
  s="$t $n"
  [ "$s" != "$prev" ] && { echo "$(date +%T) $s dropped=$c" >> $L; prev="$s"; }
  i=$((i+1)); sleep 2
done
echo "$(date +%T) end dropped=$c" >> $L
