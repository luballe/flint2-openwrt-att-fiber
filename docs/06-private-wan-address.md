# 06. The private WAN address problem

The part of this project that was not planned, and the reason this repository
exists.

## Symptom

Right after the cutover:

- Web browsing, DNS and pings to the internet: normal, 0 % loss.
- WireGuard tunnels from the home server to cloud machines: handshakes
  succeeded now and then, pings through the tunnels lost 20 % to 100 %.
- One tunnel recovered after the AT&T gateway was restarted. The others did not.

## Cause

Two facts combine.

**1. The gateway gives the router a private address first.** In IP Passthrough
(`DHCPS-fixed`) the BGW320 hands the router's WAN port the public address only
once it has broadband. Before that, and during the moments before passthrough is
first enabled, a request from the router is answered with a private address from
the gateway's own LAN, `192.168.50.x` here.

**2. The gateway remembers which inside address a connection came from.** Even
in passthrough it keeps a connection table. A UDP flow that first leaves while
the router holds the private address is recorded as belonging to that private
address. Replies are sent there, forever, as long as the flow stays alive.

A WireGuard tunnel with a fixed source port retries every five seconds, so its
flow never goes idle and the gateway's entry never expires. When the router
later receives the public address, the tunnel's replies keep arriving at the
router's WAN port **addressed to the private address it no longer has**, and the
router drops them.

Ordinary traffic does not notice: each new connection uses a new source port and
gets a correct entry.

## How it was found

Each step ruled something out. The commands are the ones used.

**Count tunnel packets in each direction on the router's WAN port.** A temporary
nftables table with four counters, for 150 seconds:

```sh
nft add table inet dbg
nft "add chain inet dbg pre  { type filter hook prerouting  priority -300; }"
nft "add chain inet dbg post { type filter hook postrouting priority  300; }"
nft add rule inet dbg pre  iifname eth1 udp sport 51820 counter
nft add rule inet dbg post oifname eth1 udp dport 51820 counter
sleep 150; nft list table inet dbg; nft delete table inet dbg
```

Result: 25 packets out, 3 in. The replies were being lost before or at the
router.

**Ask the far end.** On a machine at the other end of one tunnel,
`wg show <if> latest-handshakes` showed a handshake two seconds old while the
home server's side showed 160 seconds. The far end was receiving and answering.

**Rule out the router's own connection tracking.** `conntrack -L -p udp` showed
the flows correctly translated to the public address. Not the router's NAT.

**Rule out a second device using the same keys.** No other host on the LAN was
talking to those ports (`conntrack -L` again, by source address).

**Capture on both sides of the router.** `tcpdump -i eth1` saw a reply for every
handshake. `tcpdump -i br-lan` saw none going to the server. The router was
receiving the replies and not forwarding them.

**Trace one reply through the firewall.** This is the step that showed it
([`scripts/trace-wan-replies.sh`](../scripts/trace-wan-replies.sh)):

```sh
nft add table inet dbg
nft "add chain inet dbg pre { type filter hook prerouting priority -350; }"
nft add rule inet dbg pre iifname eth1 udp sport 51820 meta nftrace set 1
nft monitor trace
```

```
inet fw4 prerouting packet: iif "eth1" ip saddr <cloud> ip daddr 192.168.50.67 ... udp
inet fw4 forward    packet: iif "eth1" oif "eth1" ...
inet fw4 drop_to_wan rule oifname "eth1" counter ... drop
```

The destination address was `192.168.50.67`: the private address the router had
held for a few seconds. The router, now holding the public address, treated the
packet as something to route back out of the WAN and dropped it.

## Immediate fix

Give the affected tunnel a new source port, on the machine that owns it. Nothing
is restarted; the next handshake goes out as a new flow and the gateway records
it correctly:

```sh
sudo wg set wg0 listen-port 0        # 0 = pick a random free port
```

If the interface has `ListenPort` in its configuration file, it returns to that
port when its service restarts. By then the stale entry has usually expired.

## Prevention, part 1: send nothing while the address is private

