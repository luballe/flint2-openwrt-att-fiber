#!/bin/sh
# Health check of the router, run from a workstation on the LAN.
# Prints one line per check and exits non-zero if any of them fails.
set -u
[ -f site.env ] && . ./site.env
ROUTER_SSH=${ROUTER_SSH:-flint}
MODEM_LAN_NET=${MODEM_LAN_NET:-192.168.50.0/24}
MODEM_PREFIX=$(echo "$MODEM_LAN_NET" | cut -d/ -f1 | cut -d. -f1-3).

ssh -o BatchMode=yes -o ConnectTimeout=8 "$ROUTER_SSH" MODEM_PREFIX="$MODEM_PREFIX" MODEM_IP="${MODEM_IP:-}" 'sh -s' <<'REMOTE'
fail=0
ok()  { echo "ok    $1"; }
bad() { echo "FAIL  $1"; fail=1; }
a=$(ifstatus wan | jsonfilter -e '@["ipv4-address"][0].address' 2>/dev/null)
case "$a" in
  "")               bad "WAN has no address" ;;
  "$MODEM_PREFIX"*) bad "WAN holds a private address from the modem (passthrough not active yet?)" ;;
  *)                ok  "WAN holds a public address" ;;
esac
ping -c2 -W2 1.1.1.1 >/dev/null 2>&1 && ok "internet reachable" || bad "internet not reachable"
nslookup openwrt.org 127.0.0.1 >/dev/null 2>&1 && ok "DNS resolves" || bad "DNS does not resolve"
[ "$(uci -q get firewall.@zone[1].input)" = DROP ] && ok "WAN input policy is DROP" || bad "WAN input policy is not DROP"
[ "$(uci -q get dropbear.main.PasswordAuth)" = off ] && ok "ssh password login is off" || bad "ssh password login is on"
grep -q '^root::' /etc/shadow && bad "root has an empty password" || ok "root has a password"
c=$(nft list chain inet fw4 private_wan_guard 2>/dev/null | grep -oE 'counter packets [0-9]+' | cut -d' ' -f3)
[ -n "$c" ] && ok "private-WAN guard loaded (dropped so far: $c)" || bad "private-WAN guard not loaded"
grep -q wan-public /etc/crontabs/root 2>/dev/null && pgrep crond >/dev/null && ok "WAN re-request job scheduled" || bad "WAN re-request job missing or cron stopped"
[ "$(ip -6 addr show scope global | grep -c inet6)" = 0 ] && ok "no global IPv6 address" || echo "note  IPv6 is active"
for d in phy0-ap0 phy1-ap0; do iwinfo $d info >/dev/null 2>&1 && ok "WiFi $d up, $(iwinfo $d assoclist | grep -c dBm) client(s)" || echo "note  WiFi $d is down"; done
[ -n "$MODEM_IP" ] && { ping -c1 -W2 "$MODEM_IP" >/dev/null 2>&1 && ok "modem admin address answers" || echo "note  modem admin address does not answer"; }
owut check 2>/dev/null | grep -qE 'up-to-date' && ok "packages up to date" || echo "note  package updates available (owut check)"
exit $fail
REMOTE
