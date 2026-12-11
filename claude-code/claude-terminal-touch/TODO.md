# TODO

<!-- Updated 2026-12-10 by a Claude Code session, requested by kingof9x. -->

Done in 0.28.0 (2026-12-10): Esc on the card answers in the terminal; touch.py
closes its card on SIGTERM/SIGHUP (Esc in the terminal); the card closes by
itself when its hook run is gone; the hooks show a `statusMessage` while a card
waits.

## Still open

- When a card is hidden in Clawd's line and you type in the terminal, the
  message is queued until the card is answered or closed. The spinner line now
  says why. Maybe also bring the hidden card up when you focus its terminal
  (the card already does this once, for cards that start hidden).
- A shorter `reply` timeout than 86400 s in `hooks/hooks.json` (keep
  `CARD_WAIT` in step with it).
