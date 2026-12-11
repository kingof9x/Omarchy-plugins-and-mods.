#!/usr/bin/env python3
"""Intro screen for the Hackers desktop: neon block banner + typed-out lines."""
import os, random, shutil, sys, time

FONT = {
    "A": ["  ██  ", " █  █ ", "██████", "█    █", "█    █"],
    "B": ["█████ ", "█    █", "█████ ", "█    █", "█████ "],
    "C": [" █████", "█     ", "█     ", "█     ", " █████"],
    "E": ["██████", "█     ", "████  ", "█     ", "██████"],
    "G": [" █████", "█     ", "█  ███", "█    █", " █████"],
    "H": ["█    █", "█    █", "██████", "█    █", "█    █"],
    "I": ["██████", "  ██  ", "  ██  ", "  ██  ", "██████"],
    "K": ["█   █ ", "█  █  ", "███   ", "█  █  ", "█   █ "],
    "L": ["█     ", "█     ", "█     ", "█     ", "██████"],
    "N": ["█    █", "██   █", "█ █  █", "█  █ █", "█   ██"],
    "O": [" ████ ", "█    █", "█    █", "█    █", " ████ "],
    "P": ["█████ ", "█    █", "█████ ", "█     ", "█     "],
    "S": [" █████", "█     ", " ████ ", "     █", "█████ "],
    "T": ["██████", "  ██  ", "  ██  ", "  ██  ", "  ██  "],
    " ": ["   ", "   ", "   ", "   ", "   "],
}

GRADIENT = [(255, 0, 255), (176, 38, 255), (0, 162, 255), (0, 255, 247), (57, 255, 20)]
RESET = "\033[0m"


def rgb(c):
    return f"\033[38;2;{c[0]};{c[1]};{c[2]}m"


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def grad(t):
    t = max(0.0, min(1.0, t)) * (len(GRADIENT) - 1)
    i = min(int(t), len(GRADIENT) - 2)
    return lerp(GRADIENT[i], GRADIENT[i + 1], t - i)


def render(word):
    return ["  ".join(FONT[ch][r] for ch in word) for r in range(5)]


def big(word, width):
    rows = render(word)
    w = len(rows[0])
    pad = " " * max(0, (width - w) // 2)
    for row in rows:
        out = pad
        for x, ch in enumerate(row):
            out += (rgb(grad(x / max(1, w - 1))) + ch) if ch != " " else " "
        print(out + RESET)


def typed(text, color, delay=0.012):
    sys.stdout.write(rgb(color))
    for ch in text:
        sys.stdout.write(ch)
        sys.stdout.flush()
        time.sleep(delay)
    print(RESET)


def main():
    fast = "--fast" in sys.argv
    d = 0 if fast else 0.012
    width = shutil.get_terminal_size((100, 30)).columns
    os.system("clear")
    print()
    words = ["HACK", "THE", "PLANET"] if width < 100 else ["HACK THE", "PLANET"]
    for w in words:
        big(w, width)
        print()
    green, cyan, magenta, yellow = (57, 255, 20), (0, 255, 247), (255, 0, 255), (255, 230, 0)
    user = os.environ.get("USER", "zerocool").upper()
    typed(f"  >> CONNECTED TO GIBSON SUPERCOMPUTER .... node {random.randint(1000, 9999)}", cyan, d)
    typed(f"  >> HANDLE ACCEPTED: {user}", green, d)
    typed("  >> SCANNING GARBAGE FILE .......................... [ OK ]", green, d)
    typed("  >> DA VINCI VIRUS STATUS .......................... [ CONTAINED ]", yellow, d)
    print()
    typed('  "Mess with the best, die like the rest."', magenta, d)
    print()


if __name__ == "__main__":
    main()
