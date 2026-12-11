# Pixelbook Go audio

**Kind:** own. Copied from the Pixelbook Go (NYNEX) as it is live on 2026-12-11.

The Atlas UCM (HiFi) profile expects PCM device 1, but the kernel exposes device 0, so the speaker card's
HiFi profile fails and the speakers are silent. They work on the **Pro Audio** profile. Omarchy 4.5's sound
panel no longer offers Pro Audio, so after that update the profile reset to off and the sound "broke".

| File | Goes to | What it does |
|---|---|---|
| `pixelbook-speakers-pro-audio.conf` | `~/.config/wireplumber/wireplumber.conf.d/` | Forces Pro Audio on the speaker (`avs_max98373`), built-in mic (`avs_dmic`) and headset jack (`avs_da7219`) cards. Names the outputs *Laptop Speakers* / *Headphones* / *Built-in Microphone*, disables the HDMI audio card (`avs_hdaudio`), hides the headset-jack mic |
| `pixelbook-speaker-gain.service` | `~/.config/systemd/user/` | Sets the MAX98373 amplifier and DSP gain with `amixer`. **Currently fails, see below** |

## Install

```bash
install -Dm644 pixelbook-speakers-pro-audio.conf ~/.config/wireplumber/wireplumber.conf.d/pixelbook-speakers-pro-audio.conf
systemctl --user restart wireplumber
pactl list cards | grep -E 'Name|Active Profile'   # speaker / dmic / da7219 cards → pro-audio

# optional, see the note below
install -Dm644 pixelbook-speaker-gain.service ~/.config/systemd/user/pixelbook-speaker-gain.service
systemctl --user daemon-reload
systemctl --user enable --now pixelbook-speaker-gain.service
```

The headset mic also needed its switches turned on once: `amixer -c 3 sset "Headset Mic Switch" on` and
`amixer -c 3 sset "Mic Switch" on` (card 3 was the DA7219 card on this machine; check `aplay -l`).

Pro Audio has no jack detection, so output does not switch on its own when headphones go in: pick
*Headphones* in the sound panel. If the speakers go silent, check the card's active profile first.

## Known problem: `pixelbook-speaker-gain.service` fails (not fixed)

The file in this folder is exactly what is on the machine, and on the machine it fails at login:

```
/bin/sh: line 77: warning: here-document at line 1 delimited by end-of-file (wanted `EOF')
pixelbook-speaker-gain.service: Main process exited, code=exited, status=1/FAILURE
```

Likely cause (not tested): systemd joins lines that end in `\` and puts a **space** where the backslash was.
Every line of the here-document therefore starts with a space, including the closing ` EOF`, so `sh` never
sees the `EOF` that ends it, and the `amixer` batch fails. The speakers work without it (WirePlumber's Pro
Audio fix is the part that matters); the service only raises the amplifier gain.

A possible fix, to test before using: put the `cset` lines in their own file and point `amixer` at it, e.g.

```ini
ExecStart=/usr/bin/amixer -c MAX98373 -q -s -i /path/to/pixelbook-speaker-gain.txt
```

(or one `ExecStart=/usr/bin/amixer -c MAX98373 -q cset name="…" value` line per control). Check the control
names still exist first with `amixer -c MAX98373 controls`.

## Headphone jack after suspend

A separate problem: the DA7219 headset codec is dead after suspend until the driver is re-probed. See
[../docs/da7219-headphone-resume-bug.md](../docs/da7219-headphone-resume-bug.md).
