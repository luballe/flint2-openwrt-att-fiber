#!/bin/sh
# Save the router configuration and its package list into ./backups (git-ignored).
# The archive contains the WiFi key, the root password hash and the SSH host
# keys: keep it private. Optional argument: a second host to copy it to.
#
#   scripts/backup.sh [user@host:dir]
set -eu
[ -f site.env ] && . ./site.env
ROUTER_SSH=${ROUTER_SSH:-flint}
umask 077; mkdir -p backups; ts=$(date +%Y%m%d-%H%M)
ssh "$ROUTER_SSH" 'sysupgrade -b /tmp/b.tgz >/dev/null 2>&1 && cat /tmp/b.tgz && rm /tmp/b.tgz' > "backups/config-$ts.tar.gz"
ssh "$ROUTER_SSH" 'apk list --installed 2>/dev/null | cut -d" " -f1 | sort' > "backups/packages-$ts.txt"
tar tzf "backups/config-$ts.tar.gz" >/dev/null     # fails if the archive is damaged
echo "backups/config-$ts.tar.gz ($(wc -c < "backups/config-$ts.tar.gz" | tr -d ' ') bytes)"
[ -n "${1:-}" ] && scp -q -p "backups/config-$ts.tar.gz" "backups/packages-$ts.txt" "$1" && echo "copied to $1"
exit 0
