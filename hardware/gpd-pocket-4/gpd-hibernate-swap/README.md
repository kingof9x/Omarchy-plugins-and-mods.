# Hibernation swap priority

**Kind:** own systemd drop-in. GPD Pocket 4 only. Needs root.

On 2026-12-07 hibernation failed with `Error -12 creating image` while the swapfile had a lower priority than zram.
The fix was `pri=200` in `/etc/fstab`. Omarchy 4.6.2 replaces that setup (migration `1797109732`): the swapfile
becomes `noauto` in fstab, and `omarchy-hibernate-swap.service` turns it on just before hibernating, with
priority 0. The fstab `pri=200` is no longer used, so this drop-in puts the priority back in the service.

That the error comes back without it is an inference from the earlier failure. It has not been reproduced on 4.6.2.

## Install

Safe before or after the Omarchy update. Before it, the drop-in waits for the service to exist.

```bash
sudo install -Dm644 50-priority.conf /etc/systemd/system/omarchy-hibernate-swap.service.d/50-priority.conf
sudo systemctl daemon-reload
```

## Check

After the update and a reboot:

```bash
systemctl cat omarchy-hibernate-swap.service     # ends with this drop-in, "swapon -p 200"
swapon --show                                    # only zram; the swapfile is off until you hibernate
```

Then hibernate once with your work saved, and look at the result:
`journalctl -b 0 | grep -E 'Finished System Hibernate|Failed to start System Hibernate'`.

If a later Omarchy release changes the `ExecStart` line of its unit, copy the new line here and keep `-p 200`.

## Remove

```bash
sudo rm /etc/systemd/system/omarchy-hibernate-swap.service.d/50-priority.conf
sudo systemctl daemon-reload
```
