#!/bin/sh
# Run by cron every minute (see /etc/crontabs/root).
#
# If the router asks for a WAN address before the AT&T modem has broadband, the
# modem answers with a private address from its own LAN, sometimes with a
# 24-hour lease. The router would then keep it for 12 hours, and with the guard
# in /etc/nftables.d/20-private-wan-guard.nft that means no internet at all.
# While the WAN address is private, ask again.
#
# @MODEM_PREFIX@ is substituted by scripts/configure.sh (for example 192.168.50.).
a=$(ifstatus wan 2>/dev/null | jsonfilter -e '@["ipv4-address"][0].address' 2>/dev/null)
case "$a" in
  @MODEM_PREFIX@*) logger -t wan-public "WAN holds private address $a: requesting again"; ifup wan ;;
esac
