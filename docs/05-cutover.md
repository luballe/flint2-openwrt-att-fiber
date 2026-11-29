# 05. Cutover

The router is configured, its WiFi is off, its LAN address is already the final
one, and it is powered down next to the AT&T gateway. This is the sequence that
was followed, with the corrections learned on the day folded in.

Expect 10 to 20 minutes without network in the house.

## Before starting

- **Look for work in progress.** On every server: `who`, `tmux ls`, long-running
  jobs. A remote session that loses its connection for ten minutes may fail
  half-way. Decide whether to wait.
- **Know what depends on the internet staying up.** Here, two CI agents on the
  home server host long-running jobs. The CI service declared both jobs
  abandoned after about 10 minutes offline; a watchdog on the server started
  them again. Without a watchdog that would have been manual.
- **Keep a way to stay online yourself**, if you are being helped remotely or
  following these notes on the web: a phone hotspot on the laptop's WiFi, and a
  cable from the laptop to the new router. On macOS put Wi-Fi above the wired
  adapter in the service order (System Settings → Network → ⋯ → Set Service
  Order); otherwise everything goes down the cable. With that order the internet
  goes through the phone and the home LAN through the cable.
- **Set the wired adapter back to DHCP** if you gave it a manual address while
  preparing the router.
- **Take a backup** of the router configuration (`scripts/backup.sh`).

## Steps

| # | Where | What |
|---|---|---|
| 1 | AT&T gateway | Move its LAN to another range ([04](04-att-bgw320-passthrough.md), step 1). From here the old network is down. |
| 2 | Cables | Router WAN port → a LAN port of the gateway. Everything that was plugged into the gateway → LAN ports of the router. Nothing else stays on the gateway. |
| 3 | Router | Power on. Wait two minutes. |
| 4 | Workstation | Cable to a router LAN port. Check: address from the router, `ssh flint` works, the internet answers (through the gateway's NAT for now), servers reachable. |
| 5 | AT&T gateway | Enable IP Passthrough to the router. Delete old port forwards ([04](04-att-bgw320-passthrough.md), steps 2 and 3). |
| 6 | Router | `ssh flint ifup wan`, then check the WAN address is public. |
| 7 | AT&T gateway | Turn its WiFi and guest network off. |
| 8 | Router | Turn the WiFi on (below). |
| 9 | Everything | Verify ([08](08-verification.md)). |
| 10 | Devices | Type the new WiFi key where it changed. |

Turning the router's WiFi on:

```sh
ssh flint '
  uci set wireless.default_radio0.disabled=0
  uci set wireless.default_radio1.disabled=0
  uci commit wireless && wifi reload'
```

Before step 8, check that no other access point is still broadcasting your
network name. From the router, once its radios are up:

```sh
ssh flint 'iwinfo phy0-ap0 scan | grep -c "ESSID: \"example-home\""'    # 0
```

## What went wrong on the day

**The gateway refused the first address range.** `192.168.2.x` is reserved for
its guest network. See [04](04-att-bgw320-passthrough.md).

**The laptop lost the gateway's admin page** when the gateway's WiFi was turned
off, because that WiFi was its only route there. With a cable to the router the
page is reachable again through the router's WAN.

**WireGuard tunnels from the home server lost almost all replies** after the
switch, while web browsing was fine. Restarting the gateway fixed one tunnel and
not the others. The cause and the fix are in [06](06-private-wan-address.md).

**One tunnel never came back, and that was not the router's fault.** Its
destination's cloud firewall no longer had a rule for that port; the rule had
been removed days earlier on purpose, and the tunnel had survived because cloud
firewalls keep already-open flows alive. The outage closed the flow. The lesson,
which has nothing to do with OpenWrt: *a tunnel with keepalives stays up after
its firewall rule is deleted, so a closed port is only proven closed by trying a
new connection.* [`scripts/udp-hops.py`](../scripts/udp-hops.py) was written to
show that the packets were leaving the house and dying inside the cloud
provider's network.

**The printer did not come back.** It had been on the gateway's guest network,
which no longer existed. See [09](09-troubleshooting.md).

## After the cutover

- Update the workstation's SSH aliases to the router's local names
  (`server.lan`, and so on).
- Remove the manual address and restore the service order on the laptop.
- `scripts/backup.sh`, and copy the result to a second machine.
- `ssh flint owut check`, and upgrade when a short outage is acceptable
  ([07](07-operations.md)).
- Restart the gateway and the router together once, on purpose, and watch
  ([06](06-private-wan-address.md), "Tests").
