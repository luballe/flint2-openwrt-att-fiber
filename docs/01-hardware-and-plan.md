# 01. Hardware and plan

## Starting point

- **Internet:** AT&T Fiber, delivered through a **BGW320-500** gateway
  (manufactured by Humax, firmware 6.35.8 at the time). It did everything:
  routing, NAT, firewall, DHCP, DNS and WiFi.
- **Behind it:** a home server (an old MacBook Pro running Ubuntu Server), a
  Jetson Xavier NX, a Raspberry Pi on WiFi, a WiFi laser printer, phones and
  laptops. The server keeps several WireGuard tunnels open to cloud machines
  and accepts one inbound WireGuard connection for remote access.
- **One port forward** on the gateway: a UDP port to the server, for WireGuard.

## Why replace the gateway's routing

A security review of the home network a few days earlier found the gateway
adequate but closed:

- A full TCP scan of the gateway from the LAN shows only ports 53, 80 and 443.
  There is no SSH or telnet, and nothing can be scripted.
- Every change needs the "Device Access Code" printed on its label, typed into a
  web page.
- The WiFi password was still the factory one from the same label.
- No DHCP reservations had been made; the server kept its address by being
  configured statically, inside the gateway's DHCP range.
- It handed out global IPv6 addresses to every device. Inbound IPv6 was blocked
  by its "Reflexive ACL", but none of the Linux hosts had a firewall of their own.

What the review changed on the gateway itself, before the new router arrived:
WPS off on both bands, SIP ALG off, "Drop incoming ICMP Echo requests to LAN" on.

## The new router

**GL.iNet Flint 2 (GL-MT6000):**

| | |
|---|---|
| SoC | MediaTek MT7986A, 4 × Cortex-A53 |
| RAM | 1 GB |
| Storage | 8 GB eMMC |
| Ethernet | 2 × 2.5 GbE (one is WAN, one is `lan1`), 4 × 1 GbE (`lan2` to `lan5`) |
| WiFi | 2.4 GHz and 5 GHz, WiFi 6, 4 × 4 each |
| OpenWrt target | `mediatek/filogic`, device `glinet_gl-mt6000` |

On OpenWrt the WAN port is `eth1` and the five LAN ports are bridged in `br-lan`.

## Decisions

| Decision | Reason |
|---|---|
| **Official OpenWrt**, not the GL.iNet firmware | Current kernel and security fixes, no vendor cloud service, and it can be administered over SSH. The price is losing GL.iNet's simpler web interface. |
| **AT&T box in IP Passthrough** | The router gets the public address; one NAT, one firewall, one place to configure. The AT&T box cannot be removed (it authenticates the fibre connection), but it can be reduced to a modem. |
| **Keep the home LAN's address range and give the router the old gateway address** | Devices with static settings (the server) and anything that remembers the gateway keep working with no change. |
| **Move the AT&T box's own LAN to a different /24** | In passthrough it still has a LAN of its own for its admin page. It must not overlap the home LAN. |
| **Same WiFi network name** | Devices reconnect by themselves if the key is also kept, or ask once for the new key. |
| **IPv6 off, for now** | The servers had already had IPv6 disabled during the review; one protocol to reason about while the new setup settles. |
| **Prepare the router isolated, cut over later** | The home server hosts work services. The outage was planned and short instead of open-ended. |
| **No passphrase prompts, no passwords handled by tools** | The root password and the WiFi key are typed by a person into a terminal that does not echo them; scripts only move them over SSH on stdin. |

## Order of work

1. Download and verify the OpenWrt image ([02](02-install-openwrt.md)).
2. Flash the router while it is connected to nothing but a workstation.
3. Configure everything, with the WiFi off ([03](03-base-configuration.md)).
4. On the day: renumber the AT&T box, move the cables, enable passthrough, turn
   the AT&T WiFi off and the router's on ([04](04-att-bgw320-passthrough.md),
   [05](05-cutover.md)).
5. Verify from inside and from outside ([08](08-verification.md)).
6. Find out why the tunnels misbehave, and fix it ([06](06-private-wan-address.md)).
   This step was not in the plan.