[`router/etc/nftables.d/20-private-wan-guard.nft`](../router/etc/nftables.d/20-private-wan-guard.nft):

```nft
chain private_wan_guard {
	type filter hook postrouting priority srcnat + 10; policy accept;
	oifname "eth1" ip saddr 192.168.50.0/24 ip daddr != 192.168.50.0/24 counter drop
}
```

firewall4 includes every `*.nft` file in `/etc/nftables.d/` inside its own
`table inet fw4`, so this is all the file needs. The chain runs after source
NAT. While the WAN holds a private address, masqueraded packets carry that
address as their source and are dropped here, before the gateway ever sees them.
No flow is recorded with the wrong address. Traffic to the gateway itself (DHCP
renewals, its web page) is let through.

**The trade-off.** If the gateway ever stops being in passthrough mode, after a
factory reset for example, the router will hold a private address permanently
and **the house has no internet** until the guard is removed:

```sh
ssh flint 'rm /etc/nftables.d/20-private-wan-guard.nft && fw4 reload'
```

Add `/etc/nftables.d/` to `/etc/sysupgrade.conf` so the file survives upgrades
and is included in backups. `configure.sh` does.

## Prevention, part 2: ask again while the address is private

The guard alone turned out not to be enough. On one restart the gateway answered
the router's first request with a private address and a **24-hour lease**. The
router would not have asked again for 12 hours. With the guard in place, that
meant no internet at all, and it stayed that way for six minutes until it was
noticed and `ifup wan` was run by hand.

[`router/root/wan-public.sh`](../router/root/wan-public.sh), run by cron every
minute:

```sh
a=$(ifstatus wan | jsonfilter -e '@["ipv4-address"][0].address')
case "$a" in
  192.168.50.*) logger -t wan-public "WAN holds private address $a: requesting again"; ifup wan ;;
esac
```

`/etc/crontabs/root`:

```
* * * * * /root/wan-public.sh
```

Enable cron (`/etc/init.d/cron enable; /etc/init.d/cron start`); on OpenWrt it
does not run until a crontab exists.

## Tests

[`scripts/wan-watch.sh`](../scripts/wan-watch.sh) ran on the router and logged
each change of WAN state.

**Test 1: gateway on first, router on when the gateway's light was steady.**
Guard installed, cron job not yet written.

```
16:25:42 no-address internet-no dropped=0
16:25:50 PRIVATE 192.168.50.67 internet-no dropped=0      <- 24-hour lease
16:31:57 PUBLIC internet-yes dropped=0                    <- after a manual `ifup wan`
```

The guard dropped about 14,000 packets in those six minutes. Once the address
was public, every tunnel reconnected by itself with 0 % loss: the guard had kept
the gateway's table clean. This test is what showed part 2 was needed. "Steady
light" on the gateway does not mean it has broadband.

**Test 2: both powered on at the same moment**, as after a power cut. Guard and
cron job installed.

```
16:32:27 no-address internet-no dropped=0
16:33:23 PRIVATE 192.168.50.67 internet-no dropped=0      <- 30-second lease this time
16:34:00 wan-public: WAN holds private address: requesting again
16:34:32 no-address internet-no dropped=288
16:34:36 PUBLIC internet-yes dropped=0
```

Internet was back by itself about two minutes after power-on. All tunnels
reconnected without loss and without anyone touching the server. The CI agents
on the server reconnected before their jobs were declared abandoned.

(The router's clock was not yet synchronised in the first lines of each log, so
only the differences between timestamps mean anything.)

## Checking it later

```sh
ssh flint 'nft list chain inet fw4 private_wan_guard'     # counter: packets dropped since boot
ssh flint 'logread | grep wan-public'                     # times the address had to be requested again
```

## Does this apply to you?

It should apply to any router behind a BGW320 in passthrough that has
long-lived UDP flows with a fixed source port: site-to-site VPNs, WireGuard with
`PersistentKeepalive`, some VoIP. It was observed on one unit with firmware
6.35.8; other firmware versions may behave differently. The guard's subnet must
match the gateway's own LAN.
