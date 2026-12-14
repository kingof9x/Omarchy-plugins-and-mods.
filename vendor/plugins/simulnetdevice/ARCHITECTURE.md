# Architecture

How the codebase is put together, how to test it, what's adapted from
the built-in plugin, and the invariants each file relies on. For end-user docs
see `README.md`.

## Testing

| Command | Runs | Needs | CI |
|---|---|---|---|
| `make test` | `tests/test_model.js`: the `Model.js` functions, the state-file script against a temporary `$HOME`, and the status, apply, and route-metric scripts against stub `nmcli`/`ip`/`ping` executables that log their arguments | `node` | yes |
| `make shell-check` | `tests/check_scripts.js`: `shellcheck` on every script `Model.js` builds, taken from the command builders' argv; fails when an exported `*Command` builder isn't listed in it | `node`, `shellcheck` | yes |
| `make qml-check` | `qmllint` on the QML files with the Omarchy shell on the import path; the exit code is the result, and warnings about unresolved `qs.*` types are expected | Omarchy | no |
| `make wifi-test` | Quickshell runtime checks for password text, focus, selection, row movement, cancellation, and submission | Omarchy, Qt Quick Test | no |
| `make qml-test` | `wifi-test` plus runtime checks for band-action identity, status lifetimes, route coordination, profile editors, popup scrolling, and theme colors | Omarchy, Qt Quick Test | no |
| `make native-test` | Native Wayland popup sizing, focus, reopening, crowded password rows, and saved-profile scrolling with stub commands | Running Omarchy Wayland session, Qt Quick Test | no |
| `make install-test` | Local Git install/update/removal through Omarchy's CLI, a fresh clone's validation, and legacy state-file reads/writes in temporary homes with stub shell IPC | Omarchy, Git history, Qt Quick Test | no |
| `make validate` | `test`, `shell-check`, `qml-check`, `qml-test`, then `omarchy plugin validate .` | Omarchy, Qt Quick Test | no |

`tests/test_model.js` is a plain-node runner with no dependencies. CI
(`.github/workflows/ci.yml`) also checks that `manifest.json` parses.
The QML runtime suites use mock devices and command executables, installed
Omarchy controls, and a popup surface capped at 320 pixels.
QML checks use `$OMARCHY_PATH/shell`, defaulting to
`/usr/share/omarchy/shell` when `OMARCHY_PATH` is unset. An explicit
`OMARCHY_SHELL_DIR` overrides that location, for example
`make validate OMARCHY_SHELL_DIR=/path/to/omarchy/shell`.
`make native-test` uses the installed `KeyboardPanel` and opens a temporary
bar/popup surface. It uses isolated settings and stub network commands.
`SIMULNETDEVICE_TEST_ARTIFACTS=/output/directory make native-test` also saves
a popup image. Native checks run separately from `make validate`.
`make install-test` updates from the committed 0.2.2 snapshot. An explicit
`UPGRADE_FROM=<commit>` selects another starting point. It uses local Git
origins, isolated homes and runtime directories, and stub shell IPC. The
user's installed plugins and shell configuration are outside these homes.

To run a checkout in the shell, place it (or a symlink to it) at
`~/.config/omarchy/plugins/simulnetdevice`, then:

```bash
omarchy plugin enable simulnetdevice
omarchy restart shell
omarchy-shell simulnetdevice open   # opens the popup
```

Each queued network change (start, result, refusal) and the plugin
disable result are logged to the shell's journal with a `simulnetdevice:`
prefix.

## Repo layout

