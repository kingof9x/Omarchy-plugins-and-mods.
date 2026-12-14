# Third-party plugins: copies kept here

<!-- 2026-12-13, Claude Code session, asked by kingof9x: keep every third-party plugin in this repo so a restore
or a future ISO never depends on an upstream repo that can disappear (Claude Critter's already did). -->

A pinned, **unchanged** copy of every third-party Omarchy plugin used on the GPD Pocket 4 or the Pixelbook Go.
All are MIT-licensed; each folder keeps its own `LICENSE` and the author's credit. Local changes stay as patches
in this repo, and are applied when the plugin is installed, so the copies here always match upstream exactly.

[SOURCES.tsv](SOURCES.tsv) has one line per plugin: id, upstream URL, the exact commit copied, the date it was
copied, license, the patch to apply (or `-`) and an extra folder to copy in (or `-`).

Not here: Claude Critter (its upstream is deleted; the patched copy is in
[plugins/airtzro.claude-critter/plugin/](../../plugins/airtzro.claude-critter/plugin/)), Superwhisper's panel (comes
with the `superwhisper-bin` package) and Flea Shelf (comes with the `flea` package).

## Install

```bash
vendor/plugins/install --list                                  # what is here
vendor/plugins/install io.github.rodrigogbhs.omaopacity       # one or more ids
vendor/plugins/install --all                                   # everything
omarchy restart shell
```

It copies each plugin to `~/.config/omarchy/plugins/<id>`, applies its patch, and leaves an already-installed plugin
alone. It needs no network and no sudo. Then enable the plugin in the Plugin Manager or `shell.json`.
`./restore` uses these copies too, for the GPD's Claude Pulse, Plugin Manager and Tomb Stone.

## Commits

- GPD plugins (Claude Pulse, Plugin Manager, Tomb Stone) and the two patched Pixelbook plugins (omaopacity,
  Screensaver Manager): the exact commits those machines run.
- The other Pixelbook plugins: upstream's latest commit on 2026-12-13. The Pixelbook may run an older commit;
  check with `git -C ~/.config/omarchy/plugins/<id> rev-parse HEAD` there and copy that one instead if it matters.

## Updating a copy

```bash
git clone <url> /tmp/p && git -C /tmp/p checkout <new commit>
rm -rf vendor/plugins/<id> && mkdir vendor/plugins/<id> && git -C /tmp/p archive HEAD | tar -x -C vendor/plugins/<id>
```

Then change its commit and date in `SOURCES.tsv`, and check its patch still applies (`git apply --check`).
