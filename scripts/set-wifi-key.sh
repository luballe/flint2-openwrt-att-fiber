#!/bin/sh
# Ask for the WiFi key on the workstation without echoing it, and store it on the
# router for both bands. It does not turn the WiFi on and does not reload it:
#   ssh <router> wifi reload
#
# Why here and not on the router: OpenWrt's BusyBox has no `stty`, so a script on
# the router cannot hide what you type.
set -eu
[ -f site.env ] && . ./site.env
ROUTER_SSH=${ROUTER_SSH:-flint}

printf 'New WiFi key (12 to 63 characters): '; stty -echo; IFS= read -r A; stty echo; echo
printf 'Again: ';                              stty -echo; IFS= read -r B; stty echo; echo
[ "$A" = "$B" ] || { echo "They differ. Nothing changed."; exit 1; }
n=${#A}; [ "$n" -ge 12 ] && [ "$n" -le 63 ] || { echo "Must be 12 to 63 characters. Nothing changed."; exit 1; }

# The key travels on stdin, never on a command line.
printf '%s\n' "$A" | ssh -o BatchMode=yes "$ROUTER_SSH" '
  IFS= read -r K
  [ ${#K} -ge 12 ] || { echo "No key received. Nothing changed."; exit 1; }
  for i in default_radio0 default_radio1; do uci set wireless.$i.key="$K"; done
  uci commit wireless
  echo "Key stored for both bands. Run: wifi reload"'
