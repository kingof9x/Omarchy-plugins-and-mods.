#!/usr/bin/env python3
"""claude-terminal-touch: answer Claude's questions and approvals by tapping.

Called as a Claude Code hook:
  touch.py ask      PreToolUse on AskUserQuestion
  touch.py permit   PermissionRequest (plans from ExitPlanMode get their own card)
  touch.py reply    Stop: Claude ended its reply with a question in plain text
  touch.py elicit   Elicitation: an MCP server asks for a choice or a form

It opens the Omarchy menu (big, touch-friendly rows) with the choices. Your tap
goes straight back to Claude. "Speak my answer" records you and turns it into text with
Superwhisper (nothing is pasted). If you close the menu or pick "Answer in the
terminal", it prints nothing, so the normal terminal prompt appears (zoomed in,
via zoom.sh).
"""
import json
import os
import re
import shutil
import subprocess
import signal
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
WIDTH = os.environ.get("CLAUDE_TOUCH_WIDTH", "900")
TERMINAL = "Answer in the terminal"
OTHER = "Type my own answer…"
VOICE = "Speak my answer"
EDIT = "Edit my answer"
SAY_INSTEAD = "No, and say what to do instead"
BACK = "Back to the previous question"
SEND = "Send my answers"


def clean(s, limit=200):
    s = " ".join(str(s).split())  # no tabs or newlines: they break menu rows
    return s if len(s) <= limit else s[: limit - 1] + "…"


def fallback():
    """Let the terminal prompt appear, zoomed in."""
    subprocess.run(["bash", os.path.join(HERE, "zoom.sh"), "in"], stdin=subprocess.DEVNULL)
    sys.exit(0)


def line_chars():
    """Characters that fit on the menu's one-line prompt at WIDTH (measured: ~70 at 900 px)."""
    try:
        return max(20, int(os.environ.get("CLAUDE_TOUCH_WRAP") or (int(WIDTH) - 75) / 11.8))
    except ValueError:
        return 69


CARD = os.path.join(HERE, "question-card", "shell.qml")
OMARCHY_COMMONS = "/usr/share/omarchy/shell/Commons"


def card_ready():
    """The card needs quickshell and Omarchy's Commons, linked next to it as
    `Commons` (it imports qs.Commons for the menu's sizes, colors and font)."""
    if not shutil.which("quickshell") or not os.path.isfile(CARD) or not os.path.isdir(OMARCHY_COMMONS):
        return False
    link = os.path.join(os.path.dirname(CARD), "Commons")
    if not os.path.isdir(link):  # a plugin copy may have dropped the link
        try:
            if os.path.islink(link):
                os.remove(link)
            os.symlink(OMARCHY_COMMONS, link)
        except OSError:
            return False
    return True


def fullscreen_focused():
    """True if the focused window is fullscreen (a video, a game) in Hyprland."""
    try:
        r = subprocess.run(["hyprctl", "activewindow", "-j"], capture_output=True, text=True, timeout=2)
        return bool(int(json.loads(r.stdout or "{}").get("fullscreen", 0)) & 2)
    except (OSError, ValueError, TypeError, subprocess.TimeoutExpired):
        return False


def parent(pid):
    try:
        with open(f"/proc/{pid}/stat") as f:
            return int(f.read().rsplit(")", 1)[1].split()[1])
    except (OSError, ValueError, IndexError):
        return 0


def comm(pid):
    try:
        with open(f"/proc/{pid}/comm") as f:
            return f.read().strip()
    except OSError:
        return ""


def session_title():
    """This session's title, as Claude Code puts it in the terminal's title bar
    (the last "ai-title" line of the transcript), or ""."""
    path = (DATA or {}).get("transcript_path")
    title = ""
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                if '"ai-title"' in line:
                    try:
                        title = json.loads(line).get("aiTitle") or title
                    except ValueError:
                        pass
    except (OSError, TypeError):
        pass
    return title.strip()


MY_WINDOW = None


def my_window():
    """The Hyprland window running this Claude session: (address, title) or (None, "").
    Found by walking up from this hook to a process that owns a window. title is
    this session's title when that terminal runs other Claude sessions too (tabs,
    splits): then the window only counts as this session's while its title shows
    it. None in tmux, over ssh or in an editor's terminal. Worked out once a run."""
    global MY_WINDOW
    if MY_WINDOW is not None:
        return MY_WINDOW
    MY_WINDOW = (None, "")
    try:
        r = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=2)
        clients = json.loads(r.stdout or "[]")
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return MY_WINDOW
    owners = {c.get("pid") for c in clients}
    term, pid = 0, os.getppid()
    for _ in range(12):
        if pid <= 1:
            break
        if pid in owners:
            term = pid
            break
        pid = parent(pid)
    if not term:
        return MY_WINDOW
    windows = [c for c in clients if c.get("pid") == term]
    sessions = 0
    for entry in os.listdir("/proc"):
        if entry.isdigit() and comm(int(entry)) == "claude":
            q = int(entry)
            for _ in range(12):
                q = parent(q)
                if q == term:
                    sessions += 1
                    break
                if q <= 1:
                    break
    if len(windows) == 1 and sessions <= 1:
        MY_WINDOW = (windows[0].get("address"), "")
        return MY_WINDOW
    # Several windows or sessions in one process: the session's title picks the window.
    title = session_title()
    match = [c for c in windows if title and title in (c.get("title") or "")]
    if len(match) == 1:
        MY_WINDOW = (match[0].get("address"), title)
    elif len(windows) == 1:
        MY_WINDOW = (windows[0].get("address"), title)
    return MY_WINDOW