| File | Responsibility |
|---|---|
| `manifest.json` | Plugin manifest (id `simulnetdevice`, bar-widget) |
| `Panel.qml` | Bar icon + popup shell; combines both sections, owns the `MutationQueue`, the default-route probe and "Set primary" transaction, the keyboard-cursor controller, the `omarchy.network` conflict banner, and the ping-target settings file |
| `MutationQueue.qml` | Runs every `nmcli`/CLI network change, one at a time, and reports each result |
| `CommandProcess.qml` | Delivers one completion per launch, including failed executable startup |
| `WifiSection.qml` | Wi-Fi status, radio toggle, band selection, primary-route control, nearby-network list |
| `EthernetSection.qml` | Ethernet status, connect/disconnect, DHCP/Static form, primary-route control |
| `StatsGrid.qml` | Shared per-interface ping/throughput/IP/gateway grid, the no-reply indicator + Reconnect button, and that interface's ping-target editor |
| `OutcomeLine.qml` | A section's result line for its last change: 30s countdown for timed lines, optional Undo button |
| `ProfileList.qml` | Saved static-IP profiles UI + JSON persistence |
| `WifiScanList.qml` | Nearby-network scan list, join/password prompt, forget |
| `Model.js` | Pure parsing/formatting/validation helpers, the mutation-queue state, and every embedded shell script with its argv builder (testable under plain `node`) |

## Design overview

**Two independent, self-contained sections, not one shared state machine.**
`WifiSection.qml` and `EthernetSection.qml` each own their own `info`
object, `Process`/`Timer` polling, and form state. Neither reads the
default route — every status query is scoped directly to that section's
own interface (`ip`/`nmcli ... dev $iface`). `Panel.qml` is a thin shell:
it instantiates one of each section, lays them out in a `Grid` (1 or 2
columns depending on `twoColumn`), and picks the bar icon.

**"Set primary" is derived from routes and changed in one transaction.**
`Panel.qml` polls `ip -j route show default` for IPv4 and IPv6 (every 3s
while open; every 15s while closed and both interfaces are connected) and
passes `Model.primaryInterface()`'s result to both sections as
`primaryIface`/`primaryFamily`/`primaryTie`: the interface whose default
route has the lower metric, judged on IPv4 and falling back to IPv6. A
section's "Set primary" or reset button emits `setPrimaryRequested` /
`automaticRouteRequested`; `Panel.changeRouteMetrics()` queues one
`Model.routeMetricCommand` covering both targets, which sets the preferred
profile's IPv4 and IPv6 route-metric and applies it before touching the
other profile, stopping at the first failing stage. It covers exactly
two interfaces.

**Per-instance state.** Each section is a component instance with its
own `info`, form state, and timers. The one shared object is
`Panel.qml`'s `MutationQueue`, passed to both sections as `mutations`.

**The ping target is per interface; `Panel.qml` owns the settings
file.** Each `StatsGrid.qml` instance has its own `pingTarget` and
gear-triggered editor. `Panel.qml` reads and writes
`~/.config/simulnetdevice/settings.json` (`wifiPingTarget`,
`ethernetPingTarget`, `linkPingTargets`). A save from either editor goes
through that section's `pingTargetSaveRequested` signal to
`Panel.qml`'s `setPingTarget(section, value)`, which sets one or both
targets depending on `linkPingTargets` and saves. Turning
`linkPingTargets` on sets both values to the one from the section whose
toggle was flipped.

**`Model.js` holds all the pure logic.** Parsing (`parseKeyValue`),
formatting, validation, and the throughput/ping/route-metric/profile math
all live here with no QML/Quickshell imports, and run under plain
`node`. QML files call into `Model.js` for this logic.

**Keyboard navigation is a central controller over two sections.**
`Panel.qml` owns the cursor state (`cursorSection`, `cursorGroup`,
`cursorItem`). Each section exposes `navGroupIds`, `navGroupCount(id)`,
`navActivate(id, item)`, `navDelete(id, item)`, and receives
`cursorActive`/`cursorGroup`/`cursorItem` back as input properties, with
`cursorGroup` arriving as `-1` whenever the cursor belongs to the other
section. Each section computes its own `currentGroupId` (the group name
the cursor is on, or `""`), so every control's `hasCursor` binding is
`currentGroupId === "id" && cursorItem === N`. Neither section imports or
references the other. The conflict banner is a third, `"banner"` section
(`bannerNav` in `Panel.qml`, same four members) with one group whose
items are its buttons.

