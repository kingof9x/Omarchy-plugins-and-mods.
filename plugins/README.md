# GPD Pocket 4: every plugin in `~/.config/omarchy/plugins/`

<!-- 2026-12-12, Claude Code session, asked by kingof9x: a Pixelbook Go session could not rebuild the GPD's bar
from this repo, because some plugins were missing and Claude Critter's upstream was deleted. -->

Read from the GPD Pocket 4 on 2026-12-12 (Omarchy 4.6.1). The bar layout that uses them is
[config/shell/shell.json](../config/shell/shell.json). Plugins made on the Pixelbook Go are in
[hardware/pixelbook-go/plugins/](../hardware/pixelbook-go/plugins/).

**Kind:** *own* = written from scratch · *clone* = `omarchy plugin clone` of a built-in, with changes · *fork* = copy
of someone else's plugin under a new id · *git clone* = `omarchy plugin add <url>`, with or without a local patch ·
*package* = installed by a package.

| Plugin id | Kind | Used | Source | Commit | Local changes | In this repo |
|---|---|---|---|---|---|---|
| `airtzro.claude-critter` | git clone | yes | <https://github.com/airtzro/claude-critter> (**deleted upstream**; GPL-3.0, by airtzro) | `05355fac8daa689b4676488fb9edfb001c864f0d` | yes | Whole patched folder: [airtzro.claude-critter/plugin/](airtzro.claude-critter/plugin/), and the patch [local.patch](airtzro.claude-critter/local.patch) |
| `io.github.iammhador.claude-pulse` | git clone | yes | <https://github.com/iammhador/omarchy-claude-pulse.git> | `206713b1e068a9c41ac0669de7922dbfde012c6c` | yes | [local.patch](io.github.iammhador.claude-pulse/local.patch), upstream copy in [vendor/plugins/](../vendor/plugins/io.github.iammhador.claude-pulse/) |
| `io.github.juancasanueva.plugin-manager` | git clone | yes | <https://github.com/juancasanueva/omarchy-plugin-manager.git> | `3123f7c55931c5aa9be8c044ffc53f74d32d96ab` | yes | [local.patch](io.github.juancasanueva.plugin-manager/local.patch), upstream copy in [vendor/plugins/](../vendor/plugins/io.github.juancasanueva.plugin-manager/) |
| `djc.tomb-stone` | git clone | no (base of Touch Tools) | <https://github.com/coxdylan7/tomb-stone> | `e389e2fe369a1186efe4f6f82b17a7bce7c2d1a2` | no | Pinned copy: [vendor/plugins/djc.tomb-stone/](../vendor/plugins/djc.tomb-stone/) |
| `kingof9x.touch-tools` | fork of `djc.tomb-stone` | yes | this repo | — | — | [kingof9x.touch-tools/](kingof9x.touch-tools/), plus [fork.patch](kingof9x.touch-tools/fork.patch) against Tomb Stone `e389e2f` |
| `afterburn.lock` | clone of `omarchy.lock` | yes | made by the Afterburn theme's `extras/install.sh` (<https://github.com/silverwulf212/omarchy-afterburn-theme>, theme commit `f6158b7`) | — | yes (VJ output on the lock screen) | [afterburn.lock/](afterburn.lock/) |
| `superwhisper.panel` (folder `superwhisper-panel`) | package | yes | link to `/opt/superwhisper/assets/omarchy-plugin/superwhisper-panel`, from the AUR package `superwhisper-bin` | package version | no | Nothing: install `superwhisper-bin`, then link the folder (see below) |
| `kingof9x.antigravity-pulse` | own | yes | this repo | — | — | [kingof9x.antigravity-pulse/](kingof9x.antigravity-pulse/) |
| `kingof9x.claude-touch` | own | yes | this repo | — | — | [kingof9x.claude-touch/](kingof9x.claude-touch/) |
| `kingof9x.claude-waiting` | own | no (old: Claude Critter does this now) | this repo | — | — | [kingof9x.claude-waiting/](kingof9x.claude-waiting/) |
| `kingof9x.dictate` | own | yes | this repo | — | — | [kingof9x.dictate/](kingof9x.dictate/) |
| `kingof9x.git-history` | own | yes | this repo | — | — | [kingof9x.git-history/](kingof9x.git-history/) |
| `kingof9x.github-sync` | own | yes | this repo | — | — | [kingof9x.github-sync/](kingof9x.github-sync/) |
| `kingof9x.google-drive` | own | yes | this repo | — | — | [kingof9x.google-drive/](kingof9x.google-drive/) |
| `kingof9x.omawin` | fork of Omawin (Diogo Chaves) | yes | this repo | — | — | [kingof9x.omawin/](kingof9x.omawin/) |
| `kingof9x.menu` | clone of `omarchy.menu` | yes | this repo | — | — | [kingof9x.menu/](kingof9x.menu/) |
| `kingof9x.monitor` | clone of `omarchy.monitor` | yes | this repo | — | — | [kingof9x.monitor/](kingof9x.monitor/) |
| `kingof9x.notifications` | clone of `omarchy.notifications` | yes | this repo | — | — | [kingof9x.notifications/](kingof9x.notifications/) |
| `kingof9x.power` | clone of `omarchy.power` | yes | this repo | — | — | [kingof9x.power/](kingof9x.power/) |
| `kingof9x.weather` | clone of `omarchy.weather` | yes | this repo | — | — | [kingof9x.weather/](kingof9x.weather/) |
| `kingof9x.dock` | clone of `omarchy.dock` | no | this repo | — | — | [kingof9x.dock/](kingof9x.dock/): kept only for its touch-scrolling app grid; a cloned dock loses its pins and theme icons, so the GPD uses the built-in `omarchy.dock` |