def session_focused():
    """Is this session's terminal window (with its tab showing, see my_window) the
    focused window? True when the window can't be found: then it behaves as
    before and shows the card."""
    address, title = my_window()
    if not address:
        return True
    try:
        r = subprocess.run(["hyprctl", "activewindow", "-j"], capture_output=True, text=True, timeout=2)
        active = json.loads(r.stdout or "{}")
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return True
    if active.get("address") != address:
        return False
    return not title or title in (active.get("title") or "")


def screen_locked():
    try:
        return subprocess.run(["pgrep", "-x", "hyprlock"], stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL, timeout=2).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


DATA = None  # the hook's input, for session_title()

# This hook run's cards: Clawd's line knows them by this process (one entry per
# question, however many cards it takes). After the first card, follow-ups (the
# text box, the next question of a set) open straight away: you are answering.
RUN = os.getpid()
# 2026-12-11, Claude Code session, asked by kingof9x: the card shows Claude's reply
# (or a short summary of it) above the question, so you can see why Claude asks.
# CONTEXT is (summary, full text); ask() and reply() set it. Empty: no reply part.
CONTEXT = ("", "")
CONTEXT_SHORT = 600    # a reply up to this length shows in full
CONTEXT_FULL = 8000    # the most of a reply that the card holds
SHOWN_ONCE = False
CARD_WAIT = 86400 - 120   # hooks.json gives the hook a day: a question can wait through a film

# Esc on the card writes this instead of an answer: the same as "Answer in the terminal".
# (2026-12-10, a Claude Code session, requested by kingof9x.)
TERMINAL_MARK = "@@terminal@@"
# Running children (the card, pw-record). Esc in the terminal makes Claude Code stop
# this hook with SIGTERM; stopped() then closes them, so no card stays on screen
# with nobody waiting for its answer. (2026-12-10, requested by kingof9x.)
CHILDREN = []
MODE = ""


def stopped(signum, frame):
    for p in list(CHILDREN):
        try:
            p.terminate()
        except OSError:
            pass
    sys.exit(0)  # main()'s finally still leaves Clawd's line


def to_terminal():
    """Esc on the card: do what the "Answer in the terminal" row does."""
    if MODE == "reply":
        sys.exit(0)  # the question stays in the terminal
    fallback()


