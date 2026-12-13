# Changelog

Notable changes to SimulNetDevice, for users deciding whether to update.

**Format:**

- Release headings include the version and a full ISO 8601 timestamp
  (`YYYY-MM-DDTHH:MM:SS±HH:MM`). Earlier entries use full timestamps.
- Changes are grouped by behavior, bug fixes, performance and resource
  use, security and hardening, UI and accessibility, and testing. Earlier
  entries use [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)'s
  categories.
- One entry per logical change, not per commit. Commits that make up a
  single feature or fix are combined into one entry.
- Every entry ends with a link to the commit(s) it covers.

**Template:**

```markdown
## VERSION — YYYY-MM-DDTHH:MM:SS±HH:MM

### Bug fixes

- Concise, user-facing description of the change
  ([`abc1234`](https://github.com/mattyd-ip/simulnetdevice/commit/abc1234))
```

---

## 0.3.0 — 2026-10-25T13:29:43-04:00

### Behavior changes

- Remove automatic ping-loss recovery and timed IPv4 apply retries. Sustained
  ping loss offers a user-triggered Reconnect button.
  ([`4cb8e92`](https://github.com/mattyd-ip/simulnetdevice/commit/4cb8e92)).
- Serialize CLI network changes in one queue and coordinate route changes with
  Wi-Fi API actions.
  ([`4cb8e92`](https://github.com/mattyd-ip/simulnetdevice/commit/4cb8e92), [`5a12ffc`](https://github.com/mattyd-ip/simulnetdevice/commit/5a12ffc)).
- DHCP and Static choose a draft. Apply writes changed IPv4 fields, with a
  30-second Undo. DHCP clears static addresses and the gateway while
  preserving configured DNS.
  ([`4cb8e92`](https://github.com/mattyd-ip/simulnetdevice/commit/4cb8e92)).
- Derive the primary interface from IPv4 default-route metrics, with IPv6
  fallback. Set primary updates both profiles' IPv4 and IPv6 metrics; reset
  restores automatic metrics.
  ([`4cb8e92`](https://github.com/mattyd-ip/simulnetdevice/commit/4cb8e92)).
- Read, change, and confirm Wi-Fi bands on the selected adapter and profile.
  Failed activation restores the original band setting; a mismatched read-back
  permits one switch-back.
  ([`1ad2cdd`](https://github.com/mattyd-ip/simulnetdevice/commit/1ad2cdd), [`44813ef`](https://github.com/mattyd-ip/simulnetdevice/commit/44813ef)).

### Bug fixes

- Populate scan rows from Quickshell's network model and preserve password
  drafts, cursor position, selection, and focus during refreshes, row moves,
  and refused submissions.
  ([`d7a8114`](https://github.com/mattyd-ip/simulnetdevice/commit/d7a8114), [`5951e2d`](https://github.com/mattyd-ip/simulnetdevice/commit/5951e2d), [`7f4ec64`](https://github.com/mattyd-ip/simulnetdevice/commit/7f4ec64), [`e1e2899`](https://github.com/mattyd-ip/simulnetdevice/commit/e1e2899)).
- Bind Wi-Fi join, disconnect, and forget actions to their network objects,
  with completion, failure, disappearance, and timeout handling.
  ([`a654c37`](https://github.com/mattyd-ip/simulnetdevice/commit/a654c37)).
- Discard callbacks that belong to a previous adapter, profile, or popup
  lifetime. Closed-popup status follows the live Networking objects.
  ([`5a12ffc`](https://github.com/mattyd-ip/simulnetdevice/commit/5a12ffc), [`9e4d696`](https://github.com/mattyd-ip/simulnetdevice/commit/9e4d696)).
- Validate IPv4 addresses, prefixes, gateways, DNS servers, and numeric ping
  targets. Reject subnet network and broadcast gateways while supporting /31
  and /32 prefixes.
  ([`e41c35e`](https://github.com/mattyd-ip/simulnetdevice/commit/e41c35e), [`7fd27bb`](https://github.com/mattyd-ip/simulnetdevice/commit/7fd27bb)).
- Offer Apply DHCP for every non-auto IPv4 method.
  ([`6a755da`](https://github.com/mattyd-ip/simulnetdevice/commit/6a755da)).
- Complete failed executable launches and keep the mutation queue moving
  through callback errors.
  ([`85b1232`](https://github.com/mattyd-ip/simulnetdevice/commit/85b1232)).
- Show ping tool failures as Unavailable and clear loss history. Unanswered
  echoes remain packet-loss samples.
  ([`b0f7aea`](https://github.com/mattyd-ip/simulnetdevice/commit/b0f7aea)).

### Performance and resource use

- Plan Wi-Fi row changes with indexed keys and prefix counts, reusing existing
  delegates.
  ([`e1e2899`](https://github.com/mattyd-ip/simulnetdevice/commit/e1e2899)).
- Defer inactive scan-list reconciliation and cap Wi-Fi column stretching at
  the popup viewport.
  ([`7f4ec64`](https://github.com/mattyd-ip/simulnetdevice/commit/7f4ec64)).
- Bound status queries to 5 seconds, single-interface changes to 15 seconds,
  and paired route transactions to 30 seconds. Limit collected and nested
  query output to 64 KB.
  ([`8fa9bba`](https://github.com/mattyd-ip/simulnetdevice/commit/8fa9bba), [`9e4d696`](https://github.com/mattyd-ip/simulnetdevice/commit/9e4d696)).

### Security and hardening

- Require trusted state-file ownership and permissions, enforce byte limits on
  reads and serialized writes, and save through an fsynced temporary file and
  atomic rename.
  ([`139c88a`](https://github.com/mattyd-ip/simulnetdevice/commit/139c88a), [`ced0552`](https://github.com/mattyd-ip/simulnetdevice/commit/ced0552)).
- Keep malformed, unsupported-version, oversized, and duplicate-name state
  files unchanged with writes disabled. Preserve legacy state formats and
  unsaved edits.
  ([`139c88a`](https://github.com/mattyd-ip/simulnetdevice/commit/139c88a), [`364e5a9`](https://github.com/mattyd-ip/simulnetdevice/commit/364e5a9)).
- Recheck active connection UUIDs before modifications, reapply, activation,
  reconnect, and band rollback.
  ([`5a12ffc`](https://github.com/mattyd-ip/simulnetdevice/commit/5a12ffc), [`44813ef`](https://github.com/mattyd-ip/simulnetdevice/commit/44813ef), [`9e4d696`](https://github.com/mattyd-ip/simulnetdevice/commit/9e4d696)).
- Require a unique suitable Ethernet profile. Reject incomplete discovery and
  uncertain advanced restrictions, match permanent MAC addresses, and hide
  profile controls for bridge/bond ports.
  ([`7fd27bb`](https://github.com/mattyd-ip/simulnetdevice/commit/7fd27bb), [`5bef5c9`](https://github.com/mattyd-ip/simulnetdevice/commit/5bef5c9), [`00293d3`](https://github.com/mattyd-ip/simulnetdevice/commit/00293d3)).

### UI and accessibility

- Show NetworkManager connection states, connection/method tooltips, and
  result lines below the stats with timed success messages and Undo.
  ([`d112978`](https://github.com/mattyd-ip/simulnetdevice/commit/d112978), [`2e1d6d2`](https://github.com/mattyd-ip/simulnetdevice/commit/2e1d6d2), [`888f228`](https://github.com/mattyd-ip/simulnetdevice/commit/888f228)).
- Extend keyboard navigation and accessible names/actions to ping editors,
  shared targets, address copying, Reconnect, Undo, and conflict-banner
  controls. Use theme accents for cursor and shared-target fills.
  ([`d112978`](https://github.com/mattyd-ip/simulnetdevice/commit/d112978), [`6a755da`](https://github.com/mattyd-ip/simulnetdevice/commit/6a755da)).
- Scroll popup content within the screen-height cap and reveal focused fields
  and keyboard targets. Closing Static cancels the profile-name editor.
  ([`6a755da`](https://github.com/mattyd-ip/simulnetdevice/commit/6a755da)).

### Testing

- Check generated shell commands with ShellCheck, including CI coverage.
  ([`bf7706b`](https://github.com/mattyd-ip/simulnetdevice/commit/bf7706b)).
- Add runtime coverage for password editing, network state, native popup
  focus/layout, and isolated installation, updates, state persistence, and
  removal.
  ([`aa9d431`](https://github.com/mattyd-ip/simulnetdevice/commit/aa9d431), [`2dc33d1`](https://github.com/mattyd-ip/simulnetdevice/commit/2dc33d1), [`38513a7`](https://github.com/mattyd-ip/simulnetdevice/commit/38513a7), [`73badd8`](https://github.com/mattyd-ip/simulnetdevice/commit/73badd8)).
- Support configurable Omarchy shell module paths for local QML checks and
  document runtime dependencies, installation methods, and supported
  environments.
  ([`d365c69`](https://github.com/mattyd-ip/simulnetdevice/commit/d365c69), [`d9741e7`](https://github.com/mattyd-ip/simulnetdevice/commit/d9741e7), [`81cc1dc`](https://github.com/mattyd-ip/simulnetdevice/commit/81cc1dc)).

## 2026-09-23T13:36:19-04:00

### Security

- Settings, saved profiles, and the network-conflict notice marker in
  `~/.config/simulnetdevice/` are read and written without following
  symlinks, are capped at 64 KB, and are only used from a directory you
  own that others can't write to. A file or directory that doesn't meet
  those rules, or an unusable `$HOME`, is left untouched and the panel
  shows an error naming it instead. Files the plugin saves are readable
  only by you, and edits made to them outside the panel are picked up the
  next time the panel opens
  ([`8d55fa2`](https://github.com/mattyd-ip/simulnetdevice/commit/8d55fa2)).
- Every command the plugin runs has a time limit and a cap on how much
  output it can return
  ([`8d55fa2`](https://github.com/mattyd-ip/simulnetdevice/commit/8d55fa2)).

### Changed

- Manifest version bumped to `0.2.2`
  ([`b6903f9`](https://github.com/mattyd-ip/simulnetdevice/commit/b6903f9)).

## 2026-09-15T22:28:52-04:00

### Fixed

- Sustained-ping-loss recovery (the automatic Wi-Fi radio-cycle /
  Ethernet reconnect that runs after ~15s of lost pings) now attempts
  once per outage instead of repeating every ~30-45 seconds for however
  long the outage lasts. During a real internet outage, the repeated
  cycling made it difficult to use the panel at all while it was
  happening
  ([`701f4c5`](https://github.com/mattyd-ip/simulnetdevice/commit/701f4c5)).

### Changed

- Manifest and README descriptions updated to mention more of the
  plugin's features
  ([`1acb450`](https://github.com/mattyd-ip/simulnetdevice/commit/1acb450)).

## 2026-09-15T21:48:38-04:00

### Added

- Configurable ping target — each interface's Ping/Packet Loss stats now
  measure against a user-set IPv4 address instead of a fixed one.
  Default stays `1.1.1.1` for existing installs; click the gear next to
  "Ping" to change it, or turn on "Shared Ping-target" to keep both
  interfaces on the same address
  ([`a1c3b11`](https://github.com/mattyd-ip/simulnetdevice/commit/a1c3b11),
  [`2b0a997`](https://github.com/mattyd-ip/simulnetdevice/commit/2b0a997),
  [`d7346f0`](https://github.com/mattyd-ip/simulnetdevice/commit/d7346f0)).

### Changed

- Manifest version bumped to `0.2.0`, and the plugin-marketplace
  description expanded to also mention Wi-Fi scanning and
  ping/throughput, alongside the existing static-IP-profiles and
  primary-routing mentions
  ([`74910e7`](https://github.com/mattyd-ip/simulnetdevice/commit/74910e7),
  [`655eaa5`](https://github.com/mattyd-ip/simulnetdevice/commit/655eaa5)).
- README screenshot now shows the ping-target editor open, instead of
  only the Static IPv4 panel
  ([`21aabf3`](https://github.com/mattyd-ip/simulnetdevice/commit/21aabf3),
  [`431bbb2`](https://github.com/mattyd-ip/simulnetdevice/commit/431bbb2)).

## 2026-09-08T13:25:56-04:00

Prepared for submission to the Omarchy plugin marketplace.

### Added

- A bug report issue template, with the exact terminal commands to gather
  the version, network state, and debug log a report needs
  ([`9a14780`](https://github.com/mattyd-ip/simulnetdevice/commit/9a14780)).
- README: Uninstall instructions and a dependency list
  ([`9a14780`](https://github.com/mattyd-ip/simulnetdevice/commit/9a14780)).
- README discloses the fixed ping target (`1.1.1.1`, one ICMP echo per
  status refresh per interface) used for latency/packet-loss
  ([`e4869a4`](https://github.com/mattyd-ip/simulnetdevice/commit/e4869a4),
  [`653e392`](https://github.com/mattyd-ip/simulnetdevice/commit/653e392)).

### Changed

- README's screenshot now points at a single root-level `preview.png`
  instead of a duplicate copy
  ([`497f9b9`](https://github.com/mattyd-ip/simulnetdevice/commit/497f9b9)).
