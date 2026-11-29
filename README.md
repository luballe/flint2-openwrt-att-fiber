# Flint 2 with OpenWrt behind AT&T Fiber

Replacing the routing, firewall, DHCP, DNS and WiFi of an **AT&T BGW320-500**
gateway with a **GL.iNet Flint 2 (GL-MT6000)** running **official OpenWrt**,
with the AT&T box left as a modem in IP Passthrough mode.

Everything here was done and measured on a real home network on 2026-11-28 and
29, including the part that went wrong. Addresses, names and ports in this
repository are examples; see [site.env.example](site.env.example).

**The one thing worth knowing before you start:** a BGW320 in passthrough does
not always give your router the public address. If your router asks before the
modem has broadband, it gets a private address from the modem's own LAN, and
long-lived UDP flows opened at that moment (WireGuard tunnels, for instance)
stay broken afterwards. [docs/06](docs/06-private-wan-address.md) explains how
that was found and the two small pieces that fix it.

## What you get

| Result | Doc |
|---|---|
| **Official OpenWrt 25.12 on the Flint 2**, installed from the GL.iNet web UI, with the recovery path checked first | [02](docs/02-install-openwrt.md) |
| **The router fully prepared on a desk**, without touching the working network, and a cutover of about 15 minutes | [03](docs/03-base-configuration.md), [05](docs/05-cutover.md) |
| **No double NAT:** the router holds the public address; the AT&T box only passes traffic | [04](docs/04-att-bgw320-passthrough.md) |
| **Nothing reachable from the internet** except one forwarded WireGuard port; checked from outside | [08](docs/08-verification.md) |
| **Tunnels that survive a modem restart or a power cut**, with internet back by itself about two minutes after power-on | [06](docs/06-private-wan-address.md) |
| **Local names** (`server.lan`, `printer.lan`) that resolve in a few milliseconds, no mDNS needed | [03](docs/03-base-configuration.md) |
| **Backups, upgrades and recovery** written down and tried | [07](docs/07-operations.md) |
| **A list of the traps** that cost time, each with its symptom | [09](docs/09-troubleshooting.md) |

## How it fits together

```mermaid
flowchart TB
    NET((Internet<br/>AT&T Fiber)) --- BGW
    subgraph Modem
      BGW["AT&T BGW320-500<br/>IP Passthrough, WiFi off<br/>own LAN moved to another /24"]
    end
    BGW -- "LAN port → WAN port<br/>public address by DHCP" --> FL
    subgraph Router
      FL["Flint 2, OpenWrt 25.12<br/>firewall · DHCP · DNS · WiFi"]
      G["private-WAN guard<br/>(nftables)"] -.- FL
      C["wan-public.sh<br/>(cron, every minute)"] -.- FL
    end
    FL --- SRV["Home server<br/>WireGuard endpoint"]
    FL --- JET["Jetson"]
    FL -. WiFi .- RPI["Raspberry Pi"]
    FL -. WiFi .- PRN["Printer"]
    UPS["UPS"] -. power .- BGW & FL & SRV & JET
```

## Quick start

Read [docs/02](docs/02-install-openwrt.md) first; flashing the wrong image can
brick the router. Then, on a workstation with a cable to a LAN port of the
freshly flashed router:

```sh
git clone https://github.com/luballe/flint2-openwrt-att-fiber.git
cd flint2-openwrt-att-fiber
cp site.env.example site.env        # edit: addresses, WiFi name, reservations
ssh root@192.168.1.1 'umask 077; cat > /etc/dropbear/authorized_keys' < ~/.ssh/id_ed25519.pub

scripts/configure.sh --print        # read what it will do
scripts/configure.sh --apply        # do it (the router's LAN address changes at the end)

ssh -t flint passwd                 # root password, typed by you
scripts/set-wifi-key.sh             # WiFi key, typed by you, never shown
scripts/verify.sh
scripts/backup.sh
```

`configure.sh` leaves the WiFi **off**. Turning it on is part of the
[cutover](docs/05-cutover.md), so that the new router never broadcasts the same
network name as the one it is about to replace.

`configure.sh --apply` has been checked by generating its output and validating
it, and its pieces are the commands that were run on the real router, but the
script as a whole was written afterwards. Run `--print` and read it.

## Repository layout

```
README.md
site.env.example                         example values; copy to site.env (git-ignored)
docs/
  01-hardware-and-plan.md                what was there, what was bought, what was decided
  02-install-openwrt.md                  image, checksum, flashing, recovery
  03-base-configuration.md               every setting that differs from OpenWrt defaults
  04-att-bgw320-passthrough.md           the three changes on the AT&T box, and its quirks
  05-cutover.md                          order of operations on the day
  06-private-wan-address.md              the problem, the diagnosis, the fix, the tests
  07-operations.md                       backup, restore, upgrade, recovery, day-to-day changes
  08-verification.md                     what to check after any change, and from where
  09-troubleshooting.md                  symptoms and causes met along the way
  10-related-projects.md                 the server, the Jetson, the UPS and how they connect
  glossary.md
router/                                  files that live on the router
  etc/nftables.d/20-private-wan-guard.nft
  etc/crontabs/root
  root/wan-public.sh
scripts/                                 run from a workstation unless noted
  configure.sh                           generate or apply the whole configuration
  set-wifi-key.sh                        store the WiFi key without showing it
  backup.sh                              configuration archive and package list
  verify.sh                              one-line-per-check health report
  wan-watch.sh                           (on the router) log WAN state during a restart
  trace-wan-replies.sh                   (on the router) follow incoming packets through the firewall
  udp-hops.py                            traceroute to a fixed UDP port
  portscan.py                            (from outside) which TCP ports answer
```

## What is not here

- The public address, network names, MAC addresses, keys and passwords of the
  real installation. Backups contain all of those and are git-ignored.
- A guest network and IPv6. Both were left for later; [docs/03](docs/03-base-configuration.md)
  says what to change to enable IPv6.
- Anything about the GL.iNet stock firmware beyond using it once to flash
  OpenWrt.

## Related projects

- [Macbook-Pro-as-a-Home-Server](https://github.com/luballe/Macbook-Pro-as-a-Home-Server):
  the home server behind this router, and the WireGuard endpoint the forwarded
  port leads to.
- [jetson-xavier-nx-notes](https://github.com/luballe/jetson-xavier-nx-notes):
  the Jetson on the same network.

[docs/10](docs/10-related-projects.md) describes how they and the UPS depend on
the router.

## Licence

MIT. See [LICENSE](LICENSE).