def done_with_line():
    """Leave Clawd's line: the next waiting question may open."""
    subprocess.run(["omarchy-shell", "-q", "claude-waiting", "done", str(RUN)],
                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def clawd_here():
    """Is Clawd (claude-critter, IPC target claude-waiting) on the bar to keep the line?"""
    try:
        r = subprocess.run(["omarchy-shell", "claude-waiting", "ping"], capture_output=True, text=True,
                           stdin=subprocess.DEVNULL, timeout=3)
        return r.returncode == 0 and r.stdout.strip() == "ok"
    except (OSError, subprocess.TimeoutExpired):
        return False


def start_hidden():
    """Should a new card wait in Clawd's line instead of popping up? Yes when this
    session's terminal isn't the focused window (or the screen is locked), while a
    fullscreen app is focused, with "Enable queue" on in Clawd's menu, or while
    another question is open or waiting (one at a time, oldest first). Asking
    takes this question's place in the line."""
    if SHOWN_ONCE:
        return False
    hidden = (os.environ.get("CLAUDE_TOUCH_FOCUS", "1") != "0" and (screen_locked() or not session_focused())) \
        or fullscreen_focused()
    try:
        r = subprocess.run(["omarchy-shell", "claude-waiting", "policy", CARD, str(RUN), "1" if hidden else "0"],
                           capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=3)
        return hidden or (r.returncode == 0 and r.stdout.strip() == "wait")
    except (OSError, subprocess.TimeoutExpired):
        return hidden


def own_window(mode, prompt, rows=None, multiple=False, initial="", effect=False):
    """Show the question and its answers (or a text box) in the plugin's own
    window, drawn like the Omarchy menu. Returns (shown, result): shown is False
    if the window couldn't run (use the Omarchy menu instead); result is the
    text written by the window, or None if you closed it."""
    global SHOWN_ONCE
    if not card_ready():
        return False, None
    text = clean(prompt, 2000)
    long = len(text) > line_chars()
    short = "Type your answer" if mode == "input" else "Pick an answer"
    env = dict(os.environ, CT_MODE=mode, CT_MENU_WIDTH=str(WIDTH), CT_CARD=CARD,
               CT_TEXT=text if long or mode == "input" else "",
               CT_PROMPT=short if long or mode == "input" else text,
               CT_MULTI="1" if multiple else "0",
               CT_INITIAL=initial or "",
               CT_START="hidden" if start_hidden() else "shown",
               CT_RUN=str(RUN),
               CT_CONTEXT=CONTEXT[0],
               CT_CONTEXT_FULL=CONTEXT[1] if CONTEXT[1] != CONTEXT[0] else "",
               CT_TERM_ADDR=my_window()[0] or "",
               CT_TERM_TITLE=my_window()[1],
               CT_ROWS=json.dumps([{"icon": icon, "label": label, "detail": detail}
                                   for label, detail, icon in (rows or [])]))
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "out")
        env["CT_OUT"] = out
        # Every card is drawn by a ttfx effect on mains power (scripts/fx.py picks it;
        # the card runs ttfx over its own layout). Never stops a card from opening.
        try:
            import fx
            args = fx.card_args()
            if args:
                env["CT_FX_ARGS"] = json.dumps(args)
        except Exception:
            pass
        proc = None
        try:
            proc = subprocess.Popen(["quickshell", "-p", CARD], env=env, stdin=subprocess.DEVNULL,
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            CHILDREN.append(proc)
            proc.wait(timeout=CARD_WAIT)
            r = proc
        except subprocess.TimeoutExpired:
            proc.kill()
            return True, None
        except OSError:
            return False, None
        finally:
            if proc is not None:
                SHOWN_ONCE = True
                if proc in CHILDREN:
                    CHILDREN.remove(proc)
        if r.returncode < 0:  # stopped by a signal: same as closing it
            return True, None
        if r.returncode != 0:  # the window didn't load (e.g. Omarchy changed): use the menu
            return False, None
        try:
            with open(out) as f:
                result = f.read()
        except OSError:
            return True, None
        if result == TERMINAL_MARK:
            to_terminal()
        return True, result


# Icons in the menu's icon column (Nerd Font glyphs). Answers to a question are
# numbered instead.
ICONS = {
    OTHER: "\U000f030c",        # keyboard
    VOICE: "\U000f036c",        # microphone
    SAY_INSTEAD: "\U000f036c",
    TERMINAL: "\uf489",         # terminal
    BACK: "\U000f004d",         # arrow left
    SEND: "\U000f048a",         # send
    "Yes": "\U000f012c",        # check
    "Yes, and don't ask again": "\U000f0139",  # double check
    "No": "\U000f0156",         # cross
}


def menu(prompt, rows, multiple=False, effect=False):
    """rows: list of (label, subtext) or (label, subtext, icon).
    Returns chosen index, list of indexes, or None."""
    full = []
    for row in rows:
        label, sub = clean(row[0]), clean(row[1])
        full.append((label, sub, row[2] if len(row) > 2 else ICONS.get(row[0], "›")))
    shown, result = own_window("select", prompt, full, multiple, effect=effect)
    if shown:
        if result is None:
            return None
        try:
            value = json.loads(result)
        except ValueError:
            return None
        if multiple:
            return [i for i in value if isinstance(i, int) and 0 <= i < len(full)] if isinstance(value, list) else None
        return value if isinstance(value, int) and 0 <= value < len(full) else None
    # Fallback: the Omarchy menu. It reads a row as "<glyph>\t<label>\t<subtext>"
    # and returns it without the glyph: "<label>\t<subtext>".
    shown_rows = [f"{icon}\t{label}\t{sub}" if sub else f"{icon}\t{label}" for label, sub, icon in full]
    keys = [f"{label}\t{sub}" if sub else label for label, sub, icon in full]
    args = ["omarchy-menu-select", clean(prompt, 120), *shown_rows, "--", "--width", WIDTH]
    if multiple:
        args.append("--multiple")
    r = subprocess.run(args, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    if r.returncode != 0:
        return None
    out = r.stdout.rstrip("\n")
    if multiple:
        try:
            picked = json.loads(out)
        except ValueError:
            return None
        return [keys.index(p) for p in picked if p in keys]
    return keys.index(out) if out in keys else None


def type_answer(prompt, initial=""):
    """A text box with a visible cursor (the Omarchy menu hides its caret),
    falling back to omarchy-menu-input. `initial` fills the box (to edit an
    earlier answer). Returns the text or None."""
    shown, result = own_window("input", prompt, initial=initial)
    if shown:
        return (result or "").strip() or None
    r = subprocess.run(["omarchy-menu-input", clean(prompt, 120), "--width", WIDTH],
                       capture_output=True, text=True, stdin=subprocess.DEVNULL)
    text = r.stdout.strip()
    return text if r.returncode == 0 and text else None


def superwhisper_ok():
    return bool(shutil.which("superwhisper") and shutil.which("pw-record"))


def speak_answer(prompt):
    """Record from the mic, transcribe with Superwhisper (no pasting), confirm. Returns text or None."""
    while True:
        with tempfile.TemporaryDirectory() as tmp:
            wav = os.path.join(tmp, "answer.wav")
            rec = subprocess.Popen(["pw-record", "--rate", "16000", "--channels", "1", wav],
                                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                   stderr=subprocess.DEVNULL)
            CHILDREN.append(rec)
            done = menu(f"Listening… {prompt}", [("Done talking", "Tap when you've finished"),
                                                  ("Cancel", "")])
            rec.send_signal(signal.SIGINT)  # SIGINT lets pw-record finish the WAV header
            try:
                rec.wait(timeout=5)
            except subprocess.TimeoutExpired:
                rec.kill()
            CHILDREN.remove(rec)
            if done != 0:
                return None
            text = transcribe(wav)
        if not text:
            again = menu("Didn't catch that", [("Try again", ""), ("Cancel", "")])
            if again == 0:
                continue
            return None
        choice = menu(f"You said: {text}", [("Send it", clean(text)), ("Edit it", "Fix it by typing", ICONS[OTHER]),
                                            ("Try again", ""), ("Cancel", "")])
        if choice == 0:
            return text
        if choice == 1:
            edited = type_answer(prompt, initial=text)
            if edited is not None:
                return edited
            continue  # Back from the box: record again
        if choice != 2:
            return None


def transcribe(wav):
    r = subprocess.run(["superwhisper", "transcribe", wav], capture_output=True, text=True,
                       stdin=subprocess.DEVNULL, timeout=60)
    try:
        sid = json.loads(r.stdout).get("session_id")
    except ValueError:
        return None
    if sid is None:
        return None
    deadline = time.time() + 90
    while time.time() < deadline:
        r = subprocess.run(["superwhisper", "read"], capture_output=True, text=True,
                           stdin=subprocess.DEVNULL, timeout=10)
        try:
            last = json.loads(r.stdout) or {}
        except ValueError:
            last = {}
        if last.get("session_id") == sid and ("text" in last or last.get("error")):
            return (last.get("text") or "").strip() or None
        time.sleep(0.3)
    return None


def emit(obj):
    print(json.dumps(obj))
    sys.exit(0)


def ask_one(q, can_go_back, previous=None):
    """Ask one question. Returns ("answer", text), ("back", None), or falls back
    to the terminal. Cancelling the text box or the voice answer shows the
    question again instead of giving up. `previous` is the answer given before
    (from the review): if it was typed or spoken, "Edit my answer" opens the
    text box with it filled in."""
    text = q.get("question", "")
    opts = q.get("options") or []
    multi = bool(q.get("multiSelect"))
    n = len(opts)
    labels_all = [o.get("label", "") for o in opts]
    own = ""  # the typed or spoken part of the previous answer
    if previous:
        if multi:
            own = ", ".join(p for p in str(previous).split(", ") if p not in labels_all)
        elif previous not in labels_all:
            own = str(previous)
    extras = [OTHER] + ([VOICE] if superwhisper_ok() else []) + ([BACK] if can_go_back else []) + [TERMINAL]
    k = {e: n + j for j, e in enumerate(extras)}
    rows = [(o.get("label", ""), o.get("description", ""), str(i + 1)) for i, o in enumerate(opts)]
    rows += [(EDIT, clean(own), ICONS[OTHER]) if e == OTHER and own else (e, "") for e in extras]
    first = True  # the ttfx intro plays on the first showing only
    while True:
        effect, first = first, False
        if multi:
            picked = menu(text, rows, multiple=True, effect=effect)
            if not picked or k[TERMINAL] in picked:
                fallback()
            if BACK in k and k[BACK] in picked:
                return "back", None
            labels = [opts[i]["label"] for i in picked if i < n]
            if k[OTHER] in picked:
                typed = type_answer(text, initial=own)
                if typed is None:
                    continue
                labels.append(typed)
            if VOICE in k and k[VOICE] in picked:
                said = speak_answer(text)
                if said is None:
                    continue
                labels.append(said)
            return "answer", ", ".join(labels)
        i = menu(text, rows, effect=effect)
        if i is None or i == k[TERMINAL]:
            fallback()
        if BACK in k and i == k[BACK]:
            return "back", None
        if i == k[OTHER]:
            typed = type_answer(text, initial=own)
            if typed is not None:
                return "answer", typed
        elif VOICE in k and i == k[VOICE]:
            said = speak_answer(text)
            if said is not None:
                return "answer", said
        else:
            return "answer", opts[i]["label"]


def ask(data):
    tool_input = data.get("tool_input") or {}
    questions = tool_input.get("questions") or []
    got = [None] * len(questions)
    try:
        set_context(last_reply(data, tries=2))
    except Exception:
        pass  # no reply part: the card shows the question only
    i = 0
    while True:
        while i < len(questions):  # in order; Back goes to the previous question
            kind, value = ask_one(questions[i], can_go_back=i > 0, previous=got[i])
            if kind == "back":
                i -= 1
                continue
            got[i] = value
            i += 1
        if not questions:
            break
        # Review: send, tap an answer to change it, or go back to the last question.
        rows = [(SEND, "Send these to Claude")]
        rows += [(got[j], clean(q.get("question", ""), 90), str(j + 1)) for j, q in enumerate(questions)]
        rows += [(BACK, ""), (TERMINAL, "")]
        pick = menu("Check your answers", rows)
        if pick is None or pick == len(rows) - 1:
            fallback()
        if pick == 0:
            break
        if pick == len(rows) - 2:  # Back: the last question again, and Back works from there
            i = len(questions) - 1
            continue
        j = pick - 1
        kind, value = ask_one(questions[j], can_go_back=False, previous=got[j])
        if kind == "answer":
            got[j] = value
    answers = {q.get("question", ""): got[j] for j, q in enumerate(questions)}
    updated = dict(tool_input)
    updated["answers"] = answers
    emit({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "allow",
        "updatedInput": updated,
    }})


def describe(tool, ti):
    for key in ("command", "file_path", "url", "pattern", "path", "prompt", "description"):
        if ti.get(key):
            return str(ti[key])
    return json.dumps(ti)[:200] if ti else ""


def approve_plan(data):
    """ExitPlanMode: the plan, then go ahead, keep planning, or say what to change."""
    plan = (data.get("tool_input") or {}).get("plan") or ""
    plan = re.sub(r"[*_`#>]", "", plan).strip()
    change = "No, say what to change"
    rows = [("Yes, go ahead", "Leave plan mode and start", ICONS["Yes"]),
            ("No, keep planning", "", ICONS["No"]),
            (change, "Type it", ICONS[OTHER])]
    if superwhisper_ok():
        rows.append((SAY_INSTEAD, "Say it"))
    rows.append((TERMINAL, ""))
    while True:
        i = menu(f"Claude's plan: {plan}" if plan else "Start on Claude's plan?", rows, effect=True)
        if i is None or rows[i][0] == TERMINAL:
            fallback()
        label = rows[i][0]
        if label.startswith("Yes"):
            decision = {"behavior": "allow"}
        elif label == "No, keep planning":
            decision = {"behavior": "deny", "message": "The user wants to keep planning (touch card)."}
        else:
            said = type_answer("What should change in the plan?") if label == change else speak_answer("What should change in the plan?")
            if not said:
                continue
            decision = {"behavior": "deny", "message": f"The user wants changes to the plan: {said}"}
        emit({"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": decision}})