Groups are vertically-stacked content, navigated with `j`/`k`; items within
a group are horizontally-adjacent controls, navigated with `h`/`l`. The
nearby-network list (`WifiSection.qml`) and the saved-profile list
(`EthernetSection.qml`) each generate one group per row, keyed by
identity (`"network:<key>"`, `"profile:<name>"`), and `Panel.qml` follows
the cursor's group id when rows move. The first keypress after the
cursor is hidden (or after its group vanished) shows it without moving.

`Panel.qml`'s `moveCursor(dx, dy)` hands the cursor between sections,
depending on `panel.twoColumn`: `j`/`k` spill into the other section only
while stacked (single column), landing on that section's first group when
moving down or its last group when moving up. `h`/`l` spill into the other
column only while side by side, landing on a group with the same id if the
destination section has one, else on "hero"; `l` lands on item 0 of the
destination group, `h` on its last item. The row crossing (`j`/`k`,
stacked mode) always lands on item 0. While the banner is shown, `k` from
the first group of Wi-Fi (or of either column while side by side) moves to
it, and `j` from it moves to Wi-Fi's first group; if the banner goes away
under the cursor, the cursor goes inactive on Wi-Fi.

Mouse hover does not move the keyboard cursor.

**Status is read only while the popup is open.** Each section's status
script (`Model.ETHERNET_STATUS_SCRIPT` / `WIFI_STATUS_SCRIPT`) runs every
3s while `opened`, pings the section's target, and ends with an `end`
line. `Model.acceptStatus()` rejects a run that timed out or lacks that
line, and the section keeps its previous snapshot with `statusStale` set.
Values are passed through `emit()`, which replaces tabs and newlines with
spaces. While closed, `isConnected`, `hasCable`,
Wi-Fi signal and SSID come from Quickshell's `Networking` objects
(`statusFresh` is false), and no status script runs. Each run captures its
device key and popup generation; completion belongs to that same open
generation.

Status query captures are limited to 64 KB. Failed device, profile, or
route queries reject the snapshot; empty trailing fields are preserved.

**Connections are identified by UUID.** The Ethernet status script
reports the device's active connection UUID; with none active, it lists
saved `802-3-ethernet` profiles whose `connection.interface-name` and MAC
restrictions fit the device and uses one only if exactly one fits
(`candidates` is 0, 1, or 2 for at least two matches). MAC restrictions use
the permanent address from `ip -j link`, or the current address when its
kernel assignment type is permanent. Discovery checks up to 64 wired
profiles and excludes bridge/bond ports. Incomplete enumeration, failed
restriction reads, or advanced `match.*`/MAC denylist restrictions yield
`candidates=-1` and leave the profile unset. Active controller ports expose
status with `ipv4_supported=0`; profile mutation controls are hidden.
Wi-Fi only has a profile
while connected. All nmcli changes pass `uuid <U>` and, when activating, `ifname <iface>`.
Connect/disconnect use `nmcli device connect/disconnect <iface>`. A
section's `deviceKey` combines its interface name and selected-device
generation. Selecting another device resets its per-device state;
changing a cloned MAC on the same device preserves that state.

**CLI network changes go through `MutationQueue`.** Sections call
`runChange(kind, label, command, successText, onDone)`, which enqueues
onto `Panel.qml`'s `MutationQueue` with the section's target (`"wifi"` or
`"ethernet"`; route changes take both). The queue's state is pure
(`Model.queueEnqueue/queueNext/queueFinish`): FIFO, one command running at
a time, a busy target refuses another item, and a finish is applied only
to the item that's running. Each command runs to completion. Each result
is logged via `console.info/warn` (`simulnetdevice:` prefix) and shown in
the section's outcome line (`Model.mutationErrorText()` maps timeouts and
script stages to messages). A section's `busy` covers its target, and its
mutating controls are disabled while busy. Radio on/off
(`Networking.wifiEnabled`) and Wi-Fi join/disconnect/forget go through
Quickshell's API instead of the queue; the scan list pauses while a Wi-Fi
queue item or band read-back runs, and a Wi-Fi section counts its list's
action as busy. Route changes require both sections to be idle before
capturing their profiles.
Apply, reconnect, and route commands check the captured active UUID
before changes and reactivation. A changed or unreadable connection stops
the remaining stages. Inactive-profile apply captures an empty active UUID.

