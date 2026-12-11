#!/bin/bash
# Kernel power settings that follow the power profile (GPD Pocket 4).
# In power-saver: PCIe ASPM policy powersupersave, and AMD panel power savings
# (ABM: lowers backlight power, adjusts contrast to compensate) at level 3.
# Otherwise: ASPM policy default, panel power savings off.
# Run by power-profile-tweaks.service. Applied at start, on every profile
# change, and again after resume.

PPD=org.freedesktop.UPower.PowerProfiles
PPD_PATH=/org/freedesktop/UPower/PowerProfiles

apply() {
  local profile aspm panel f
  profile=$(busctl --system get-property $PPD $PPD_PATH $PPD ActiveProfile 2>/dev/null | sed -n 's/^s "\(.*\)"$/\1/p')
  [[ -n $profile ]] || return 0
  if [[ $profile == power-saver ]]; then aspm=powersupersave panel=3; else aspm=default panel=0; fi
  echo $aspm 2>/dev/null >/sys/module/pcie_aspm/parameters/policy || echo "Could not set ASPM policy $aspm"
  for f in /sys/class/drm/card*-eDP-*/amdgpu/panel_power_savings; do
    [[ -e $f ]] && { echo $panel 2>/dev/null >"$f" || echo "Could not set $f to $panel"; }
  done
  echo "$profile: ASPM $(grep -o '\[[a-z]*\]' /sys/module/pcie_aspm/parameters/policy), panel power savings $panel"
}

apply
{
  gdbus monitor --system --dest $PPD --object-path $PPD_PATH &
  gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1 &
  wait
} | while IFS= read -r line; do
  case $line in
    *ActiveProfile*) apply ;;
    *PrepareForSleep*false*) sleep 2; apply ;;
  esac
done
