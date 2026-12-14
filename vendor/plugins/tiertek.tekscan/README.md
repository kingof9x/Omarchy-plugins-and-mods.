# TekScan

**Every host on your network, one window, one click to reach it.**

An Omarchy shell plugin in the spirit of Advanced IP Scanner: scan a range,
see who answered — address, name, MAC, vendor, open services, ping time — and
act on a host straight from the row: open its web UI, SSH in, RDP, list its
shares, ping or trace it, wake it up, copy its address.

![TekScan](preview.png)

## What it does

- **Fast, no root.** A /24 in under ten seconds. Discovery is parallel
  `ping`, TCP connect probes to ~40 well-known ports, and the kernel's own
  ARP table — a host that drops ICMP but answers ARP still shows up.
- **Names from three places.** Reverse DNS, mDNS (Avahi, when present) and
  a NetBIOS node-status query, so Windows machines show their computer name
  and workgroup even when DNS knows nothing about them.
- **MAC + vendor** from the ARP table (same subnet) or the NetBIOS reply
  (Windows hosts across a router), looked up in the IEEE OUI list that
  `hwdata` or `nmap` already installed. Randomized MACs are called out
  rather than mislabelled.
- **A silhouette per host** — gateway, Proxmox, UniFi, NAS, camera, Apple,
  Windows, printer, VM, Linux, IoT, phone — guessed from ports and vendor.
- **Actions that fit the box.** Open Proxmox / UniFi / Synology / Portainer /
  Home Assistant / Plex / plain HTTP(S) in your browser; SSH, RDP, ping,
  traceroute and SMB share listing in a floating Omarchy terminal;
  Wake-on-LAN; copy IP / MAC. Double-click a row for the most useful of
  those.
- **Filter, sort, star, export.** Type to filter on anything in the row,
  click a column to sort, star the hosts you care about, export the scan to
  CSV in `~/Downloads`.
- Scan any range, not only your own: `10.0.20.0/24`, `192.168.1.1-50`,
  `10.0.0.5`, or a mix, up to 4096 addresses.

## Install

```bash
omarchy plugin add https://github.com/TierTek/omarchy-tekscan --enable
```

That puts a radar button in the bar. TekScan is also a launcher entry
(`SUPER+SPACE`, type "scan") and an IPC target:

```bash
omarchy-shell tekscan toggle          # open / close
omarchy-shell tekscan scan            # open and scan the local network
omarchy-shell tekscan select 10.0.0.1 # open with a host selected
```

Bind it if you like, in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER SHIFT, N", "omarchy-shell tekscan toggle")
```

Right-clicking the bar button opens and scans in one go.

### Keys

| | |
|---|---|
| `Enter` (in the range box) / `F5` | Scan |
| `Ctrl+F` | Filter |
| `↑` `↓` | Move selection |
| Double-click | Open the host's web UI, else SSH, else ping |
| Middle-click | Copy the address |
| `Ctrl+E` | Export CSV |
| `Esc` | Close |

## Remove

```bash
omarchy plugin remove tiertek.tekscan
```

The launcher entry goes with the plugin. Favourites and the last range live
in `~/.config/omarchy/tekscan.json`, and the last scan in
`~/.cache/tekscan/` — delete those if you want nothing left behind.

## Dependencies

Everything required is part of a stock Omarchy install:

- `python3`, `iputils` (`ping`), `iproute2` (`ip`), `wl-clipboard`
- an OUI list for vendor names — `hwdata` (`/usr/share/hwdata/oui.txt`) or
  `nmap`; without one the Vendor column is empty

Optional, used when present:

- `avahi` — mDNS names (`.local`)
- `smbclient` — the Shares action
- `freerdp` or `remmina` — the RDP action
- `traceroute` (falls back to `tracepath`)

## How it works, and what it will not do

`bin/tekscan` is a single Python script that streams one JSON line per
event; the window only renders those lines. It needs no privilege: `ping`
carries `cap_net_raw`, TCP `connect()` is unprivileged, and the ARP table is
readable by anyone. There is no SYN scanning, no OS fingerprinting, no
service banners — this is an inventory of a LAN you administer, not a port
scanner.

Everything a row shows arrived from the network, and a hostname is whatever
the host chose to call itself. So nothing from a row is ever interpolated
into a command line unless it is a plain dotted-quad IP, a MAC, or a port
number, checked in the QML (`HostGrammar.js`) and again in the helper that
runs in the terminal (`bin/tekscan-term`). Names are only ever displayed or
copied — displayed as plain text, never as rich text — and the CSV export
prefixes any that start like a spreadsheet formula (`=`, `+`, `-`, `@`) with
an apostrophe.

## Development

```bash
python3 tests/test-backend.py && node tests/test-grammar.cjs
omarchy plugin validate .

# push to the running copy — QML is cached until the shell restarts
I=~/.config/omarchy/plugins/tiertek.tekscan
cp manifest.json BarWidget.qml Service.qml ScannerWindow.qml HostGrammar.js tekscan.desktop icon.png $I/ && cp -r bin $I/
omarchy restart shell
```

## License

MIT.
