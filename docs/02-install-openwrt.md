# 02. Installing OpenWrt

Source for the procedure: the device page on the OpenWrt wiki,
<https://openwrt.org/toh/gl.inet/gl-mt6000>, read on 2026-11-29 (last edited
2026-10-18). Read it again before you flash; this page records what was done,
not what will always be right.

## The rule that matters

**Always flash the `sysupgrade` image. Never the `factory` image.** The wiki is
explicit: "Attempting to flash a factory image may lead to bricking". On this
device the `factory` image is meant for OpenWrt's own U-Boot, which you do not
need and should not install: "it's not necessary to replace the OEM U-boot".
Keeping the GL.iNet U-Boot keeps its web recovery page, which is your way back.

## 1. Download and verify

OpenWrt 25.12.6 was the current stable release (2026-10-18).

```sh
B=https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic
F=openwrt-25.12.6-mediatek-filogic-glinet_gl-mt6000-squashfs-sysupgrade.bin
curl -fsSO $B/$F -O $B/sha256sums
grep "$F" sha256sums | shasum -a 256 -c -      # must print: OK
```

The image is about 10 MB. `sha256sums.asc` in the same directory is the signed
list of checksums if you also want to check the signature with the OpenWrt
release key; that was not done here, the download being over HTTPS from the
official site.

## 2. Connect a workstation to the router only

Power the router. Leave the WAN port empty. Cable from the workstation to one of
the 1 GbE LAN ports.

### If the workstation also needs internet meanwhile

A laptop with WiFi to the existing network and a cable to the new router will,
on macOS, send **all** traffic through whichever service is first in the service
order, and a wired adapter is usually first. The freshly connected router offers
a default gateway with no internet behind it, and everything stops.

The fix is to give the wired adapter a manual address **with no router**:

| Phase | Address | Mask | Router |
|---|---|---|---|
| GL.iNet firmware (`192.168.8.1`) | `192.168.8.2` | `255.255.255.0` | empty |
| OpenWrt (`192.168.1.1`), existing LAN is also `192.168.1.0/24` | `192.168.1.2` | `255.255.255.252` | empty |

The `/30` mask in the second row is the trick: the route it creates covers only
`.0` to `.3`, so it is more specific than the WiFi's `/24` and only the new
router goes over the cable. Check first that `.1` and `.2` are unused on the
existing network.

## 3. Flash from the GL.iNet web interface

1. Open `http://192.168.8.1` and finish the first-run wizard. The admin password
   you set is thrown away by the flash.
2. Go to the Upgrade page (System → Upgrade → Local Upgrade) and drop the
   `sysupgrade` file in.
3. When asked, choose **"Do not keep configuration"**. GL.iNet's settings are
   not compatible with official OpenWrt.
4. Wait about three minutes. Do not remove power.

The page stops responding because the router's address changes.

## 4. First contact

After the flash:

- Address `192.168.1.1`, user `root`, **empty password**.
- All WiFi radios are **off**. A cable is the only way in.
- SSH (Dropbear) and the web interface (LuCI) both accept the empty password,
  from the LAN side only.

Install your public key, check that it works, and only then turn password login
off (`scripts/configure.sh` does the last part):

```sh
ssh root@192.168.1.1 'umask 077; cat > /etc/dropbear/authorized_keys' < ~/.ssh/id_ed25519.pub
ssh -o PreferredAuthentications=publickey root@192.168.1.1 'cat /etc/openwrt_release'
```

Set the root password yourself; LuCI needs it:

```sh
ssh -t root@192.168.1.1 passwd
```

A convenient `~/.ssh/config` entry, with the router's host keys kept in their own
file so that re-flashing does not fight your main `known_hosts`:

```
Host flint
    HostName 192.168.1.254
    User root
    IdentityFile ~/.ssh/id_ed25519
    UserKnownHostsFile ~/.ssh/known_hosts_flint
```

## Recovery through U-Boot

If the router does not boot, the bootloader has its own web page. From the wiki:

1. Give the workstation the static address `192.168.1.2`, mask `255.255.255.0`.
2. Cable to a 1 GbE LAN port (`lan2` to `lan5`).
3. Unplug the router. Hold Reset, plug the power in while still holding, and
   keep holding until the LED settles, about 10 seconds.
4. Open `http://192.168.1.1` and upload the `sysupgrade` image.

GL.iNet's own instructions for the same page say not to use LAN 1.

Two other things the Reset button does, so as not to confuse them:

- **Held about 8 seconds while the router is running:** erases the
  configuration, like `firstboot && reboot`.
- **Pressed during the fast blink 10 to 15 seconds after power-on:** failsafe
  mode.

## Going back to the GL.iNet firmware

Flash GL.iNet's own `sysupgrade` image from LuCI without keeping settings. Its
default address is `192.168.8.1`.

## What this OpenWrt does not have

Scripts that run on the router cannot use `stty`, `timeout`, `pkill` or `paste`;
this BusyBox build lacks them. That is why `set-wifi-key.sh` reads the key on
the workstation, and why the helper scripts stop background commands with
`kill $!`.
