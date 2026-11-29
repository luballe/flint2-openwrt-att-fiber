# Glossary

**apk** – The package manager of OpenWrt 25.12 and later. It replaced `opkg`.

**BGW320-500** – The residential gateway AT&T supplies with its fibre service.
It combines the optical terminal, a router and WiFi.

**conntrack** – Linux connection tracking. The table of flows the firewall and
NAT know about; `conntrack -L` lists it.

**Device Access Code** – The code on the BGW320's label that its web interface
asks for before any change.

**DHCPS-fixed** – The BGW320 passthrough mode in which the public address is
handed, by DHCP, to one device chosen by its MAC address.

**DNAT** – Destination NAT: rewriting the destination of incoming packets. A
port forward.

**Double NAT** – Two routers each translating addresses, one behind the other.
Port forwards must then be made twice and some protocols misbehave.

**Dropbear** – The small SSH server OpenWrt uses.

**fw4 / firewall4** – OpenWrt's firewall. It turns `/etc/config/firewall` into
an nftables ruleset in `table inet fw4`, and includes extra files from
`/etc/nftables.d/`.

**IP Passthrough** – A BGW320 feature that gives its public address to one
device behind it, so that device behaves as if it were connected directly.

**LuCI** – OpenWrt's web interface.

**Masquerade** – Source NAT using whatever address the outgoing interface holds.

**mDNS** – Multicast DNS: how `name.local` is resolved without a DNS server.

**nftables** – The Linux packet filter. `nft` is its command.

**NSG** – Network Security Group, a cloud provider's firewall in front of
virtual machines. Mentioned in [05](05-cutover.md).

**NUT** – Network UPS Tools: software that reads a UPS and tells other machines
about it.

**owut** – OpenWrt's upgrade tool. It requests a firmware image that includes
your installed packages and flashes it.

**PersistentKeepalive** – A WireGuard setting that sends a small packet every
few seconds so the path through NAT devices stays open.

**PMF / 802.11w** – Protected management frames, required by WPA3 and optional
in mixed mode.

**sae-mixed** – OpenWrt's name for a WiFi network that accepts both WPA2
(`psk2`) and WPA3 (`sae`) clients.

**sysupgrade** – OpenWrt's firmware upgrade mechanism, and the image type it
uses. `sysupgrade -b` writes a configuration backup; `-r` restores one.

**U-Boot** – The bootloader. On this router it has a web page for recovery.

**UCI** – OpenWrt's configuration system: files in `/etc/config/` and the `uci`
command to read and change them.

**WireGuard** – A VPN protocol over UDP. `wg` shows and changes its state.
