#!/bin/bash
# Install (or remove) the NYNEX.OS logo on the boot splash, the disk-unlock prompt, the login screen and the
# reboot / shutdown screen. Needs root:
#
#   sudo tools/nynex-boot-logo/install.sh            install, then rebuild the boot image
#   sudo tools/nynex-boot-logo/install.sh --check    show what is installed; changes nothing
#   sudo tools/nynex-boot-logo/install.sh --remove   take it all away again, then rebuild the boot image
#
# 2026-12-14, Claude Code session, asked by kingof9x: so ./restore can put the boot branding on the Pixelbook Go
# too. It changes no package file and no kernel option. It only adds the nynex-splash hook to HOOKS (a drop-in in
# /etc/mkinitcpio.conf.d/); the hook swaps the logo file in the initramfs and does nothing when Omarchy's
# omarchy-splash hook is not in HOOKS. Other drop-ins (like the Pixelbook's zz-no-kms.conf) are left alone.
# The boot image is rebuilt the way this machine does it: limine-mkinitcpio (Limine, the Pixelbook),
# else omarchy-boot-rebuild (systemd-boot / UKI, the GPD), else mkinitcpio -P.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
share=/usr/local/share/nynex-splash
units=(usr-share-omarchy-default-splash-ui-Logo.qml.mount nynex-shutdown-logo.path)
files=(
  "$share/logo.png" "$share/Logo.qml" "$share/shutdown.png"
  /etc/initcpio/install/nynex-splash /etc/mkinitcpio.conf.d/zz-nynex-splash.conf
  /etc/systemd/system/usr-share-omarchy-default-splash-ui-Logo.qml.mount
  /etc/systemd/system/nynex-shutdown-logo.path /etc/systemd/system/nynex-shutdown-logo.service
  /etc/pacman.d/hooks/nynex-logo-unmount.hook /etc/pacman.d/hooks/nynex-logo-remount.hook
)

rebuild() {
  if command -v limine-mkinitcpio >/dev/null; then
    echo "Rebuilding the boot image: limine-mkinitcpio"; limine-mkinitcpio
  elif command -v omarchy-boot-rebuild >/dev/null; then
    echo "Rebuilding the boot image: omarchy-boot-rebuild"; omarchy-boot-rebuild
  else
    echo "Rebuilding the boot image: mkinitcpio -P"; mkinitcpio -P
  fi
}

check() {
  local f u
  for f in "${files[@]}"; do [[ -e $f ]] && echo "  present  $f" || echo "  missing  $f"; done
  for u in "${units[@]}"; do echo "  $(systemctl is-enabled "$u" 2>/dev/null || echo disabled)  $u"; done
  if grep -qs omarchy-splash /etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf; then
    echo "  omarchy-splash is in HOOKS: the boot splash and disk-unlock prompt will show the logo"
  else
    echo "  NOTE: omarchy-splash is not in HOOKS here, so the boot splash keeps its own logo (the login and"
    echo "        reboot screens still change). Check with: grep -r HOOKS /etc/mkinitcpio.conf*"
  fi
}

case "${1:-}" in
  --check) check; exit 0 ;;
  --remove|--uninstall)
    [[ $EUID -eq 0 ]] || { echo "Run it with sudo." >&2; exit 1; }
    systemctl disable --now "${units[@]}" 2>/dev/null || true
    rm -f -- "${files[@]}"; rmdir --ignore-fail-on-non-empty "$share" 2>/dev/null || true
    systemctl daemon-reload
    rebuild
    echo "Removed. Change the theme once (omarchy theme set <name>) to get Omarchy's own reboot icon back."
    exit 0 ;;
  "") ;;
  *) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

[[ $EUID -eq 0 ]] || { echo "Run it with sudo." >&2; exit 1; }
[[ -d /usr/share/omarchy/default/splash/ui ]] || {
  echo "This Omarchy has no /usr/share/omarchy/default/splash/ui (it needs Omarchy 4.6 or newer). Nothing changed." >&2
  exit 1; }

install -Dm644 -t "$share" "$here/logo.png" "$here/Logo.qml" "$here/shutdown.png"
install -Dm644 "$here/nynex-splash" /etc/initcpio/install/nynex-splash
install -Dm644 "$here/zz-nynex-splash.conf" /etc/mkinitcpio.conf.d/zz-nynex-splash.conf
install -Dm644 -t /etc/systemd/system "$here/usr-share-omarchy-default-splash-ui-Logo.qml.mount" \
  "$here/nynex-shutdown-logo.path" "$here/nynex-shutdown-logo.service"
install -Dm644 -t /etc/pacman.d/hooks "$here/nynex-logo-unmount.hook" "$here/nynex-logo-remount.hook"
systemctl daemon-reload
systemctl enable --now "${units[@]}"
systemctl start nynex-shutdown-logo.service || true      # put the reboot icon in place now, not at the next theme change
rebuild
echo
check
echo
echo "Done. Reboot to see the boot splash and disk-unlock logo. Undo: sudo $0 --remove"
