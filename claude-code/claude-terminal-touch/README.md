# Claude Terminal Touch

Lets you answer Claude Code by tapping. When Claude asks a multiple-choice question or wants
approval, the Omarchy menu opens with big, touch-friendly rows. Tap one and the answer goes
straight back to Claude.

* **Questions:** one row per option, plus "Type my own answer…", "Speak my answer" and "Answer in the terminal".
* **Questions in plain text:** when Claude ends a reply with a question in its text (say "Want me to commit it?"),
  a card shows it with "Type my own answer…", "Speak my answer" and "Answer in the terminal", plus Yes and No when it
  reads as a yes-or-no question. For an "A, or B?" question (say "Keep the old file, or delete it?") the card shows
  each choice as a button in place of Yes and No. Above the question, the card shows Claude's reply. A long reply shows
  as a short summary (its headings and the first sentence of each paragraph); tap "Show the full reply" to read all of it.
  Questions from the question tool show the text Claude wrote before it asked. Your answer goes back to Claude and it carries on. While the card is open the terminal
  waits for it, as with any question: pick "Answer in the terminal" (or press Esc on the card) to answer there. A
  message you type in the terminal meanwhile is queued until the card is answered or closed; the spinner line says
  so. Esc in the terminal also stops the wait and closes the card. Not in scripted runs (`claude -p`, the SDK).
  Turn it off with `CLAUDE_TOUCH_REPLY=0`.
* **Plans:** when Claude asks to leave plan mode, the card shows the plan with "Yes, go ahead", "No, keep planning"
  and "No, say what to change" (typed or spoken).
* **MCP requests:** when an MCP server asks you for a choice or a form (an elicitation), the card offers "Answer it here",
  then asks each field in turn (choices, yes/no, typed text or numbers), or "Decline". A request to open a link offers
  "Open the link".
* **Approvals:** Yes, "Yes, and don't ask again" (when Claude Code offers it), No, "No, and say what to do instead" and "Answer in the terminal".
* **Speaking:** records from your default mic (`pw-record`) until you tap "Done talking", turns it into text with
  Superwhisper (`superwhisper transcribe`, which never pastes), and shows it so you can send it or try again.
  The voice rows only appear when `superwhisper` and `pw-record` are installed.
* **One window:** the question and its answers are drawn together in the plugin's own window
  (`scripts/question-card/shell.qml`, run with `quickshell`), in the Omarchy menu's style: the question in smaller,
  dimmer, tighter text (14 px, under an 11 px "Claude asks"), a light grey line, then the answers (long labels and descriptions wrap; each row grows to fit). Tap a row, or use Up/Down and Enter, 1–9 for an answer,
  A tap outside shrinks it to a small "Claude is waiting…" bar at the top of the screen; tap the bar to bring
  it back. To leave, pick "Answer in the terminal" or press Esc (the same thing). If the hook is stopped (Esc in the
  terminal), the card closes by itself. Its sizes, colors and font come from Omarchy's own `Commons` (Style and Color, linked
  as `scripts/question-card/Commons`), so it follows the theme and `~/.config/omarchy/shell.toml`. If that window
  can't load (say, after an Omarchy update), the regular Omarchy menu is used instead.
* **Typing:** "Type my own answer…" opens the plugin's own text box in the same style, with a blinking cursor (the
  Omarchy menu hides its caret). Enter or Send sends; Shift+Enter starts a new line; Back returns to the question;
  Esc answers in the terminal; a tap outside hides it in the bar.
* **Going back:** from the second question of a set there is a "Back to the previous question" row. After the last
  answer a "Check your answers" screen lists every answer: tap "Send my answers", tap an answer to change it, or go
  back to the last question (and from there, further back).
  Cancelling the text box or a voice answer shows the question again.
* **Icons tell rows apart:** answers are numbered 1, 2, 3…; the extra rows get a keyboard, microphone or terminal icon;
  approvals get a check or a cross.