`CommandProcess.qml` wraps each process launch with a `settled` signal.
Failed executable startup completes with exit 127. Queue targets are
released before callbacks run; callback errors are logged and the next
queued item can start.

**Ethernet IPv4 is a draft plus an explicit apply.** `formMode` and the
three fields are a draft; the DHCP/Static buttons only change it.
`Model.ipv4ChangeSet(info, mode, fields)` computes the nmcli
property/value pairs that move the live profile to the draft (empty when
nothing differs; DHCP leaves DNS alone). `applyDraft()` captures
`Model.ipv4Snapshot(info)` as `undoOffer`, then runs
`Model.APPLY_PROFILE_SCRIPT`: `connection modify` (exit 10 on failure),
then, only with a cable, `device reapply` when the profile is the active
one, else one `connection up uuid ... ifname ...` (exit 11). `undoOffer`
is shown on the result line (`OutcomeLine`) unless the save itself
failed, lasts as long as that line's 30s countdown (its `expired` signal
clears it), is dropped when any other change starts, and applies the
snapshot the same way. The draft re-syncs from the live profile after a
change, on open, and when the profile changes, except after an exit-10
failure.

**A band change is checked by reading it back.** `setBand()` queues an
interface- and UUID-scoped band update through `nmcli`; on exit 0
the next status read (a read already running is followed by a fresh one)
goes through `Model.bandCheck(target, info)`. A `mismatch` (the setting
didn't change, or the connection isn't on the pinned band) makes
`finishBandCheck()` queue the previous band as part of the same action
(`switchBandBack`); the switch-back is checked and not reverted. The
reason stays on the result line for 30s (`setTimedOutcome`). A failed
read is reported without switching back. Each band action captures the
device key, profile UUID, and network object. A changed adapter, UUID, or
network invalidates its callbacks. The read-back checks the device's
active UUID before and after reading the band setting.
Available bands come from that interface's cached NetworkManager scan.
An activation failure restores the original profile's previous band
setting without activating another profile.

**Result lines.** Each section's `OutcomeLine` sits below the separator
under the stats, above the band/IPv4 controls (Wi-Fi shows that separator
whenever either is visible). Successes clear after a visible 30s
countdown; errors stay until the next change, except when shown with Undo
(Ethernet) or as a band switch-back reason (Wi-Fi), which are timed too.

**Ping loss shows a Reconnect button.** `StatsGrid.qml`'s `noReplies` is true while
`Model.isSustainedPingLoss()` holds for the last 5 samples; with
`canReconnect` set by the section, it shows a Reconnect button that emits
`reconnectRequested`. Sections answer with `Model.reconnectCommand()`
(`connection up uuid ... ifname ...`) through the queue.
Ping exit status 1 records an unanswered echo. Other failures or invalid
output emit `ping_error=1`, clear ping history, and show "Unavailable".

**The `omarchy.network` conflict banner checks live state on each open.**
`Panel.qml` runs `omarchy plugin list --json | jq` once each time the
popup opens to read the built-in plugin's `enabled`/`canDisable` state.
`canDisable` gates whether the "Disable it" button appears; it needs a
second click within 5s, and a non-zero exit is shown in the banner.
Dismissal ("Keep both") creates a marker file
(`~/.config/simulnetdevice/hide-network-conflict-notice`).

**State files go through one bash script.**
`settings.json`, `profiles.json`, and the conflict-notice marker are all
read, written, and checked by `Model.STATE_IO_SCRIPT`, run via
`Model.stateIoCommand()`. It requires an absolute `$HOME`; enters
`$HOME`, `.config`, and `simulnetdevice` with `cd -P` and then checks the
entered directory (owned by the user, not writable by group or others),
which accepts a symlinked directory whose target passes; reads
with `dd iflag=nofollow,nonblock`, preserving bytes through base64 and
refusing anything over `STATE_IO_MAX_BYTES` (64 KB); and writes to a fresh `mktemp` file that is
fsynced and renamed into place with `mv -T`, removed by a trap if the
script is interrupted. A symlinked or non-regular file, a file not owned
by the user, a file writable by others, or an unsafe directory is refused
(exit 5). Profile serialization is checked against the UTF-8 byte limit
before launching the write process.

