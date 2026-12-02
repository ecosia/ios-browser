#!/usr/bin/env python3
"""Prints the taps that type a text on the simulator's on-screen German keyboard.

Usage: keys.py <text> [--device "iPhone 13 mini"] [--locale de]
Output: one tap per line, "<x> <y>  <key>", in device points. Tap them in order with the simulator
tool, then check the field with screen.sh.

Why: the simulator tool's `text` action sends US key codes, which the German layout maps to other
characters. Measured on 2026-12-02 (iPhone 13 mini, iOS 26.5): "zy Ab-1@x.de_" arrived as
"yz Abß1\"x.de?". `text` is safe for letters other than y and z, digits and spaces; use this for
anything else.

Before the first tap: focus the field, make sure the keyboard shows letters (not 123), and that no
keyboard tip covers it (sims.sh turns the swipe-typing tip and auto-capitalisation off).
Supported: a-z, äöü, A-Z, ÄÖÜ, digits, space, and - / : ; ( ) € & @ . , ? !
"""
import argparse
import sys

# iPhone 13 mini (375 x 812 pt), German QWERTZ, portrait, measured from screenshots on 2026-12-02.
LETTER_X = [20, 53, 87, 120, 154, 188, 221, 254, 288, 321, 355]
NUMBER_X = [22, 58, 95, 132, 169, 206, 242, 279, 316, 353]
ROW_Y = [542, 598, 655, 711]
LAYOUTS = {
    ("iPhone 13 mini", "de"): {
        "letters": {
            **{c: (LETTER_X[i], ROW_Y[0]) for i, c in enumerate("qwertzuiopü")},
            **{c: (LETTER_X[i], ROW_Y[1]) for i, c in enumerate("asdfghjklöä")},
            **{c: (LETTER_X[i + 2], ROW_Y[2]) for i, c in enumerate("yxcvbnm")},
        },
        "numbers": {
            **{c: (NUMBER_X[i], ROW_Y[0]) for i, c in enumerate("1234567890")},
            **{c: (NUMBER_X[i], ROW_Y[1]) for i, c in enumerate("-/:;()€&@")},
            **{c: (x, ROW_Y[2]) for c, x in zip(".,?!", (84, 135, 188, 239))},
        },
        "shift": (27, ROW_Y[2]),
        "layer": (50, ROW_Y[3]),   # "123" on the letters layer, "ABC" on the numbers layer
        "space": (188, ROW_Y[3]),
    },
}


def taps(text, layout):
    out, layer = [], "letters"

    def switch(to):
        nonlocal layer
        if layer != to:
            out.append((*layout["layer"], "ABC" if to == "letters" else "123"))
            layer = to

    for ch in text:
        if ch == " ":
            # iOS may drop back to letters after a space typed on the numbers layer; switch first so
            # the layer is known.
            switch("letters")
            out.append((*layout["space"], "space"))
        elif ch.lower() in layout["letters"]:
            switch("letters")
            if ch != ch.lower():
                out.append((*layout["shift"], "shift"))
            out.append((*layout["letters"][ch.lower()], ch))
        elif ch in layout["numbers"]:
            switch("numbers")
            out.append((*layout["numbers"][ch], ch))
        else:
            sys.exit(f"no key for {ch!r} in this layout")
    switch("letters")  # leave the keyboard on letters, so the next call starts from a known layer
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("text")
    p.add_argument("--device", default="iPhone 13 mini")
    p.add_argument("--locale", default="de")
    a = p.parse_args()
    layout = LAYOUTS.get((a.device, a.locale))
    if not layout:
        sys.exit(f"no keyboard layout for {a.device} / {a.locale}: measure one with screen.sh and add it")
    for x, y, key in taps(a.text, layout):
        print(f"{x} {y}  {key}")


if __name__ == "__main__":
    main()