* **Waiting in line (with the claude-critter bar widget, Clawd):** questions come one at a time, oldest first.
  A new question pops up only while its own terminal window is the focused one. Otherwise it waits in Clawd's line:
  when you're in another window, the screen is locked, a fullscreen app (a video, a game) is focused,
  while another question is open or waiting, or always with "Enable queue" on in Clawd's right-click menu. Clawd
  goes to his bed with an "I need your help!" bubble and a count; tap him for the oldest. A question that waits because you were
  elsewhere also opens by itself when you switch back to its terminal (or its tab), unless another question is open. Answering an open question
  opens the next one (with "Enable queue" on, only once you've started from Clawd). A question can wait up to a day
  (the hooks' timeout). Without Clawd, sessions take turns on a lock (`$XDG_RUNTIME_DIR/claude-terminal-touch/menu.lock`).
* Close the menu, press Esc on the card or pick "Answer in the terminal" and you get the normal terminal prompt, zoomed in.
* While a card waits, Claude Code's spinner line says so (the hooks' `statusMessage`), so a stalled terminal
  explains itself.

Needs Hyprland and Omarchy (`omarchy-menu-select`). Elsewhere it only zooms the terminal.

## Drawn by a terminal effect

On mains power every card (questions, approvals, and the follow-ups: the text box,
"Listening…", the review list) is drawn by a random [ttfx](https://github.com/omacom/ttfx)
effect (decrypt, beams, fireworks…) in the colours the active Omarchy theme shows: its
accent, text and background shades only. Every colour the effect draws is snapped to
the nearest of those, so blends never bring in other hues. The card
opens with its frame, rows and buttons; the effect then builds its real text in place,
each line in its own font, and keeps the colours the effect finished in (a line that
changes, or scrolling, shows the theme's normal text again). Tap or
press any key to skip. On battery, with reduced motion turned on, or without `ttfx`, the
text is there straight away. `CLAUDE_TOUCH_FX=0` turns it off. `scripts/fx.py` picks the
effect and colours; `question-card/shell.qml` runs ttfx over a grid laid out like its text.

## Install

```bash
# unzip so you have ~/claude-terminal-touch, then inside Claude Code:
/plugin marketplace add ~/claude-terminal-touch
/plugin install claude-terminal-touch@kingof9x-claude-terminal-touch
# restart Claude Code
```

Try it for one session without installing: `claude --plugin-dir ~/claude-terminal-touch`

## Zoom fallback terminals

| Terminal | How it zooms |
|---|---|
| kitty | `kitty @ set-font-size` (needs `allow_remote_control yes` in kitty.conf); otherwise falls through to Hyprland |
| Alacritty | `alacritty msg config font.size=…` (2x your configured size), reset afterwards |
| Anything else on Hyprland (Ghostty, foot…) | sends the terminal's own zoom shortcut (Ctrl+= ×4, then Ctrl+0) to that window with `hyprctl dispatch sendshortcut` |

## On/off switch: the Omarchy plugin

<!-- Added 2026-12-11 by a Claude Code session, requested by kingof9x. -->
The Omarchy plugin **Claude Terminal Touch** (`kingof9x.claude-touch`, in
`~/.config/omarchy/plugins/`) is listed with the other shell plugins and is the quick
switch: `omarchy plugin disable kingof9x.claude-touch` (or the Plugin Manager) and
Claude asks in the terminal again, at once, in every session; `enable` brings the
cards back. touch.py reads it from `shell.json`. With that plugin folder not
installed, cards are on, as before.

The hooks stay in this Claude Code plugin: only Claude Code can run code when
Claude asks something, so this part can't move into the Omarchy shell.

## Settings (environment variables)

| Variable | Default | |
|---|---|---|
| `CLAUDE_TOUCH` | `1` | `0` turns it off |
| `CLAUDE_TOUCH_FX` | `1` | `0` turns off the ttfx intro |
| `CLAUDE_TOUCH_WIDTH` | `900` | width of the tap menu in pixels |
| `CLAUDE_TOUCH_STEPS` | `4` | zoom steps for the Hyprland method |
| `CLAUDE_TOUCH_ALACRITTY_SIZE` | 2x config | exact font size while zoomed in Alacritty |
| `CLAUDE_TOUCH_KITTY_POINTS` | `8` | points added in kitty |
| `CLAUDE_TOUCH_WRAP` | from width | questions longer than this many characters go in the card (about 69 at 900 px) |
| `CLAUDE_TOUCH_FOCUS` | `1` | `0` lets questions pop up even when their terminal isn't focused (fullscreen apps still hold them back) |
| `CLAUDE_TOUCH_REPLY` | `1` | `0` stops cards for questions Claude asks in plain text |
| `CLAUDE_TOUCH_QUEUE_WAIT` | `86280` | without Clawd: seconds a question waits for another session's menu before using the terminal |

## Known limits

* The terminal window is found by its process (Ghostty, foot, Alacritty, Kitty). When one terminal holds several Claude
  sessions (tabs, splits), it also matches the window title against the session's title; if Claude hasn't titled the
  session yet, any tab of that window counts. Inside tmux, over ssh or in an editor's terminal, the window can't be found
  and questions pop up as before.

* After you approve a command, the zoom stays on until that command finishes.
* If you deny something, it zooms out when Claude makes its next move or finishes.
