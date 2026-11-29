# 03. Base configuration

Everything below is applied by [`scripts/configure.sh`](../scripts/configure.sh)
from the values in `site.env`. This page explains each group of settings: what
it is, why, and how to check it. OpenWrt keeps its configuration in
`/etc/config/*`; `uci show <file>` prints it.

The router is configured **before** it is connected to the internet or to the
home network, with only a workstation attached.

## System

```sh
uci set system.@system[0].hostname='flint'
uci set system.@system[0].zonename='America/Chicago'
uci set system.@system[0].timezone='CST6CDT,M3.2.0,M11.1.0'
```

The clock is wrong until the router reaches an NTP server, so log timestamps
from the desk phase are meaningless.

## SSH: keys only, LAN only

```sh
uci set dropbear.main.PasswordAuth='off'
uci set dropbear.main.RootPasswordAuth='off'
uci set dropbear.main.Interface='lan'
```

Install the key and test it **before** this (see [02](02-install-openwrt.md)).
Check afterwards that a password login is refused:

```sh
ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password flint true
# Permission denied (publickey).
```

## LAN address

```sh
uci set network.lan.ipaddr='192.168.1.254/24'
```

The router takes the address the AT&T gateway had, so nothing on the network
needs to learn a new gateway. This is the last change applied, because the
session that applies it is cut off by it.

## IPv6 off

```sh
uci set network.wan6.disabled='1'
uci -q delete network.lan.ip6assign
uci -q delete network.globals.ula_prefix
uci set dhcp.lan.dhcpv6='disabled'
uci set dhcp.lan.ra='disabled'
```

To turn it back on later: enable `wan6`, set `network.lan.ip6assign='60'`, and
set `dhcp.lan.ra` and `dhcp.lan.dhcpv6` to `server`. OpenWrt's firewall drops
unsolicited inbound IPv6 by default, so enabling it does not expose the LAN.

One side effect of having no IPv6 on a host, seen before the router arrived: a
Mac resolving `name.local` waits **five seconds** for an IPv6 answer that never
comes. See [09](09-troubleshooting.md). Local DNS names from the router avoid it.

## DHCP, reservations and local names

```sh
uci set dhcp.lan.start='64'
uci set dhcp.lan.limit='190'      # .64 to .253, the same range the gateway used
uci set dhcp.lan.leasetime='12h'

uci add dhcp host
uci set dhcp.@host[-1].name='server'
uci add_list dhcp.@host[-1].mac='aa:bb:cc:00:00:01'
uci set dhcp.@host[-1].ip='192.168.1.10'
uci set dhcp.@host[-1].dns='1'
```

- Keeping the old range avoids address clashes with leases devices still hold.
- `dns '1'` makes dnsmasq answer `server.lan` as well as hand out the address.
  The local domain is `lan` by default.
- A host with two interfaces (a Raspberry Pi with WiFi and Ethernet) can have
  both MAC addresses in one reservation.
- A host configured statically never asks for a lease, but a reservation still
  gives it a name and stops the address being handed to something else.

Check:

```sh
ssh flint 'nslookup server.lan 127.0.0.1'
```

MAC addresses were collected from each host over SSH
(`cat /sys/class/net/<if>/address`) straight into a private file; none was typed
or printed.

## Firewall

OpenWrt's defaults already reject everything inbound on the WAN. Three changes
make the router silent rather than polite, and add the one forward:

```sh
uci set firewall.@defaults[0].input='DROP'
uci set firewall.@defaults[0].forward='DROP'
uci set firewall.@defaults[0].drop_invalid='1'
uci set firewall.@zone[1].input='DROP'          # zone 'wan'

uci set firewall.wg_home=redirect
uci set firewall.wg_home.target='DNAT'
uci set firewall.wg_home.src='wan'
uci set firewall.wg_home.dest='lan'
uci set firewall.wg_home.proto='udp'
uci set firewall.wg_home.src_dport='51820'
uci set firewall.wg_home.dest_ip='192.168.1.10'
uci set firewall.wg_home.dest_port='51820'
```

- `DROP` instead of `REJECT`: a probe from outside gets no answer at all.
- The default rule `Allow-Ping` on the WAN zone was left in place. In this
  installation the public address still does not answer pings, because the AT&T
  box drops them before they reach the router.
- There is no UPnP: OpenWrt does not install it, and it was not added.
- In passthrough the AT&T box forwards everything to the router, so port
  forwards live here and nowhere else.

The file `/etc/nftables.d/20-private-wan-guard.nft` is part of the firewall too;
it has its own page, [06](06-private-wan-address.md).

## WiFi

```sh
for r in radio0 radio1; do
  uci set wireless.$r.country='US'
  uci set wireless.default_$r.ssid='example-home'
  uci set wireless.default_$r.encryption='sae-mixed'   # WPA2 and WPA3
  uci set wireless.default_$r.ieee80211w='1'           # management frame protection: optional
  uci set wireless.default_$r.disabled='1'             # stays off until the cutover
done
uci set wireless.radio0.channel='auto'; uci set wireless.radio0.htmode='HE20'   # 2.4 GHz
uci set wireless.radio1.channel='36';   uci set wireless.radio1.htmode='HE80'   # 5 GHz
```

- **Set the country code before enabling any radio.** The wiki insists on it.
- `sae-mixed` worked with everything in the house, including a 2014 laser
  printer that only speaks WPA2 on 2.4 GHz. If an old device cannot join, set
  the 2.4 GHz interface to `psk2` and leave 5 GHz mixed.
- Channel 36 at 80 MHz avoids DFS channels, so the 5 GHz radio comes up at once
  after a restart.
- The key is set separately with [`scripts/set-wifi-key.sh`](../scripts/set-wifi-key.sh),
  which never displays it. Until then the interfaces carry a random key.

**Why the WiFi stays off until the cutover:** with the same network name as the
old gateway and a different key, every device in the house would try the new
router, fail, and some would ask for the password. With the same name and the
same key they would roam to a router that has no internet yet.

## Packages added

`conntrack` and `tcpdump`, for diagnosis. `owut` (the upgrade tool) and `luci-ssl`
are part of the default image.

## Result

```sh
scripts/verify.sh
```

prints one line per check; see [08](08-verification.md).