The clones and forks are full folders: copy them. The git clones are kept as pinned upstream copies in
[vendor/plugins/](../vendor/plugins/): `vendor/plugins/install <id>` copies one and applies its patch, with no
network. Claude Critter's upstream is gone; its whole patched folder is here.

## How to install each kind

Plugins go in `~/.config/omarchy/plugins/`. Run `omarchy restart shell` after you add or change one (a plugin reload
is not always enough). Then copy [config/shell/shell.json](../config/shell/shell.json) to
`~/.config/omarchy/shell.json`, or put each plugin on the bar by hand.

**Full folders (own, clone, fork, Claude Critter):**

```bash
cp -r plugins/kingof9x.touch-tools ~/.config/omarchy/plugins/
cp -r plugins/airtzro.claude-critter/plugin ~/.config/omarchy/plugins/airtzro.claude-critter
```

Copy the folder only, not this repo's `README.md` or `*.patch` files next to it (they do no harm if you do).

**Git clones with a patch (Claude Pulse, Plugin Manager):**

```bash
omarchy plugin add https://github.com/juancasanueva/omarchy-plugin-manager.git
cd ~/.config/omarchy/plugins/io.github.juancasanueva.plugin-manager
git checkout 3123f7c55931c5aa9be8c044ffc53f74d32d96ab
git apply /path/to/repo/plugins/io.github.juancasanueva.plugin-manager/local.patch
```

**Unchanged git clone (Tomb Stone, needed only as the base that `plugin-mods` compares Touch Tools with):**

```bash
omarchy plugin add https://github.com/coxdylan7/tomb-stone
```

**Superwhisper's panel:**

```bash
yay -S superwhisper-bin
ln -s /opt/superwhisper/assets/omarchy-plugin/superwhisper-panel ~/.config/omarchy/plugins/superwhisper-panel
```

**Afterburn's lock screen:** install the Afterburn theme and run its `extras/install.sh` (it makes the clone and
the `cloneSourceRestores` entry in `shell.json`). Then copy [afterburn.lock/](afterburn.lock/) over it for the local
change.

After an Omarchy update, [tools/reapply-plugin-customizations](../tools/reapply-plugin-customizations/) rebuilds the
clones, and [tools/plugin-mods](../tools/plugin-mods/) updates the git clones and the Touch Tools fork with their
patches.

## Hardware-specific

- `kingof9x.touch-tools`: its `output` (`eDP-1`) and rotation numbers in `shell.json` are for the GPD's portrait
  panel. On other hardware, set `output` to your built-in panel (`hyprctl monitors`) and check the rotate buttons.
- `kingof9x.power`, `kingof9x.monitor`: work on any laptop.
- All others: not hardware-specific.