def permit(data):
    tool = data.get("tool_name", "tool")
    ti = data.get("tool_input") or {}
    if tool == "ExitPlanMode":
        approve_plan(data)
    suggestions = data.get("permission_suggestions") or []
    rows = [("Yes", "Allow this once")]
    if suggestions:
        rows.append(("Yes, and don't ask again", "Same as the terminal's second option"))
    rows.append(("No", "Deny and tell Claude"))
    if superwhisper_ok():
        rows.append((SAY_INSTEAD, "Deny, and tell Claude by voice"))
    rows.append((TERMINAL, ""))
    prompt = f"Allow {tool}? {describe(tool, ti)}"
    i = menu(prompt, rows, effect=True)
    if i is None:
        fallback()
    label = rows[i][0]
    if label == TERMINAL:
        fallback()
    if label == SAY_INSTEAD:
        said = speak_answer(prompt)
        if said is None:
            fallback()
        decision = {"behavior": "deny", "message": f"The user denied this and said: {said}"}
    elif label == "No":
        decision = {"behavior": "deny", "message": "The user denied this from the touch menu."}
    else:
        decision = {"behavior": "allow"}
        if label.startswith("Yes, and"):
            decision["updatedPermissions"] = suggestions
    emit({"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": decision}})


# ---- A question Claude asked in plain text (Stop hook) ----

