# 09. Troubleshooting

Symptoms met during this project, each with its cause. Most took longer to
understand than to fix.

## Network and routing

**Plugging the laptop into the new router kills its internet.**
macOS sends everything through the first service in its order, usually the wired
adapter. Give the adapter a manual address with no router, or move Wi-Fi above
it in the service order. See [02](02-install-openwrt.md).

**Tunnels handshake but lose most packets; browsing is fine.**
The gateway recorded the flows against the router's temporary private address.
See [06](06-private-wan-address.md). Quick fix on the tunnel's host:
`sudo wg set <if> listen-port 0`.

**No internet after a power cut; the router's WAN address is `192.168.50.x`.**
The gateway answered before it had broadband, possibly with a 24-hour lease.
`ssh flint ifup wan`. The cron job in [06](06-private-wan-address.md) does this
by itself.

**The gateway rejects the new LAN range: "Address conflicts with existing LAN
configuration".**
`192.168.2.x` is reserved for its guest network. Use another range. The form
keeps showing the rejected values; the gateway has not changed.

**The gateway's admin page is unreachable after turning its WiFi off.**
Your computer was reaching it over that WiFi. From the router's LAN it is at the
gateway's new address, through the router's WAN port.

**The guest-network switch on the gateway does not stay off.**
It is only saved while the 2.4 GHz radio is on. See
[04](04-att-bgw320-passthrough.md).

**One tunnel is dead after the cutover and the far end never sees its packets.**
Check the far end's firewall before blaming the router. `scripts/udp-hops.py`
shows whether packets to that exact port leave your network and how far they
get:

```
port 51820: 1:192.168.1.254  2:192.168.50.254  3:104.x.x  ...  9:51.x.x  10:51.x.x
port 51821: 1:192.168.1.254  2:192.168.50.254  3:104.x.x  ...  9:51.x.x  10:*
```

Both ports crossed the home network and the ISP and entered the cloud provider.
A capture on the destination machine saw the first port and not the second: the
provider's firewall had no rule for it. The tunnel had been working only because
its flow had never been interrupted since the rule was removed.

## Names

**`ssh host.local` or a page at `host.local` takes five seconds to start.**
The host has IPv6 disabled. A Mac asks for both the IPv4 and the IPv6 address of
an mDNS name and waits five seconds for the IPv6 answer that never comes.
Measured with curl: lookup 5.01 s by name, 0.005 s with `-4`. On a web page that
opens a new connection per request, the whole interface stutters each time the
browser's name cache expires. Use the router's names (`host.lan`) instead; they
resolved in about 4 ms.

**A host changed address and an SSH alias stopped working.**
Without a reservation, leases move. Reserve the address and point the alias at
`host.lan`.

## WiFi

**A device does not come back after the switch and the router's log shows no
attempt at all.**
It is not looking for this network. Here, the printer had been on the old
gateway's guest network, which no longer exists. A wrong key would show in
`logread` as `AP-STA-POSSIBLE-PSK-MISMATCH`; silence means a different network
name.

**An old device cannot join.**
Not seen here, but the usual cause is WPA3 mixed mode. Set the 2.4 GHz interface
to `psk2`:

```sh
ssh flint 'uci set wireless.default_radio0.encryption=psk2; uci commit wireless; wifi reload'
```

**Moving a printer without a screen to another network (Canon LBP6030w).**
It needs Canon's "MF/LBP Network Setup Tool" over USB. Things worth knowing:

- The tool sits for a couple of minutes on "Retrieving the printer
  information…". It is not stuck.
- When it finishes, the printer is associated with the WiFi and has taken a
  lease, but **does not answer on the network until it is switched off and on**.
  The tool says so on its last screen.
- WPS is not an option: this OpenWrt build has no WPS, and WPS was one of the
  things turned off for security.

## On the router

**A script fails with `stty: not found`, `timeout: not found` or
`pkill: not found`.**
BusyBox on this image does not include them. Read secrets on the workstation and
pipe them over SSH; run long commands in the background and `kill $!`.

**`tcpdump` on the router prints nothing when piped.**
Add `-l` (line-buffered), or the output is lost when the capture is killed.

**Log timestamps jump.**
The clock is wrong from boot until the first NTP synchronisation, which needs
the WAN.

**Services behind the router that depend on a cloud control plane stop after a
long outage.**
Here, CI agents hosting long-running jobs: after about 10 minutes offline the CI
service marked the jobs abandoned, and the processes ended. A watchdog on the
server that checks a health URL and restarts them made this a non-event. A
two-minute outage did not trigger it.
