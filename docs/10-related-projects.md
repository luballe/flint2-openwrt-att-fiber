# 10. Related projects

The router is one piece of a small home lab. This page says what else is on the
network, where it is documented, and what each piece expects from the router.

```mermaid
flowchart LR
    subgraph Power
      UPS["UPS, 1500 VA<br/>USB to the server"]
    end
    subgraph Network
      BGW["AT&T BGW320<br/>(modem)"] --> FL["Flint 2<br/>OpenWrt"]
    end
    FL --> SRV["Home server<br/>old MacBook Pro, Ubuntu Server"]
    FL --> JET["Jetson Xavier NX"]
    FL -. WiFi .-> RPI["Raspberry Pi 3 + camera"]
    FL -. WiFi .-> PRN["Laser printer"]
    UPS -. battery .-> BGW & FL & SRV & JET
    SRV -- "NUT server (upsd)" --> JET
    WAN((Internet)) -- "one UDP port" --> FL -- DNAT --> SRV
```

## The home server

**Repository:** [Macbook-Pro-as-a-Home-Server](https://github.com/luballe/Macbook-Pro-as-a-Home-Server)

An old MacBook Pro running headless Ubuntu Server 24.04: fan control, charge
limit, its own battery as a UPS, and WireGuard for remote access.

What it needs from the router:

- **A fixed address and a name.** It is configured statically; the router has a
  reservation for the same address so that it gets a `.lan` name and nothing
  else is given its address.
- **The gateway and DNS server at the address it already had.** This is why the
  router took over the old gateway's address instead of the OpenWrt default.
- **One inbound UDP port**, forwarded to it for WireGuard. From outside the
  house, SSH to anything at home goes through that tunnel and then through the
  server as a jump host.
- **Outbound UDP that survives restarts**, for its tunnels to cloud machines.
  This is the requirement that exposed the problem in
  [06](06-private-wan-address.md).

It also keeps a private copy of the router's configuration backups.

## The Jetson

**Repository:** [jetson-xavier-nx-notes](https://github.com/luballe/jetson-xavier-nx-notes)

Notes on reviving a Jetson Xavier NX: NVMe diagnosis, the CUDA, PyTorch and
OpenCV stack, upgrade research.

What it needs from the router: a DHCP reservation and a name. Before the
reservation existed its address changed once, and the SSH alias that pointed at
the old address stopped working; that was noticed during this project.

## The UPS

Not published separately; the essentials are here.

A line-interactive 1500 VA UPS feeds the AT&T gateway, the fibre terminal, the
router, the server and the Jetson. Its USB cable goes to the server, which runs
[Network UPS Tools](https://networkupstools.org/):

- **Server:** NUT in `netserver` mode, driver `usbhid-ups`. It only monitors: it
  is a laptop with its own battery, so it does not shut down when the UPS runs
  low.
- **Jetson:** NUT client (`upsmon`, secondary) pointed at the server over the
  LAN. It shuts itself down when the UPS is on battery and low.
- **Power back on:** a notify script on the server waits for the Jetson to
  disconnect and then asks the UPS to cut and restore its outlets
  (`shutdown.return`), so that everything powers up again when the mains
  returns. Tried in dry-run only.

Where the router comes in:

- **The NUT client reaches the server through the router's LAN.** If the router
  is down, the Jetson cannot see the UPS state. Both are on the UPS, so in a
  power cut the router stays up as long as the Jetson needs it.
- **Everything restarts together when power returns.** That is exactly the
  "both devices powered on at the same moment" case tested in
  [06](06-private-wan-address.md): the router boots in about 30 seconds, the
  gateway takes minutes to get broadband, and the router is handed a private
  address first. The guard and the cron job exist for this moment.
- With the gateway and the router on the UPS, short cuts do not restart them at
  all, which makes the passthrough setup much less likely to be disturbed.

Check from any machine on the LAN with NUT installed:

```sh
upsc <ups-name>@server.lan ups.status      # OL = on line power, OB = on battery
```

## The Raspberry Pi

A Raspberry Pi 3 with a camera, on WiFi, serving a small web page. It is the
device that showed the five-second name-lookup delay described in
[09](09-troubleshooting.md): with IPv6 disabled on the Pi, `name.local` was slow
from a Mac, and `name.lan` from the router fixed it.

## The printer

A WiFi-only laser printer with no screen. It has a reservation and a name, and
is the subject of the last WiFi entry in [09](09-troubleshooting.md).
