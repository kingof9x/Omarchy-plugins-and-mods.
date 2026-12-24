# Re-apply plugin customizations after an update

**Kind:** own Omarchy hook (`post-update`).

After `omarchy update`, runs `customizations/reapply.sh` in every plugin folder that has one, then restarts the
shell once if anything was rebuilt. Each script rebuilds its clone from Omarchy's new built-in and applies its saved
patch again. It does nothing when the built-in did not change, and keeps the old copy when the patch no longer fits.

Clones covered: `kingof9x.menu`, `kingof9x.monitor`, `kingof9x.power`, `kingof9x.weather`,
`kingof9x.notifications`, `afterburn.lock`, and the Pixelbook's `kingof9x.dock`.

## Install

```bash
./install.sh           # shows the plan; changes nothing
./install.sh --apply   # do this before `omarchy update`
```

It installs the hook and adds `customizations/` to the clones on this machine that match a copy this repo knows
(`customizations/known-copies.sha256`). A clone with other changes is left alone, because a rebuild would drop them.
Home folder only, no `sudo`. If you already updated, use `--apply --now`. `--help` lists the rest.

Old copies are kept in `~/.local/state/omarchy-clone-backups/`. The steps for a whole update are in
[UPDATING.md](../../UPDATING.md).

## After changing a clone

Save the new difference from the built-in in its `customizations/changes.patch`, or the next rebuild drops it. Add
the output of `./install.sh --fingerprint <folder>` to its `known-copies.sha256`.
