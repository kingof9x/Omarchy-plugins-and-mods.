#!/bin/bash
# Give the plugin clones on this machine the customizations/ folder that lets
# them follow Omarchy updates, and install the post-update hook that uses it.
#
#   ./install.sh              show what it would do; changes nothing
#   ./install.sh --apply      do it. Run it before `omarchy update`: the update rebuilds the clones
#   ./install.sh --apply --now   also rebuild the clones now (use this if you already updated)
#   --fingerprint <folder>   print the line to add to known-copies.sha256 for that clone
#   --force <plugin id>       accept a clone that is not a copy this repo knows (repeat for more)
#
# A rebuild replaces the clone with "Omarchy's built-in + the saved patch". So a
# clone is accepted only if its files match a version this repo knows
# (customizations/known-copies.sha256); any other clone has changes that the
# patch may not hold, and is left alone. Clones that are not installed here are
# skipped. Home folder only, no sudo. Every rebuild keeps the old copy in
# ~/.local/state/omarchy-clone-backups/.
set -euo pipefail

repo=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
plugins="$HOME/.config/omarchy/plugins"
hooks="$HOME/.config/omarchy/hooks/post-update.d"
clones=(
  plugins/kingof9x.menu
  plugins/kingof9x.monitor
  plugins/kingof9x.power
  plugins/kingof9x.weather
  plugins/kingof9x.notifications
  plugins/afterburn.lock
  hardware/pixelbook-go/plugins/kingof9x.dock
)

apply=0 now=0 forced=" " print=""
while (( $# )); do
  case $1 in
    --apply) apply=1 ;;
    --now) now=1 ;;
    --force) forced+="${2:?--force needs a plugin id} "; shift ;;
    --fingerprint) print=${2:?--fingerprint needs a folder}; shift ;;
    -h | --help) sed -n '2,/^set /{/^set /d;s/^# \{0,1\}//;p}' "$0"; exit 0 ;;
    *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
  shift
done

# The clone's own files: not the notes, the manifest (its version changes), this
# tool's folder, or files another program makes there (the lock screen's embers).
fingerprint() {
  (cd "$1" && find . \( -path ./customizations -o -name 'embers.*' -o -name __pycache__ \) -prune -o \
    -type f ! -name manifest.json ! -name README.md ! -name CUSTOMIZATIONS.md ! -name CHANGES.patch ! -name '*.bak*' -print |
    LC_ALL=C sort | xargs -d '\n' sha256sum | sha256sum | cut -d' ' -f1)
}

if [[ -n $print ]]; then
  fingerprint "$print"
  exit 0
fi

(( apply )) || echo "Plan only; nothing changes. Add --apply to do it."
problems=0
for path in "${clones[@]}"; do
  id=${path##*/} src="$repo/$path/customizations" live="$plugins/${path##*/}"
  if [[ ! -d $live ]]; then
    echo "  $id: not installed here, skipped"
  elif [[ -d $live/customizations && -f $live/customizations/changes.patch ]]; then
    echo "  $id: already follows updates; refresh its reapply.sh"
    (( ! apply )) || install -m755 "$src/reapply.sh" "$live/customizations/reapply.sh"
  elif [[ $forced == *" $id "* ]] || grep -qx "$(fingerprint "$live")" "$src/known-copies.sha256"; then
    echo "  $id: add customizations/ so the next update rebuilds it"
    if (( apply )); then
      cp -a "$src" "$live/customizations"
      # Not the repo's fingerprint: this makes the next hook run rebuild the clone.
      echo pending > "$live/customizations/base.sha256"
    fi
  else
    echo "  $id: LEFT ALONE, its files are not a version this repo knows. Compare it with $path,"
    echo "      then use --force $id if you don't need what differs"
    problems=1
  fi
done

echo "  hook: $hooks/20-reapply-plugin-customizations"
if (( apply )); then
  install -Dm755 "$repo/tools/reapply-plugin-customizations/20-reapply-plugin-customizations" \
    "$hooks/20-reapply-plugin-customizations"
  if (( now )); then "$hooks/20-reapply-plugin-customizations"; fi
fi
exit $problems
