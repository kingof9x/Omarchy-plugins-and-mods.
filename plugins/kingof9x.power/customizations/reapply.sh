#!/bin/bash
# Rebuild this cloned plugin from Omarchy's current built-in and re-apply
# its saved patch. The clone is this script's parent folder; the built-in it
# came from is named in customizations/source. Run for every clone by
# ~/.config/omarchy/hooks/post-update.d/20-reapply-plugin-customizations
# after each Omarchy update; safe to run by hand. See ../CUSTOMIZATIONS.md.
#   --force  rebuild even if the built-in plugin hasn't changed
set -euo pipefail

here=$(dirname "$(readlink -f "$0")")
clone=$(dirname "$here")
plugins=$(dirname "$clone")
builtin=$(cat "$here/source")
name=$(basename "$clone")
repo="$HOME/.config"

notify() { omarchy-notification-send "$@" 2>/dev/null || notify-send "$@" || true; }
fingerprint() { (cd "$builtin" && find . -type f ! -name manifest.json | sort | xargs sha256sum | sha256sum | cut -d' ' -f1); }

[[ -d $clone && -d $builtin ]] || exit 0
new=$(fingerprint)
if [[ ${1:-} != --force && $new == "$(cat "$here/base.sha256" 2>/dev/null)" ]]; then
  exit 0
fi

# Commit the current state first (rule: commit before and after).
git -C "$repo" add -A -- "$clone" >/dev/null 2>&1 || true
git -C "$repo" commit -q -m "$name: state before re-applying customization" -- "$clone" >/dev/null 2>&1 || true

stage=$(mktemp -d "$plugins/.reapply.XXXXXX")
trap 'rm -rf "$stage"' EXIT
cp -aL "$builtin/." "$stage/"
# Keep the clone's id and name, take the built-in's new version.
jq --slurpfile b "$builtin/manifest.json" '.version = $b[0].version' "$clone/manifest.json" > "$stage/manifest.json"
cp -a "$here" "$stage/customizations"

if ! (cd "$stage" && patch -p1 --forward --silent < customizations/changes.patch >/dev/null); then
  notify -u critical "$name customization needs redoing" \
    "Omarchy changed the plugin and the patch no longer fits. Your old copy is still in use. See $clone/CUSTOMIZATIONS.md"
  exit 1
fi
cp -a "$clone/CUSTOMIZATIONS.md" "$stage/" 2>/dev/null || true
echo "$new" > "$stage/customizations/base.sha256"

backup="$HOME/.local/state/omarchy-clone-backups/$name-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$(dirname "$backup")"
mv "$clone" "$backup"
mv "$stage" "$clone"
trap - EXIT

git -C "$repo" add -A -- "$clone" >/dev/null 2>&1 || true
git -C "$repo" commit -q -m "$name: rebuilt from Omarchy $(omarchy version 2>/dev/null) and re-applied customization

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" -- "$clone" >/dev/null 2>&1 || true

omarchy restart shell >/dev/null 2>&1 || true
notify "$name customization re-applied" "Rebuilt from the updated Omarchy plugin."
