# Updating Omarchy

What an Omarchy update does to the changes in this repo, and the steps that keep them. Checked on 2026-12-24 for
[Omarchy 4.6.3](https://github.com/basecamp/omarchy/releases/tag/v4.6.3).

## Steps

Do one machine at a time. `omarchy version` shows where you are.

1. From your copy of this repo, on both machines:

   ```bash
   tools/reapply-plugin-customizations/install.sh           # shows the plan, changes nothing
   tools/reapply-plugin-customizations/install.sh --apply
   ```

   A clone listed as `LEFT ALONE` has changes this repo doesn't know. It keeps working from its old copy, but won't
   follow updates until you sort it out.
2. GPD Pocket 4 only: install [gpd-hibernate-swap](hardware/gpd-pocket-4/gpd-hibernate-swap/).
3. Run `omarchy update`. Near the end, "Re-applying plugin customizations" prints one line per clone. `FAILED`
   means the old copy was kept, so nothing is lost, but the patch needs work.
4. Reboot. Don't hibernate between the update and the reboot: the kernel changes.
5. Check the bar, menu, display panel, a notification and the lock screen. On the GPD, also unlock with a finger
   and hibernate once. On the Pixelbook, check the dock.

**Already updated?** Do step 1 with `--apply --now`, then steps 2, 4 and 5.

**`./restore --apply` after an update** puts this repo's copies of the clones back, which can be older than your
Omarchy. Run `~/.config/omarchy/hooks/post-update.d/20-reapply-plugin-customizations` afterwards.

## What 4.6.1 to 4.6.3 does to each piece

| Piece | Overwritten by the update? | Works on 4.6.3? |
|---|---|---|
| Own and third-party plugins, `shell.json`, `shell.toml`, Hyprland files | No | Yes, no change needed |
| `kingof9x.power`, `kingof9x.weather` | No; the built-ins didn't change | Yes |
| `kingof9x.notifications` | Rebuilt by the hook | Yes |
| `kingof9x.menu`, `kingof9x.monitor` | No; the built-ins didn't change | Yes. They now follow updates too |
| `afterburn.lock` | No, so it missed a fix | Yes, now rebuilt by the hook. The fix is for waking the fingerprint reader after the screen blanks |
| `kingof9x.dock` (Pixelbook) | No | The old patch no longer fitted. Moved to the 4.6.3 dock |
| `plugins/kingof9x.dock` (GPD, not in use) | No | Not needed: the built-in app grid now scrolls by touch |
| Screensaver colours, boot logo, Claude Code tools, power saver | No | Yes: the files and commands they use didn't change |
| GPD hibernation swap priority (`/etc/fstab`) | **Yes** | Needs [gpd-hibernate-swap](hardware/gpd-pocket-4/gpd-hibernate-swap/) |
| Superwhisper "keep microphone ready" on laptops | Only if you never set it yourself: then it is turned off to save power | Dictation works; the first words may start slower. Turn it back on in Superwhisper if you miss it |

Coming from 4.5 (`omarchy version` on the Pixelbook), the update also replaces the boot splash and login screen,
rewrites `monitors.lua` (with a backup) and swaps Nautilus for Omarchy's Files, so the Nautilus extension stops
being used. Keep the Pixelbook on `linux-lts` with its i915 options.

## How this was checked

In a cloud container, not on the laptops: the hook was run from 4.6.1 to 4.6.3 on copies of both setups, and the
real Omarchy 4.6.3 shell was started with both bar layouts. The plugins loaded without errors, and the bar, menu,
display panel, lock preview and a notification were drawn. The Pixelbook dock loaded, but was not seen on screen.
Touch, fingerprint, hibernation, boot and Hyprland itself were not tested.
