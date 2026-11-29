#!/bin/sh
# Generate (and optionally apply) the OpenWrt configuration described in docs/03.
#
#   scripts/configure.sh --print     # write the router-side script to stdout, change nothing
#   scripts/configure.sh --apply     # run it on the router over ssh (key login must already work)
#
# Reads ./site.env (see site.env.example). Run from the repository root, on your
# workstation, not on the router.
#
# What it does NOT do, on purpose:
#   - set the root password        -> ssh -t <router> passwd
#   - set the WiFi key             -> scripts/set-wifi-key.sh
#   - turn the WiFi on             -> see docs/05 (cutover)
# The WiFi is left DISABLED with a random throw-away key, so the router can be
# prepared on a desk without clashing with the network it will replace.
set -eu

mode=${1:-}
case "$mode" in --print|--apply) ;; *) echo "usage: $0 --print | --apply" >&2; exit 2 ;; esac
[ -f site.env ] || { echo "site.env not found (copy site.env.example)" >&2; exit 1; }
# shellcheck disable=SC1091
. ./site.env

WAN_DEV=${WAN_DEV:-eth1}                       # GL-MT6000: the port labelled WAN
MODEM_PREFIX=$(echo "$MODEM_LAN_NET" | cut -d/ -f1 | cut -d. -f1-3).

gen() {
cat <<HEAD
set -e
# --- system
uci set system.@system[0].hostname='$ROUTER_HOSTNAME'
uci set system.@system[0].zonename='$ZONENAME'
uci set system.@system[0].timezone='$TIMEZONE'
# --- ssh: keys only, LAN only
uci set dropbear.main.PasswordAuth='off'
uci set dropbear.main.RootPasswordAuth='off'
uci set dropbear.main.Interface='lan'
# --- LAN address
uci set network.lan.ipaddr='$ROUTER_LAN_IP/$ROUTER_LAN_PREFIX'
# --- IPv6 off (see docs/03 for how to turn it back on)
uci set network.wan6.disabled='1'
uci -q delete network.lan.ip6assign || true
uci -q delete network.globals.ula_prefix || true
uci set dhcp.lan.dhcpv6='disabled'
uci set dhcp.lan.ra='disabled'
uci -q delete dhcp.lan.ra_flags || true
uci -q delete dhcp.lan.ra_slaac || true
# --- DHCP range and reservations (each reservation also gets a <name>.lan DNS record)
uci set dhcp.lan.start='$DHCP_START'
uci set dhcp.lan.limit='$DHCP_LIMIT'
uci set dhcp.lan.leasetime='12h'
while uci -q delete dhcp.@host[0]; do :; done
HEAD
echo "$RESERVATIONS" | while read -r name mac ip mac2; do
  [ -n "${name:-}" ] || continue
  echo "uci add dhcp host >/dev/null"
  echo "uci set dhcp.@host[-1].name='$name'"
  echo "uci add_list dhcp.@host[-1].mac='$mac'"
  [ -n "${mac2:-}" ] && echo "uci add_list dhcp.@host[-1].mac='$mac2'"
  echo "uci set dhcp.@host[-1].ip='$ip'"
  echo "uci set dhcp.@host[-1].dns='1'"
done
cat <<FW
# --- firewall: drop by default, drop invalid, drop everything inbound on WAN
uci set firewall.@defaults[0].input='DROP'
uci set firewall.@defaults[0].forward='DROP'
uci set firewall.@defaults[0].drop_invalid='1'
uci set firewall.@zone[1].input='DROP'
uci -q delete firewall.wg_home || true
FW
if [ -n "${WG_PORT:-}" ]; then cat <<WG
uci set firewall.wg_home=redirect
uci set firewall.wg_home.name='WireGuard to home server'
uci set firewall.wg_home.target='DNAT'
uci set firewall.wg_home.src='wan'
uci set firewall.wg_home.dest='lan'
uci set firewall.wg_home.proto='udp'
uci set firewall.wg_home.src_dport='$WG_PORT'
uci set firewall.wg_home.dest_ip='$WG_SERVER_IP'
uci set firewall.wg_home.dest_port='$WG_PORT'
WG
fi
cat <<WIFI
# --- WiFi: configured but DISABLED, with a random throw-away key
K=\$(head -c 24 /dev/urandom | hexdump -e '24/1 "%02x"')
for r in radio0 radio1; do
  uci set wireless.\$r.country='$WIFI_COUNTRY'
  uci set wireless.\$r.cell_density='0'
  uci set wireless.default_\$r.ssid='$WIFI_SSID'
  uci set wireless.default_\$r.encryption='sae-mixed'
  uci set wireless.default_\$r.ieee80211w='1'
  uci set wireless.default_\$r.key="\$K"
  uci set wireless.default_\$r.disabled='1'
done
uci set wireless.radio0.channel='auto'
uci set wireless.radio0.htmode='HE20'
uci set wireless.radio1.channel='36'
uci set wireless.radio1.htmode='HE80'
uci commit
# --- guard against the modem's private-address window (docs/06)
cat > /etc/nftables.d/20-private-wan-guard.nft <<'NFT'
WIFI
sed -e "s|@WAN_DEV@|$WAN_DEV|g" -e "s|@MODEM_LAN_NET@|$MODEM_LAN_NET|g" router/etc/nftables.d/20-private-wan-guard.nft
echo "NFT"
echo "cat > /root/wan-public.sh <<'SH'"
sed -e "s|@MODEM_PREFIX@|$MODEM_PREFIX|g" router/root/wan-public.sh
cat <<'TAIL'
SH
chmod 700 /root/wan-public.sh
grep -q wan-public /etc/crontabs/root 2>/dev/null || echo '* * * * * /root/wan-public.sh' >> /etc/crontabs/root
for f in /etc/nftables.d/ /root/wan-public.sh; do grep -qx "$f" /etc/sysupgrade.conf || echo "$f" >> /etc/sysupgrade.conf; done
fw4 check
/etc/init.d/cron enable; /etc/init.d/cron restart
/etc/init.d/system reload; /etc/init.d/dropbear restart
/etc/init.d/firewall restart >/dev/null 2>&1; /etc/init.d/dnsmasq restart
echo "CONFIG_OK. The LAN address changes on the next line; reconnect to the new one."
(sleep 1; /etc/init.d/network restart) &
TAIL
}

if [ "$mode" = --print ]; then gen; else gen | ssh "$ROUTER_SSH" 'sh -s'; fi
