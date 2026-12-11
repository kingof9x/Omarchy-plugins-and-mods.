# disable-av1 (Chromium extension)

**Kind:** own. Made 2026-11-07 on the Pixelbook Go.

The Pixelbook Go's Intel UHD 615 (Gen 9.5) has no AV1 hardware decoder, so AV1 streams (YouTube etc.) decode
in software and use a lot of CPU. This content script runs at `document_start` in every frame and reports AV1
(`av01`) as unsupported to `MediaSource.isTypeSupported`, `HTMLMediaElement.canPlayType` and `navigator.mediaCapabilities.decodingInfo`, so sites serve VP9 or H.264, which
the GPU decodes.

## Install

```bash
mkdir -p ~/.config/omarchy/extensions
cp -r disable-av1 ~/.config/omarchy/extensions/
```

Then add `,$HOME/.config/omarchy/extensions/disable-av1` (written out as the full path) to the
`--load-extension=` line in `~/.config/chromium-flags.conf` / `~/.config/chrome-flags.conf`, as in
[`../config/chromium/`](../config/chromium/), and restart the browser. Check in `chrome://media-internals`
that videos use a hardware decoder (`VaapiVideoDecoder` / `VDAVideoDecoder`).