Reading and decoding are separate: `Model.decodeProfiles` /
`decodeSettings` return `{ ok, ..., error }`, and a file that is
malformed, the wrong shape, has an invalid version field, newer than
`PROFILES_VERSION` / `SETTINGS_VERSION`, or (profiles) over `MAX_PROFILES`
or containing duplicate names leaves writes
disabled and shows `Model.stateDecodeErrorText()`. Both files are written
with a `version` field; the older bare-array profiles format still loads.
`Panel.qml` and `ProfileList.qml` re-read on each open. Each edit bumps a
generation counter and sets a dirty flag: a read started before an edit
is discarded, a save clears the flag only if no newer edit happened, and
while dirty (after a failed save) opening retries the save instead of
reading.

Route-metric writes, band pinning, DHCP/Static, and connect/disconnect all
change NetworkManager's own state through `nmcli`. Wi-Fi scanning
(`WifiDevice.scannerEnabled`) is one flag shared with other plugins,
without reference counting: with both popups open, closing one turns
scanning off for the other until it's reopened.

## What's original vs. adapted from `omarchy.network`

Parts of SimulNetDevice come from the built-in `omarchy.network` plugin:

**Taken from** the built-in plugin's `Panel.qml`:
- `findDevice(type)` in both `WifiSection.qml` and `EthernetSection.qml` —
  picks the connected device of a given `DeviceType`, else the
  first-enumerated one.
- The shape of the Wi-Fi scan-list per-row action state machine in
  `WifiScanList.qml` (`runNetworkAction`, `clearNetworkAction`,
  `checkActionCompletion`). Here each action is bound to the `WifiNetwork`
  object, with `settleAction` for failures,
  timeouts, and networks that leave the scan.

**Adapted** from the built-in plugin's `Model.js`:
- Throughput-rate delta math (`throughputState`) and ping/packet-loss
  rolling-average math (`pingLatencyState` and friends), pulled out of
  inline QML into pure `Model.js` functions, one independent history per
  `StatsGrid` instance.

**Original to SimulNetDevice**, with no equivalent in the built-in plugin:
- The dual-interface architecture described above; the built-in plugin
  shows one interface at a time.
- `MutationQueue.qml` and the UUID-based status/apply scripts.
- "Set primary" / route-metric pinning in its entirety.
- DHCP/Static IPv4 toggle and saved static-IP profiles (`ProfileList.qml`).
- Ethernet connect/disconnect.
- Both status scripts, the no-reply indicator and Reconnect button, and
  the apply/Undo flow.
- The keyboard-navigation architecture (`Panel.qml`'s central cursor
  controller). The built-in plugin has a flat `focusSection` state machine
  over a single network's controls instead — see "Keyboard navigation"
  above.
- The `omarchy.network` conflict banner. The built-in plugin has no
  equivalent.
- The configurable, per-interface ping target with an optional shared
  mode. The built-in plugin's ping target is hardcoded.

**Wi-Fi band selection** uses `nmcli` directly with the selected interface
and profile UUID. Band status uses the cached access-point frequencies
and the profile's band setting.

**Framework boilerplate that looks borrowed but isn't**: the
`Panel { moduleName; ipcTarget; manageIpc: false }` root wiring and the
`qs.Ui`/`qs.Commons` component set (`PanelSectionHeader`, `PanelToolTip`,
`BarIconButton`, `IpcHandler`, `KeyboardPanel`, `PanelKeyCatcher`, etc.) are
conventions every Omarchy shell plugin uses, not anything specific to
`omarchy.network`.

## Invariants

- **`hasProfile` is not `isConnected`.** An Ethernet profile can be a
  saved candidate for a disconnected adapter (`profileActive` false);
  Reconnect and "Set primary" require `profileActive`.
- **Network changes start from a click or keypress.** Every nmcli/CLI
  change goes through `MutationQueue` (a band change's one switch-back is
  part of that same action). The timers near changes are `OutcomeLine`'s
  countdown (clears a result line and its Undo) and the arm/confirm
  timers (forget, disconnect, delete, plugin disable); they don't run
  commands.
