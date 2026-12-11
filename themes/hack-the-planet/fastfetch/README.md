# Fastfetch logo (NYNEX.OS floppy)

Copied from the Pixelbook Go (NYNEX) on 2026-12-11.

| File | Goes to | What it is |
|---|---|---|
| `about.txt` | `~/.config/omarchy/branding/about.txt` | The logo: a floppy disk with **NYNEX.OS** on the label (block characters). Omarchy's fastfetch config reads its logo from this file. Made from `~/Work/hack-the-planet-build/nynex-logo/floppy.txt` |
| `config.jsonc` | `/etc/fastfetch/config.jsonc` (root) | Omarchy's fastfetch config with two edits: the logo drawn in orange `#ff7a1a` (`38;2;255;122;26`) instead of green, and the OS line reading `NYNEX.OS (Omarchy <version>)` |
| `changes-from-omarchy.patch` | — | The two edits above as a diff against Omarchy's original (from `omarchy-settings` 4.5.0) |

## Install

```bash
cp ~/.config/omarchy/branding/about.txt ~/.config/omarchy/branding/about.txt.bak 2>/dev/null
install -Dm644 about.txt ~/.config/omarchy/branding/about.txt

sudo cp /etc/fastfetch/config.jsonc /etc/fastfetch/config.jsonc.pre-nynex
sudo install -m644 config.jsonc /etc/fastfetch/config.jsonc
fastfetch
```

> **Updates can undo the colour and OS line.** `/etc/fastfetch/config.jsonc` belongs to the
> `omarchy-settings` package, so an Omarchy update that ships a new version replaces it. Then apply the two
> edits again (`changes-from-omarchy.patch` shows them) rather than copying the old file over a newer one.
> The logo itself (`about.txt`, in your home folder) is not touched by updates.