YES_NO = re.compile(r"^(want|should|shall|do|does|did|can|could|would|will|is|are|was|were|have|has|ok|okay|ready|sound|good)\b", re.I)


def last_reply(data, tries=6):
    """The text of Claude's last reply: from the hook input if Claude Code gives it,
    else from the end of the transcript (the text after the last tool result)."""
    text = data.get("last_assistant_message")
    if isinstance(text, str) and text.strip():
        return text
    path = data.get("transcript_path")
    if not path:
        return ""
    for attempt in range(tries):  # the transcript can lag the hook by a moment
        try:
            with open(path, "rb") as f:
                f.seek(0, 2)
                f.seek(max(0, f.tell() - 400000))
                lines = f.read().decode("utf-8", "replace").splitlines()
        except OSError:
            return ""
        parts, seen_text = [], False
        for line in reversed(lines):
            try:
                o = json.loads(line)
            except ValueError:
                continue
            if o.get("isSidechain") or o.get("type") not in ("assistant", "user"):
                continue
            content = (o.get("message") or {}).get("content")
            if o["type"] == "user":
                break
            if isinstance(content, list):
                got = [c.get("text", "") for c in content if c.get("type") == "text"]
                if got:
                    seen_text = True
                    parts[:0] = got
        if seen_text:
            return "\n\n".join(parts)
        time.sleep(0.25)
    return ""


