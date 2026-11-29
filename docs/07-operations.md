# 07. Operations

## Back up the configuration

```sh
scripts/backup.sh                       # into ./backups (git-ignored)
scripts/backup.sh user@server:backups/  # and copy to a second machine
```

By hand:

```sh
ssh flint 'sysupgrade -b /tmp/b.tgz && cat /tmp/b.tgz && rm /tmp/b.tgz' > config-$(date +%Y%m%d).tar.gz
chmod 600 config-*.tar.gz
```

The archive holds `/etc/config/*`, the authorised SSH keys, `/etc/shadow`, the
router's SSH host keys and whatever is listed in `/etc/sysupgrade.conf`. That
means **the WiFi key in clear text and the root password hash**. Keep it private
and never commit it.

Back up after every configuration change. Check that the files you added are in
it:

```sh
tar tzf backups/config-*.tar.gz | grep -E 'nftables.d|wan-public|crontabs'
```

## Restore

```sh
scp backups/config-<date>.tar.gz flint:/tmp/r.tgz
ssh flint 'sysupgrade -r /tmp/r.tgz && reboot'
```

Or in LuCI: System → Backup / Flash Firmware → Restore backup.

On a freshly flashed router, restore first and you get the keys, the password
and the WiFi back in one step.

## Upgrade firmware and packages

OpenWrt 25.12 uses `apk` for packages and `owut` for upgrades. `owut` asks the
OpenWrt build service for an image containing the current release plus every
package you have installed, flashes it and restarts, keeping the configuration.

```sh
ssh flint owut check       # what is pending
ssh flint owut upgrade     # build, flash, reboot
```

- The whole house is offline for about three minutes.
- Back up first, and check for sessions in progress on the servers.
- Run it detached if your own connection goes through the router:
  `ssh flint '(owut upgrade > /tmp/owut.log 2>&1 &)'`.
- Tried on 2026-11-29 with 42 pending packages: the router came back with the
  public address, the configuration, the guard and the added packages intact.

Do not upgrade packages one by one with `apk upgrade`; on OpenWrt that can leave
kernel modules that do not match the kernel.

## Change the WiFi key

```sh
scripts/set-wifi-key.sh
ssh flint wifi reload
```

Every device then needs the new key.

## Add a device with a fixed address and a name

```sh
ssh flint '
  uci add dhcp host
  uci set dhcp.@host[-1].name="nas"
  uci add_list dhcp.@host[-1].mac="aa:bb:cc:00:00:09"
  uci set dhcp.@host[-1].ip="192.168.1.30"
  uci set dhcp.@host[-1].dns="1"
  uci commit dhcp && /etc/init.d/dnsmasq restart'
```

To reserve the address a device already has, take the MAC from the lease table
instead of typing it:

```sh
ssh flint 'cat /tmp/dhcp.leases'       # time, mac, address, hostname, client id
```

The device picks the reservation up at its next lease renewal, or when it
reconnects.

## Open a port to an internal machine

Add a `redirect` section to `/etc/config/firewall` on the model of `wg_home` in
[03](03-base-configuration.md), then `fw4 reload`. Nothing changes on the AT&T
gateway.

## See who is connected

```sh
ssh flint 'cat /tmp/dhcp.leases'                       # DHCP clients
ssh flint 'iwinfo phy0-ap0 assoclist; iwinfo phy1-ap0 assoclist'   # WiFi clients and signal
ssh flint 'logread | grep hostapd | tail -20'          # joins, leaves, failed keys
```

A device that fails with the wrong key shows up as
`AP-STA-POSSIBLE-PSK-MISMATCH`. A device that never appears at all is not trying
this network.

## Shut the router down

```sh
ssh flint poweroff
```

Wait ten seconds before removing power. The LED may stay lit.

## Restart order after a power cut

None is needed. With the guard and the cron job ([06](06-private-wan-address.md))
the router sorts itself out whichever device comes up first. Putting the gateway
and the router on a UPS avoids most restarts in the first place.

## Recovery

- Router boots but is misconfigured: restore a backup.
- Router does not boot: U-Boot web recovery ([02](02-install-openwrt.md)).
- No internet and the WAN address is `192.168.50.x`: the gateway is not in
  passthrough, or has no broadband. Check its page at `http://192.168.50.254`.
  To get online while you sort it out, remove the guard
  ([06](06-private-wan-address.md)).
