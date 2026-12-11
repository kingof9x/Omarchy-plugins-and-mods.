#!/usr/bin/env bash
# Lists installed software for the Change History "Packages" tab.
# One record per line, fields separated by tabs:
#   kind  name  version  epoch  source  extra
# kind: repo | aur | appimage | snap | flatpak | binary | log
#   repo/aur: extra = 1 if explicitly installed, 0 if a dependency
#   log:      version = action (installed/removed), extra = version
#   binary/appimage: version = file type, source = full path, extra = link target
# Read-only: never changes anything, needs no root.
set -u
export LC_ALL=C
tab=$'\t'

# Repo name of every package in the sync databases (core, extra, multilib, omarchy, …).
declare -A repo_of=()
while IFS=' ' read -r r n; do repo_of[$n]=$r; done < <(expac -S '%r %n' 2>/dev/null)

# Installed packages: name, version, install date, reason ("explicit" or "dependency").
declare -A foreign=()
while read -r n; do foreign[$n]=1; done < <(pacman -Qqm 2>/dev/null)
while IFS="$tab" read -r n v t w; do
  [ -n "$n" ] || continue
  explicit=$([ "$w" = "explicit" ] && echo 1 || echo 0)
  if [ -n "${foreign[$n]:-}" ]; then
    printf 'aur\t%s\t%s\t%s\t%s\t%s\n' "$n" "$v" "$t" "AUR / local build" "$explicit"
  else
    printf 'repo\t%s\t%s\t%s\t%s\t%s\n' "$n" "$v" "$t" "${repo_of[$n]:-repo}" "$explicit"
  fi
done < <(expac --timefmt=%s -Q '%n\t%v\t%l\t%w' 2>/dev/null)

# Recent installs and removals from pacman's log (upgrades left out: too many).
if [ -r /var/log/pacman.log ]; then
  grep -E '\[ALPM\] (installed|removed) ' /var/log/pacman.log | tail -n 150 |
  while read -r stamp _ action n ver; do
    t=$(date -d "${stamp//[\[\]]/}" +%s 2>/dev/null || echo 0)
    ver=${ver#(}; ver=${ver%)}
    printf 'log\t%s\t%s\t%s\t%s\t%s\n' "$n" "$action" "$t" "pacman" "$ver"
  done
fi

# Snap and Flatpak, when installed.
if command -v snap >/dev/null; then
  snap list 2>/dev/null | tail -n +2 | while read -r n v _ _ pub _; do
    printf 'snap\t%s\t%s\t0\t%s\t\n' "$n" "$v" "snap · $pub"
  done
fi
if command -v flatpak >/dev/null; then
  flatpak list --app --columns=application,version,origin,installation 2>/dev/null |
  while IFS="$tab" read -r id v origin inst; do
    printf 'flatpak\t%s\t%s\t0\t%s\t\n' "$id" "${v:--}" "flatpak · $origin ($inst)"
  done
fi

ftype() {  # ELF, script, AppImage, link, other
  local f=$1 head
  head=$(head -c 16 -- "$f" 2>/dev/null | od -An -c | tr -d ' \n')
  case "$head" in
    177ELF*AI*) echo AppImage ;;
    177ELF*)    echo ELF ;;
    \#!*)       echo script ;;
    *)          echo other ;;
  esac
}

emit_file() {  # kind path
  local kind=$1 f=$2 target="" t type
  [ -e "$f" ] || return
  [ -L "$f" ] && target=$(readlink -f -- "$f")
  t=$(stat -L -c %Y -- "$f" 2>/dev/null || echo 0)
  type=$(ftype "$f")
  [ -n "$target" ] && type="link → $type"
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$kind" "${f##*/}" "$type" "$t" "$f" "$target"
}

# AppImages in the usual places.
declare -A seen=()
while IFS= read -r -d '' f; do
  seen[$f]=1; emit_file appimage "$f"
done < <(find "$HOME/Applications" "$HOME/AppImages" "$HOME/.local/bin" "$HOME/bin" \
              "$HOME/Downloads" "$HOME/Desktop" /opt -maxdepth 3 -type f -iname '*.appimage' -print0 2>/dev/null)

# Loose executables: not from any package. ~/.local/bin and friends, /usr/local, /opt.
for d in "$HOME/.local/bin" "$HOME/bin" "$HOME/.cargo/bin" "$HOME/go/bin" /usr/local/bin /usr/local/sbin; do
  [ -d "$d" ] || continue
  for f in "$d"/*; do
    [ -x "$f" ] && [ ! -d "$f" ] && [ -z "${seen[$f]:-}" ] || continue
    pacman -Qqo -- "$f" >/dev/null 2>&1 && continue
    # A link to a file a package owns is part of that package, not loose.
    [ -L "$f" ] && pacman -Qqo -- "$(readlink -f -- "$f")" >/dev/null 2>&1 && continue
    emit_file binary "$f"
  done
done
for f in /opt/*; do
  [ -d "$f" ] || continue
  pacman -Qqo -- "$f" >/dev/null 2>&1 && continue
  t=$(stat -c %Y -- "$f" 2>/dev/null || echo 0)
  printf 'binary\t%s\t%s\t%s\t%s\t\n' "${f##*/}" "folder in /opt" "$t" "$f"
done
exit 0
