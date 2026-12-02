# Upgrade test run {{RELEASE}}: area `{{AREA}}`

You run these agent flows of the upgrade test plan on one pair of iOS simulators and record a result for each: {{FLOW_IDS}}.

Your pair is in the message that gave you this brief: an **upgrade simulator** (the upgrade build) and a **main simulator** (production's code). Use only those two; other subagents drive the other pairs. Both are booted, in the run's language, with the right app installed. The `RUN_DIR` is in the message too: prefix every script call with it (`RUN_DIR=<dir> {{SCRIPTS}}/<script> ...`).

How to judge is in `{{REPO}}/firefox-ios/EcosiaUpgrade/test-plan/AGENT.md` §4: read §3 and §4 before you start. The rest of this brief is how to drive the simulators cheaply.

## Driving: text first, images when they decide

The previous manual runs spent about 12 simulator actions per flow, most of them screenshots. Spend images only where a result depends on what something looks like (an icon, a layout, a difference from main).

- **Read the screen as text:** `screen.sh <udid>` prints every label with its tap point; `screen.sh <udid> --find "Einstellungen"` prints `x y` of the first match; `--wait "<text>" [s]` polls until it appears (a page load, a sheet). Then tap with the simulator tool (`mcp__Claude_Code_iOS_Simulator__control`, `action: tap`, `device: <udid>`). Text recognition reads labels, not icons; search for a distinctive part of a label.
- **Look at the screen:** `peek.sh <udid>` saves a screenshot scaled to device points and prints its path; Read it. Pixel coordinates in it are tap coordinates. Use it instead of the tool's `screenshot` action (a quarter of the size).
- **Evidence:** `evidence.sh <udid> <flow id> upgrade|main [<step>]` saves `<flow id>[-<step>]-<build>.png` for the run sheet and prints a points-scaled copy to Read, so an evidence screenshot is also your look at the screen. Take one per state the Expect line names, on each build it compares.
- **Open a URL:** `open-url.sh <udid> <url>` (a new tab, through `ecosia://open-url`; never type a URL). It prints `tap <x> <y>` when iOS asks "In „Ecosia“ öffnen?" (first time per install): tap there.
- **Type:** the tool's `text` action sends US key codes to a German keyboard: y and z swap, `-` becomes `ß`, `@` becomes `"`, `/` becomes `-`. Use `text` only for letters other than y/z, digits and spaces. For anything else, `keys.py "<text>"` prints the key taps (focus the field first; the keyboard must show letters); tap them in order, then check with `screen.sh --find`.
- **Setups:** `fresh install` → `fresh-install.sh <udid> upgrade|main` (uninstall, install, launch). `update from main` → `update-from-main.sh <upgrade udid> main`, create the flow's state, then `update-from-main.sh <upgrade udid> upgrade`; for the comparison, `fresh-install.sh <main udid> main` and create the same state there. `existing` → the installed app as it is. `compare with main` → do the steps on both simulators. Every flow runs in the run's language, whatever locale its setup lists.
- **Onboarding** follows every fresh install ("Willkommen bei Ecosia"): get through it with `screen.sh --find` on its buttons ("Vielleicht später" skips sign-in), unless the flow is about it. Finish it before `open-url.sh`: a URL opened during onboarding loads behind it.
- **Home screen:** swipe up from the bottom edge (start within 4 pt of it); the HOME button does nothing.
- **Taps during a sheet's dismissal are lost.** After closing a sheet, `screen.sh --wait` for the next screen before tapping.
- **Counters load late:** take seed and impact counters again after a minute before calling them different.

Run the upgrade simulator and the main simulator side by side: do a step on one, then the same step on the other. Don't repeat a flow's setup if the previous flow left both apps in the state it needs.

## Record

After each flow, before the next:

```bash
RUN_DIR=<dir> {{SCRIPTS}}/record.py <flow id> pass|fail|blocked "<one-line note>" <evidence file> ...
```

The note says what you saw, in the style of the run files in `runs/{{RELEASE}}/`: what was checked, what matched or differed, which build looks right. A difference listed below as an intended change is a pass that names the change. Wrong on both builds is a fail with "also on main". Can't run it (crash, missing account, network) is blocked with the reason. Things you notice outside the flow's Expect go in the note as "Also seen: …", not judged.

Don't edit files in the repository, don't file tickets, don't install other builds, don't erase or delete simulators. When every flow is recorded, reply in at most five lines: each flow id and its result, anything that blocked you, and how many simulator tool calls and images (peek, evidence) you used.

## Intended changes ({{RELEASE}} target)

{{INTENDED}}

## Flows

{{FLOWS}}
