#!/bin/bash
# Run Live from the Push 3 SSD in an offline container.
# - /opt/push3 comes read-only from the drive (the drive itself is also mounted read-only).
# - Options-desktop.txt replaces Options.txt, without the "faceless" Push options.
# - All files that Live writes go to ./home (delete it to reset).
# - --network=push3-offline: Live cannot contact Ableton or Sentry.
# - The Core Library comes read-only from the data partition.
# - LIBGL_ALWAYS_SOFTWARE=1: Mesa in Ubuntu 20.04 is too old for the Radeon 890M, so Live draws with llvmpipe.
# - --ipc=host: X11 shared memory (MIT-SHM) with Xwayland; without it the window stays white.
# - AUDIO=1 gives Live the sound cards (/dev/snd) and ALSA MIDI.
# Usage: [AUDIO=1] ./run.sh [seconds]   (default: run until you close Live)
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC=/run/media/kingof9x/primary/opt/push3
TIMEOUT=${1:+timeout $1}
mkdir -p "$HERE/home"
SND=()
# LIVE_ENV="A=1 B=2" passes extra environment variables to Live (for tests).
XENV=(); for kv in ${LIVE_ENV:-}; do XENV+=(-e "$kv"); done
[ "${AUDIO:-0}" = 1 ] && SND=(--device /dev/snd --group-add keep-groups)
exec podman run --rm --name push3-live-test --network=push3-offline --ipc=host \
  --userns=keep-id --user "$(id -u):$(id -g)" "${SND[@]}" "${XENV[@]}" \
  -e LIBGL_ALWAYS_SOFTWARE=1 -e HOME=/home/ableton -e DISPLAY="$DISPLAY" -e LD_LIBRARY_PATH=/opt/push3/lib \
  -v /tmp/.X11-unix:/tmp/.X11-unix:ro \
  -v /run/udev:/run/udev:ro -v /etc/machine-id:/etc/machine-id:ro \
  -v "$SRC":/opt/push3:ro \
  -v "$HERE/Options-desktop.txt":/opt/push3/Options.txt:ro \
  -v "$HERE/home":/home/ableton \
  -v "/run/media/kingof9x/data/Music/Ableton/Live 11 Core Library":"/home/ableton/Music/Ableton/Live 11 Core Library":ro \
  -w /opt/push3 \
  push3-live-test $TIMEOUT /opt/push3/Live