- **A queued command runs to completion.** `MutationQueue` doesn't set
  its `Process`'s `running` to false; a busy target refuses new items. A
  new change takes a target and goes through
  `runChange`/`mutations.enqueue`.
- **Accessibility is set on each instance.** The `qs.Ui` controls declare
  no `Accessible.*` of their own, so every `Button`, `PanelActionButton`,
  `ToggleSwitch`, and `TextField` here sets its role, name, and
  `Accessible.onPressAction` (or `onToggleAction`) where it's used. A new
  control needs the same.
- **Throughput uses the status script's own clock.** The scripts emit
  `sample_time` (seconds since boot, from `/proc/uptime`) next to the byte
  counters, and `Model.throughputState` divides by that; a gap that isn't
  positive or is over an hour restarts the baseline.
- **Keyboard groups are keyed by id.** `Panel.qml` stores
  `cursorGroupKey` and re-finds it when a section's `navGroupIds` change;
  if the group is gone the cursor goes inactive. Rows use stable ids
  (`network:<key>` from `Model.wifiRows`, `profile:<name>`, with profile
  names unique).
- **`staticPanelOpen` and `manualEntryOpen` are two separate disclosure
  states.** Clicking "Static" toggles `staticPanelOpen`, revealing the
  saved-profiles list (`ProfileList.qml`); the panel closes on a second
  click or the popup closing. `manualEntryOpen` is nested inside that,
  behind its own "Enter manually…" button.
- **Popup content scrolls inside the screen-height cap.** The viewport
  reveals the keyboard cursor and focused fields. Closing the static
  panel cancels its profile-name editor and releases its focus.
- **The nearby-network list is a `ListView`, not a `Repeater`**, capped at
  `visibleRowCount` rows (`WifiScanList.qml`), scrolling for the rest.
- **Scan rows are reconciled by key in a `ListModel`.** The password row
  is the view's current item. Its draft belongs to `WifiScanList.qml`,
  and a focused editor keeps its focus when rows move.
  `Model.wifiRowChanges()` plans inserts, moves, updates, and removals
  using indexed keys and prefix counts in O(n log n) time with O(n)
  temporary storage. Existing delegates follow `ListModel.move()`.
  Inactive scan lists defer row reconciliation until reopening. Wi-Fi
  column stretching is capped by the popup viewport height.
- **Static-IP fields are set imperatively** (`setFields()` writes
  `addressInput.text = ...` directly), with no `text:` binding.
- **Shell scripts take values as positional args**, not interpolated
  into the script string; e.g. `APPLY_PROFILE_SCRIPT` takes
  the UUID, interface, and property/value pairs as `$1`, `$2`, `$4...`.
- **Every `Process` runs under `timeout -k 2 <secs>` and bounds its own
  output.** Status polls use 5s; commands that change network state use
  15s for one interface or 30s for a two-interface route change. A script whose output is collected pipes it through
  `head -c 65536` inside the script, with `set -o pipefail` wherever the
  exit code matters. Output that isn't collected goes to `/dev/null`. No
  process has a stderr collector: change commands merge stderr into their
  capped stdout, and nmcli activations use `-w 12` so nmcli gives up
  before the 15s hard timeout. A new `Process` uses the same bounds.
- **A `TextField` that becomes invisible does not lose `activeFocus`.**
  `anyFieldFocused`-style gates key off the form's own open/closed flag
  (`manualEntryOpen`, `addingProfile`, `passwordSsid !== ""`), not the
  field's raw `.activeFocus` alone. `Panel.qml`'s key catcher reclaims
  focus for itself the moment that gate clears.
- **`StatsGrid.qml`'s `pingTargetDraft` re-syncs on every `pingTarget`
  change**, including a linked edit from the sibling section while the
  editor is open. The same handler clears ping sample history.
- **A `Panel.qml` function named `<property>Changed` collides with the
  base `Panel` type's change signals** (e.g. `settings`), and the shell
  doesn't load the plugin.
