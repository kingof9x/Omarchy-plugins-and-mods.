# SimulNetDevice

An Omarchy (Quickshell) plugin for managing Wi-Fi (wireless/WLAN) and
Ethernet (wired/LAN) independently, at the same time — for dual/multiple
network connections.

**Static IPv4 and ping-target editors expanded**

![SimulNetDevice popup showing both Wi-Fi and Ethernet sections live side by side, with the Ethernet Static IPv4 panel expanded to show saved profiles and the manual address/gateway/DNS entry fields, and both sections' ping-target editors open showing the Shared Ping-target toggle](preview.png)

## Why this exists

The built-in `omarchy.network` plugin only ever reports on whichever
interface currently owns the default route. If Wi-Fi and Ethernet are both
connected — two different networks, say — the built-in plugin shows exactly
one of them and hides the other entirely. Every status query in SimulNetDevice is
scoped directly to a specific interface instead, so both show up correctly
no matter which one is carrying the default route.

The built-in plugin is left untouched and can be re-enabled as a fallback
(`omarchy plugin enable omarchy.network`) if this one ever breaks.

## Running alongside the built-in plugin

You don't have to disable `omarchy.network` to use SimulNetDevice. If it's still
enabled, SimulNetDevice shows a small banner with a "Disable it" button (or the
equivalent `omarchy plugin disable omarchy.network` command, if you'd
rather run it yourself) and a "Keep both" button that remembers your
choice for good — it won't ask again unless you delete
`~/.config/simulnetdevice/hide-network-conflict-notice`.

Running both at once is safe day to day. The one thing to know: if both
popups happen to be open at the same time, Wi-Fi network scanning can
briefly stop in whichever one you leave open — it corrects itself as soon
as you reopen either popup, so at worst you see a stale nearby-networks
list for a moment. See `ARCHITECTURE.md` if you want the technical reason
why.

## Installation

```bash
omarchy plugin add https://github.com/mattyd-ip/simulnetdevice --enable
```

### Install from a local clone

```bash
git clone <repository> simulnetdevice
cd simulnetdevice
omarchy plugin add "$PWD" --enable
```

`omarchy plugin add` clones the path it is given, so this installs the
branch checked out in that clone, as committed.

**Requires:** Omarchy's shell modules (`qs.Ui`, `qs.Commons`) and its
Quickshell build with `Quickshell.Networking`, NetworkManager (`nmcli`),
`iproute2` (`ip`), `jq`, iputils `ping`, `wl-copy`, Bash, and GNU coreutils
(including `timeout`, `base64`, `dd`, `stat`, and `sync`). NetworkManager
must permit the logged-in user to change connections. A standalone
upstream Quickshell installation without Omarchy's modules and networking
backend cannot load this plugin.

## Uninstall

```bash
omarchy plugin remove simulnetdevice
```

This disables and removes the plugin (backing up the folder first if it
wasn't a git checkout). It leaves `~/.config/simulnetdevice/` — saved
static-IP profiles, the ping-target setting, and the "keep both"
conflict-banner preference — in place; add `rm -rf
~/.config/simulnetdevice` to also clear those.

## Current features

- **Independent Wi-Fi + Ethernet, live and side by side** — connection
  state, SSID/link speed, IP, gateway, ping, packet loss, and
  download/upload rate + totals, tracked separately per interface rather
  than shared from one default-route sample. Both show as side-by-side
  columns while both are connected, dropping to a single column the
  moment either one isn't. While an interface isn't connected, its status line shows
  NetworkManager's device state (e.g. "Getting an IP address…",
  "Connection failed").
- **Configurable ping target** — each interface pings a configurable
  IPv4 address (default `1.1.1.1`) for its latency/packet-loss stats.
  Click the gear next to "Ping" to change it, or turn on "Shared
  Ping-target" to keep both interfaces on the same address instead of
  setting each independently.
- **Set primary** — choose which connected network actually carries your
  default traffic, instead of NetworkManager's built-in
  wired-always-wins default. Lets Wi-Fi stay primary with a cable
  plugged in, or vice versa. "Primary" marks the interface whose default
  route has the lower metric (IPv4, or IPv6 when neither has an IPv4
  default route). Setting it writes the IPv4 and IPv6 route metric on both
  profiles (100 for the preferred one, 600 for the other), preferred one
  first; the reset button next to it puts both back to automatic.
- **DHCP / Static IPv4 for Ethernet** — the DHCP and Static buttons only
  pick what you want; nothing changes until you apply it ("Apply DHCP",
  a profile's "Apply", or "Apply" under "Enter manually…"). Only the
  fields that differ are written, and Apply is disabled when nothing
  would change. With a cable in, the change takes effect right away
  without taking the link down first; without one, the profile is saved
  and NetworkManager uses it once a cable is connected. For 30 seconds
  after an apply, **Undo** restores the previous IPv4 settings. Invalid
  addresses, prefixes, gateways (including one outside the address's
  subnet), and DNS servers are flagged under the field as you type.
- **Saved static-IP profiles (Ethernet)** — name an address/gateway/DNS
  combo once (e.g. "Office LAN") and reapply it with one click later
  instead of retyping it. Click "Static" to reveal your saved profiles;
  a profile's "Apply" applies it immediately. Hovering DHCP or Static
  shows the connection's name and current method (and saved-profile name,
  if it matches one). Names are unique; deleting takes a second click.
  Stored at `~/.config/simulnetdevice/profiles.json`.
- **Wi-Fi scanning, joining, and forgetting** — a scrollable list of
  nearby networks sorted connected/known-first, a password prompt when
  one's needed, and a forget button for saved networks. Forgetting a
  network or disconnecting the connected one takes a second press.
  Password drafts, text selection, and focus follow the network row
  across scan refreshes and signal-strength reordering.
- **Wi-Fi radio on/off** toggle.
- **Wi-Fi band selection** — pin to 2.4/5/6GHz or leave on Auto, offered
  when a network answers on more than one band. Changing the band
  reconnects that adapter's profile briefly. A failed activation restores
  its previous band setting. Afterwards the band is read back; if the
  setting didn't take or the connection isn't on the pinned band, the
  previous band is set again and the result line shows why for 30
  seconds.
- **Ethernet connect/disconnect** toggle.
- **No-reply indicator with Reconnect** — when an interface's ping target
  hasn't answered for about 15 seconds, the stats grid says so and offers
  a Reconnect button that re-activates that interface's own profile.
  Nothing changes unless you click it.
- **Results of every change** — a line below the divider under each section's stats shows
  whether the last connect, apply, reconnect, band, or route change
  worked, and NetworkManager's error if it didn't. A success (and an
  apply's Undo) shows a 30-second countdown and then clears; an error
  stays until the next change. Changes also log to the
  shell's journal (`simulnetdevice:` prefix). Changes run one at a time;
  a section's controls are disabled while one of its changes is running.
- **Full keyboard navigation** — `j`/`k`/`h`/`l` (or arrows) to move,
  `Space`/`Enter` to activate, `x` to forget/delete (press twice), `Tab`
  to switch plugins, `Escape` to close. The cursor also reaches the
  ping-target gear and its editor (shared toggle, address field, Save,
  Cancel), copying the IP or gateway, Reconnect, Undo, and the conflict
  banner's buttons (`k` from the top of a section). `Escape` in a text
  field cancels that field's edit. Controls carry accessible names and
  roles for screen readers.

See [`CHANGELOG.md`](CHANGELOG.md) for what's changed recently.

## Connectivity check

Ping latency and packet loss are measured against a configurable IPv4
address per interface — one ICMP echo per status refresh. Both default
to `1.1.1.1` (Cloudflare), the same target the built-in `omarchy.network`
plugin pings for the same purpose. Click the gear next to "Ping" to set
either interface's target to a numeric IPv4 address (no hostnames;
loopback, multicast, and broadcast addresses aren't accepted), or turn on
"Shared Ping-target" to keep both on the same address. Stored at
`~/.config/simulnetdevice/settings.json`. Pinging, like the rest of the
per-interface status, only runs while the popup is open.
If the ping executable is missing, denied permission, or returns an error,
latency shows "Unavailable" and its packet-loss history clears. Check the
iputils installation and ICMP permissions; a tool error does not offer
Reconnect.

If `settings.json` or `profiles.json` can't be parsed (or was written by
a newer version), the panel says so and leaves the file alone; nothing is
saved to it until it's fixed or removed.

## Tested on

Omarchy's Quickshell 0.3.2 and NetworkManager (`nmcli` 1.58.1) on Arch
Linux with kernel 7.2.8-9-omarchy:

- Omarchy 4.0.0.alpha on a Lenovo ThinkPad E15 Gen 2, with Wi-Fi and a
  wired Ethernet connection using static IPv4.
- Omarchy 4.0.6-1 on a Lenovo ThinkPad T15 Gen 1, with Wi-Fi connected
  and Ethernet disconnected.

See Known limitations below for other configurations (a second adapter
of the same type, non-Arch systems, etc.).

## Known limitations

- **No WPA-Enterprise (802.1x) networks.** Scanning/joining covers
  WPA2/WPA3-Personal, WEP, and open/OWE networks. Enterprise networks (the
  kind that ask for an identity + password, common on corporate/campus
  Wi-Fi) still need the built-in `omarchy.network` plugin.
- **No QR-code Wi-Fi sharing, speed test shortcut, or system-wide DNS
  provider quick-switch.** These are the built-in plugin's job (the first
  two are just shortcut buttons to the separate `omarchy.wifiqr` and
  `omarchy.speedtest` plugins, both still reachable on their own if
  enabled; the DNS quick-switch changes DNS for the whole system, not one
  interface).
