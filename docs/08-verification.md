# 08. Verification

What to check after the cutover and after any later change, and where each check
has to be run from.

## From a workstation on the LAN

```sh
scripts/verify.sh
```

Output on the real installation, 2026-11-29:

```
ok    WAN holds a public address
ok    internet reachable
ok    DNS resolves
ok    WAN input policy is DROP
ok    ssh password login is off
ok    root has a password
ok    private-WAN guard loaded (dropped so far: 0)
ok    WAN re-request job scheduled
ok    no global IPv6 address
ok    WiFi phy0-ap0 up, 4 client(s)
ok    WiFi phy1-ap0 up, 3 client(s)
ok    modem admin address answers
ok    packages up to date
```

It exits non-zero if any line says `FAIL`. Lines starting with `note` are
information, not failures.

**Is it really passthrough?** The address the world sees must be the address on
the router's WAN port. Compare them without printing either:

```sh
[ "$(ssh flint 'ifstatus wan | jsonfilter -e "@[\"ipv4-address\"][0].address"')" = "$(curl -s https://api.ipify.org)" ] \
  && echo "single NAT" || echo "double NAT"
```

**Local names:**

```sh
ping -c1 server.lan
curl -s -o /dev/null -w 'lookup %{time_namelookup}s\n' http://server.lan/
```

Lookups took about 4 ms.

## From outside

Exposure can only be judged from outside. On a machine that is not on the home
network:

```sh
python3 scripts/portscan.py YOUR.PUBLIC.IP
ping -c2 YOUR.PUBLIC.IP
```

Result here, from a VPS: about 1,040 TCP ports tried (1 to 1024 and a handful of
common higher ones), none open, no answer to ping.

UDP cannot be scanned meaningfully this way. The one forwarded UDP port was
checked by using it: the inbound WireGuard tunnel showed a recent handshake.

## On the machines behind the router

Tunnels, on the machine that owns them:

```sh
sudo wg show all latest-handshakes     # every peer in use: under about three minutes
ping -c10 -i0.3 <address inside each tunnel>      # 0 % loss
```

A recent handshake with packet loss is the signature of the problem in
[06](06-private-wan-address.md). Send pings one per second or slower if the far
end limits ICMP.

Services, UPS, printer:

```sh
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:<port>/health
upsc <ups>@localhost ups.status        # OL = on line power
nc -z printer.lan 9100                 # raw printing port
```

## After a restart of the gateway or the router

```sh
ssh flint 'logread | grep -E "wan-public|udhcpc: lease"'
ssh flint 'nft list chain inet fw4 private_wan_guard'
```

A private lease followed within a minute or two by a public one, and a guard
counter above zero, mean the protection worked.

## What was checked, and what was not

Checked on the real installation: every line above, a restart of the gateway
alone, a restart of both devices in sequence and at the same moment, an upgrade
of 42 packages, a backup, and printing over WiFi.

Not checked: restoring a backup onto a freshly flashed router, the U-Boot
recovery procedure, running `configure.sh --apply` end to end, a real power cut
with the UPS running down, and re-enabling IPv6.