def plain(text):
    """Reply text without Markdown marks and code blocks, for the card."""
    text = re.sub(r"```.*?```", "[code]", text or "", flags=re.S)
    text = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", text)   # [label](link) -> label
    text = re.sub(r"[*_`]", "", text)
    text = re.sub(r"^([ \t]*)[-+*]\s+", r"\1• ", text, flags=re.M)  # keep the indent of sub-items
    text = re.sub(r"^\s*#+\s*", "", text, flags=re.M)
    return re.sub(r"\n{3,}", "\n\n", text).strip()


def summary(text):
    """A short form of a long reply: each heading, and the first sentence of each
    paragraph and list item, until CONTEXT_SHORT characters."""
    out, size = [], 0
    for line in text.splitlines():
        indent = "  " * min(2, (len(line) - len(line.lstrip())) // 2)
        line = line.strip()
        if not line or line == "[code]" or line.startswith("|"):
            continue
        cut = indent + re.split(r"(?<=[.!?])\s+(?=[A-Z0-9•])", line, maxsplit=1)[0]
        if size + len(cut) > CONTEXT_SHORT:
            out.append("…")
            break
        out.append(cut)
        size += len(cut)
    return "\n".join(out)


def set_context(text):
    """Set CONTEXT from the reply text before the question."""
    global CONTEXT
    full = plain(text)
    if len(full) > CONTEXT_FULL:
        full = full[:CONTEXT_FULL - 1].rstrip() + "…"
    CONTEXT = (full if len(full) <= CONTEXT_SHORT else summary(full), full) if full else ("", "")


def before_question(text):
    """The reply without the paragraphs that asked() takes as the question."""
    text = re.sub(r"```.*?```", "[code]", text or "", flags=re.S).strip()
    paras = [p for p in re.split(r"\n\s*\n", text) if p.strip()]
    if paras and len(re.sub(r"[*_`#>]", "", paras[-1]).strip()) < 60 and len(paras) > 1:
        paras = paras[:-1]  # asked() also shows this paragraph
    return "\n\n".join(paras[:-1])


def asked(text):
    """The question at the end of a reply, or None. Looks at the last paragraph
    (code blocks and trailing blank lines aside)."""
    text = re.sub(r"```.*?```", "", text or "", flags=re.S).strip()
    if not text:
        return None
    paras = [p.strip() for p in re.split(r"\n\s*\n", text) if p.strip()]
    last = paras[-1]
    if "?" not in last:
        return None
    last = re.sub(r"[*_`#>]", "", last).strip()
    if len(last) < 60 and len(paras) > 1:  # "Want me to commit it?" reads better with its reason
        last = re.sub(r"[*_`#>]", "", paras[-2]).strip() + "\n" + last
    return last


# 2026-12-11, Claude Code session, asked by kingof9x: a question such as "Do you want
# me to add the rule to CLAUDE.md, or make an output style?" showed as Yes and No.
# These lines find the choices in an "A, or B?" question and show them as buttons.
LEAD = re.compile(
    r"^(?:(?:do|would|should|shall|can|could|will)\s+(?:you\s+)?(?:want|like|prefer)\s+(?:me\s+)?(?:to\s+)?"
    r"|(?:want|like|prefer)\s+(?:me\s+)?to\s+"
    r"|(?:should|shall|do|can|could|will)\s+(?:I|we)\s+"
    r"|(?:is|are)\s+(?:it|this|that|they)\s+"
    r"|(?:do|would)\s+you\s+(?:want|like|prefer)\s+"
    r"|which\s+(?:one|do\s+you\s+want)\s*[:,-]?\s*)", re.I)
NOT_CHOICE = re.compile(r"^(?:not|no|so|more|less|else|other|later|neither)\b", re.I)


def choices(sentence):
    """The choices in an "A, or B?" or "A, B or C?" question, or [] for none."""
    s = re.sub(r"[*_`]", "", sentence).strip().rstrip("?").strip()
    m = re.match(r"(.+?),?\s+or\s+(.+)$", s, re.I | re.S)
    if not m or NOT_CHOICE.match(m.group(2)):
        return []
    head = LEAD.sub("", m.group(1).strip(), count=1)
    head = re.sub(r"^[^:]*:\s*", "", head)  # "Which theme: dark, light or both?"
    last = LEAD.sub("", m.group(2).strip(), count=1)
    items = re.split(r",\s+", head)
    if len(items) == 1 or any(len(i.split()) > 5 for i in items):
        items = [head]  # one long choice that has a comma in it
    parts = items + [last]
    if len(parts) > 6 or any(not p or len(p.split()) > 14 for p in parts):
        return []
    return [p[0].upper() + p[1:] for p in parts]


def headless():
    """True for scripted runs (claude -p, the Agent SDK): nobody is at a terminal
    to be asked, and a card would stall the script."""
    if os.environ.get("CLAUDE_CODE_ENTRYPOINT", "cli") not in ("cli", ""):
        return True
    pid = os.getppid()
    for _ in range(6):
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                argv = [a.decode("utf-8", "replace") for a in f.read().split(b"\0") if a]
            with open(f"/proc/{pid}/stat") as f:
                ppid = int(f.read().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            return False
        if argv and os.path.basename(argv[0]) == "claude":
            return any(a in ("-p", "--print") or a.startswith("--print=") for a in argv[1:])
        pid = ppid
    return False


def reply(data):
    if os.environ.get("CLAUDE_TOUCH_REPLY", "1") == "0":
        sys.exit(0)
    text = last_reply(data)
    q = asked(text)
    if not q:
        sys.exit(0)
    set_context(before_question(text))
    sentence = re.split(r"(?<=[.!:])\s+", q.splitlines()[-1].strip())[-1]
    rows = [(c, "") for c in choices(sentence)]
    if not rows and YES_NO.match(sentence):
        rows += [("Yes", ""), ("No", "")]
    rows += [(OTHER, "")] + ([(VOICE, "")] if superwhisper_ok() else []) + [(TERMINAL, "")]
    while True:
        i = menu(q, rows, effect=True)
        if i is None or rows[i][0] == TERMINAL:
            sys.exit(0)  # the question stays in the terminal
        label = rows[i][0]
        if label == OTHER:
            answer = type_answer(q)
        elif label == VOICE:
            answer = speak_answer(q)
        else:
            answer = label
        if answer:
            break
    emit({"decision": "block",
          "reason": f"The user answered your question from the touch card: {answer}"})


# ---- An MCP server asks for something (Elicitation hook) ----

def elicit_field(name, p, required):
    """Ask for one form field. Returns (True, value), (True, None) to leave it out,
    or (False, None) when you closed the card."""
    title = p.get("title") or name
    prompt = f"{title}: {p['description']}" if p.get("description") else title
    skip = [] if required else [("Leave it empty", "")]
    kind = p.get("type")
    choices = p.get("enum") or [o.get("const") for o in p.get("oneOf") or [] if "const" in o]
    names = p.get("enumNames") or [o.get("title") for o in p.get("oneOf") or [] if "const" in o]
    items = p.get("items") or {}
    if kind == "array" and (items.get("enum") or items.get("anyOf")):
        choices = items.get("enum") or [o.get("const") for o in items.get("anyOf") or []]
        labels = [o.get("title") or str(o.get("const")) for o in items.get("anyOf") or []] or [str(c) for c in choices]
        picked = menu(prompt, [(l, "", str(i + 1)) for i, l in enumerate(labels)], multiple=True)
        return (False, None) if picked is None else (True, [choices[i] for i in picked])
    if choices:
        labels = [str(n or c) for n, c in zip(names + [None] * len(choices), choices)]
        rows = [(l, "", str(i + 1)) for i, l in enumerate(labels)] + skip
        i = menu(prompt, rows)
        if i is None:
            return False, None
        return (True, None) if i >= len(choices) else (True, choices[i])
    if kind == "boolean":
        i = menu(prompt, [("Yes", ""), ("No", "")] + skip)
        if i is None:
            return False, None
        return True, [True, False, None][i]
    while True:
        typed = type_answer(prompt, initial=str(p.get("default", "")))
        if typed is None:
            if required:
                return False, None
            return True, None
        if kind in ("number", "integer"):
            try:
                return True, int(typed) if kind == "integer" else float(typed)
            except ValueError:
                prompt = f"{title} (a number, please)"
                continue
        return True, typed


def elicit(data):
    server = data.get("mcp_server_name") or "An MCP server"
    message = data.get("message") or "wants your input"
    head = f"{server}: {message}"
    out = lambda action, content=None: emit({"hookSpecificOutput": dict(
        {"hookEventName": "Elicitation", "action": action}, **({"content": content} if content is not None else {}))})
    if data.get("mode") == "url" or data.get("url"):
        url = data.get("url", "")
        i = menu(head, [("Open the link", clean(url, 120), "\U000f0337"), ("Decline", "", ICONS["No"]),
                        (TERMINAL, "")], effect=True)
        if i is None or i == 2:
            fallback()
        if i == 1:
            out("decline")
        subprocess.Popen(["xdg-open", url], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
        out("accept")
    schema = data.get("requested_schema") or {}
    props = schema.get("properties") or {}
    required = set(schema.get("required") or [])
    i = menu(head, [("Answer it here", f"{len(props)} question{'s' if len(props) != 1 else ''}" if props else "",
                     ICONS["Yes"]),
                    ("Decline", "", ICONS["No"]), (TERMINAL, "")], effect=True)
    if i is None or i == 2:
        fallback()
    if i == 1:
        out("decline")
    content = {}
    for name, p in props.items():
        ok, value = elicit_field(name, p or {}, name in required)
        if not ok:
            fallback()
        if value is not None:
            content[name] = value
    out("accept", content)


TURN = None  # kept open: the lock lasts until this process exits


def take_turn():
    """Wait until no other Claude session has a touch menu open, so a new question
    never replaces the one you're answering. When it closes, a waiting session
    goes next (not strictly in arrival order).
    Used only when Clawd isn't on the bar to keep a line. Gives up (terminal
    prompt) shortly before the hook's timeout."""
    global TURN
    import fcntl
    folder = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "claude-terminal-touch")
    try:
        os.makedirs(folder, exist_ok=True)
        TURN = open(os.path.join(folder, "menu.lock"), "w")
    except OSError:
        return True  # can't queue: behave as before
    wait = float(os.environ.get("CLAUDE_TOUCH_QUEUE_WAIT", str(CARD_WAIT)))
    deadline = time.time() + wait
    while True:
        try:
            fcntl.flock(TURN, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return True
        except BlockingIOError:
            if time.time() >= deadline:
                return False
            time.sleep(0.2)
        except OSError:
            return True


OMARCHY_PLUGIN = "kingof9x.claude-touch"


def omarchy_switch_on():
    """The Omarchy plugin "Claude Terminal Touch" (kingof9x.claude-touch) is the on/off
    switch. Installed but not enabled in shell.json: off, and Claude asks in the
    terminal as it would without this plugin. Not installed, or no Omarchy shell
    config: on, as before. (2026-12-11, a Claude Code session, requested by kingof9x:
    claude-terminal-touch must be listed as a plugin and be quick to turn off.)"""
    config = os.path.expanduser("~/.config/omarchy")
    if not os.path.isdir(os.path.join(config, "plugins", OMARCHY_PLUGIN)):
        return True
    try:
        with open(os.path.join(config, "shell.json")) as f:
            plugins = json.load(f).get("plugins") or []
    except (OSError, ValueError, AttributeError):
        return True
    return any(isinstance(p, dict) and p.get("id") == OMARCHY_PLUGIN for p in plugins)


def main():
    signal.signal(signal.SIGTERM, stopped)
    signal.signal(signal.SIGHUP, stopped)
    try:
        data = json.load(sys.stdin)
    except ValueError:
        sys.exit(0)
    if os.environ.get("CLAUDE_TOUCH", "1") == "0" or not omarchy_switch_on():
        sys.exit(0)
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or not shutil.which("omarchy-menu-select"):
        fallback()
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    global DATA, MODE
    DATA = data
    MODE = mode
    if mode == "permit" and data.get("tool_name") == "AskUserQuestion":
        # Showing a question is harmless, and the question itself comes up in
        # its own menu ("ask"): never put an approval for it in front of you.
        emit({"hookSpecificOutput": {"hookEventName": "PermissionRequest",
                                     "decision": {"behavior": "allow"}}})
    # With Clawd on the bar, questions wait in his line (start_hidden); without him,
    # sessions take turns on a lock, as before.
    if mode == "reply" and (os.environ.get("CLAUDE_TOUCH_REPLY", "1") == "0" or headless()
                            or not asked(last_reply(data))):
        sys.exit(0)  # no question: nothing to show, and never wait in line for nothing
    if not clawd_here() and not take_turn():
        fallback()
    try:
        if mode == "ask":
            ask(data)
        elif mode == "permit":
            permit(data)
        elif mode == "reply":
            reply(data)
        elif mode == "elicit":
            elicit(data)
    finally:
        done_with_line()


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception:
        sys.exit(0)  # never break Claude: fall back to the terminal prompt