- **IPv4 addressing only.** No IPv6 address configuration; "Set primary"
  is the one control that also writes IPv6 (the route metric).
- **Static-IP profiles are Ethernet-only.**
- **One Wi-Fi + one Ethernet interface at a time.** Each section shows the
  connected adapter of its type, else the first one. A second adapter of
  the same type (a second Wi-Fi card, or an onboard + dock/USB Ethernet
  NIC) only appears when it's the connected one; switching adapters
  resets the section.
- **Ethernet profile choice.** The Ethernet profile is the one active on
  the adapter. With none active, it's the single saved wired profile that
  fits the adapter; if several fit, discovery is incomplete, or profiles
  use advanced device matching or MAC denylists, connect first so
  NetworkManager selects one before editing its IPv4 settings here.
- **Physical adapters and ordinary default routes.** Bridge/bond controller
  configuration, VPN routing, and policy routing are outside the plugin's
  controls. IPv4 and route controls are hidden for bridge/bond ports;
  configure their controller with NetworkManager's own tools. "Set primary"
  compares the main table's default routes; VPNs and routing rules can
  direct traffic differently.

## Troubleshooting

**Ping spikes, packet loss, or a blank Gateway** — close and reopen the
panel to refresh status and reset the ping and throughput samples.
"Connected" describes the interface's NetworkManager connection state;
ping measures replies from its configured target. Check the target,
address, gateway, and local ICMP filtering when those indicators differ.

**Reconnect** re-activates the selected interface's saved profile. A missing
or failing ping tool shows "Unavailable"; check the iputils installation
and its permissions. For link problems, check the Wi-Fi radio or Ethernet
cable. On a network without a DHCP server, apply its assigned static IPv4
configuration.
