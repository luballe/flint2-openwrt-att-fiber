# 04. The AT&T BGW320 in IP Passthrough

The BGW320-500 cannot be replaced: it authenticates the fibre connection. It can
be turned into something close to a modem. Three changes, all in its web
interface, all requiring the **Device Access Code** from the label on the unit.

There is no SSH, telnet or API. A full TCP scan from the LAN finds ports 53, 80
and 443 only.

## Order matters

1. Renumber the gateway's LAN **first**, while the old network is still in place.
2. Connect the new router's WAN port to a LAN port of the gateway.
3. Enable passthrough towards the router.
4. Turn the gateway's WiFi off **last**, and only when the computer you are using
   has another way to reach the gateway's page (a cable to the new router).

If you do step 3 before step 1, the new router's WAN and LAN are in the same
address range and nothing routes.

## 1. Move the gateway's own LAN

*Home Network → Subnets & DHCP*

| Field | Value |
|---|---|
| Device IPv4 Address | `192.168.50.254` |
| Subnet Mask | `255.255.255.0` |
| DHCPv4 Start Address | `192.168.50.64` |
| DHCPv4 End Address | `192.168.50.253` |

Leave *Public Subnet* and *Cascaded Router* alone.

**`192.168.2.x` is refused.** The gateway answers "Address conflicts with
existing LAN configuration": it reserves that range for its guest network. After
a refused save the form keeps showing the values you typed even though nothing
changed, which is confusing; the gateway still answers at its old address.

When the save succeeds, the page stops responding at the old address and every
device on DHCP gets a new lease in the new range. Anything with a static address
in the old range is cut off from here until it is moved to the new router.

## 2. IP Passthrough

*Firewall → IP Passthrough*

| Field | Value |
|---|---|
| Allocation Mode | `Passthrough` |
| Passthrough Mode | `DHCPS-fixed` |
| Passthrough Fixed MAC Address | the router's WAN port, chosen from the device list |
| Passthrough DHCP Lease | default (10 minutes) |

The router appears in the device list by its hostname once its WAN port has
asked the gateway for an address. No restart of the gateway is required; its
status page then shows "IP Passthrough Status: On (public IP address)".

The router keeps the private address it already had until it asks again:

```sh
ssh flint ifup wan
```

After that the router's WAN holds the public address, and the gateway's page is
still reachable from the home LAN at `http://192.168.50.254`, routed out through
the WAN port.

## 3. Remove port forwards and turn the WiFi off

*Firewall → NAT/Gaming:* delete every entry. In passthrough they no longer apply;
forwards are configured on the router.

*Home Network → Wi-Fi → Advanced Options:* both radios `Off`, and the guest
network `Off`.

**Quirk:** the guest-network switch is only saved while the 2.4 GHz radio is on.
With the radio already off, the page accepts the change and silently discards it.
The sequence that works: radio on, guest off, save, radio off, save. The main
network broadcasts for about a minute in the middle.

The status page may go on listing WiFi clients for a while after the radios are
off. They are stale entries.

## What stays on the gateway

These were set during the earlier review and left as they were:

| Setting | Value |
|---|---|
| WPS | Off |
| SIP ALG | Off |
| Drop incoming ICMP Echo requests to LAN | On |
| Reflexive ACL (IPv6) | On |

In passthrough the gateway still keeps a table of connections and still applies
some of its filters. Two consequences:

- The public address does not answer pings, even though the router would.
- The gateway decides, per connection, which inside address a reply goes to.
  That is the root of the problem in [06](06-private-wan-address.md).

## What the gateway does that you might not expect

**It does not always hand out the public address.** With `DHCPS-fixed` the
router's WAN port gets the public address only when the gateway has broadband.
If the router asks earlier, right after a power cut for instance, the gateway
answers with an ordinary private address from its own LAN. Observed lease times
for that private address: **30 seconds** on some boots and **24 hours** on
others. A router holding a 24-hour private lease does not ask again for 12
hours.

Everything in [06](06-private-wan-address.md) follows from this.
