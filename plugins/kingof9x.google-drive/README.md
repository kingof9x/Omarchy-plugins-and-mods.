# Google Drive

<!-- 2026-12-12, Claude Code session, asked by kingof9x: added so the GPD bar can be rebuilt from this repo. -->

**Kind:** own. Google Drive in the bar: sign in, mount `~/GoogleDrive` with google-drive-ocamlfuse, storage use and
recent files.

Needs the AUR package `google-drive-ocamlfuse`. Sign-in is done by google-drive-ocamlfuse in your browser; its
tokens stay in `~/.gdfuse/` and are never in this repo. Install: copy this folder to
`~/.config/omarchy/plugins/`, run `omarchy restart shell`, and put it on the bar. Not hardware-specific.
