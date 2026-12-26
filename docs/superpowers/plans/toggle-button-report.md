# Task 1 Report: DP-3 Split/Whole Toggle Button

**Status:** DONE

**Commit:** `19384cd` — "Add DP-3 split/whole toggle button to the main toolbar"

## What was done

Followed the plan at `docs/superpowers/plans/2026-12-25-split-toggle-button.md` step by step,
transcribing the code verbatim into `nwg_displays/main.py`.

### Step 1 — Line number re-verification

Ran the grep from the plan against the current file (current HEAD was `93259c7`, plan written
against `841ceec`). Line numbers had drifted slightly but all anchor *text* matched exactly:

| Anchor | Plan's line | Actual line |
|---|---|---|
| `display_buttons = []` | 128 | 128 (exact) |
| `def on_apply_button(widget, p_manager=None):` | 770 | 770 (exact) |
| `def on_output_toggled(check_btn, name):` | 792 | 792 (exact) |
| `def create_display_buttons():` | 814 | 807 |
| `form_wrapper_box = builder.get_object("wrapper-box")` | — | 1620 |
| `btn = Gtk.Button.new_with_label(voc["toggle"])` | 1678 | 1678 (exact) |

All edits were anchored on the surrounding code text (as the plan instructed), not the line
numbers, so the drift had no effect.

### Steps 2–5 — Code changes

Applied exactly as specified in the plan:
- Added `split_toggle_button = None` global declaration (next to `display_buttons = []`, `selected_output_button = None`, `profile_manager = None`).
- Added `find_display_button(name)` and `update_split_toggle_label()` module-level helpers directly above `create_display_buttons()`.
- Added `update_split_toggle_label()` call at the end of `create_display_buttons()`.
- Added `on_split_toggle_button(btn)` click handler directly above `on_output_toggled`.
- Added the button construction/packing block in `main()` directly after the existing sway-only toggle button block, gated on the `hypr` flag, calling `on_apply_button(None)` (the exact function the real "Apply" button calls) and reusing `SettingsApplier.apply_from_gui` unmodified.

Final diff (56 insertions, 0 deletions, single file): `nwg_displays/main.py`.

### Step 6 — Verification (manual, no test suite exists)

1. **Syntax check:** `python3 -c "import ast; ast.parse(open('nwg_displays/main.py').read())"` → passed, no `SyntaxError`.
2. **Import check:** `import nwg_displays.main as m` inside a `nix develop` shell (providing GTK/gi bindings) → imported cleanly; confirmed `find_display_button`, `update_split_toggle_label`, `on_split_toggle_button`, and `split_toggle_button` all exist as expected on the module.
3. **Live launch:** Ran `python3 -m nwg_displays.main` in the user's real Hyprland session (`WAYLAND_DISPLAY=wayland-1`, live `HYPRLAND_INSTANCE_SIGNATURE`). The process started, printed `Running on Hyprland` plus per-monitor debug data (pre-existing behavior, unrelated to this change), and stayed alive with no Python traceback.
4. **Visual confirmation:** Took a `grim` screenshot of output `DP-3` after locating the test instance's window by PID via `hyprctl clients -j`. The new toolbar row in the test instance reads:
   `Active: [x]HDMI-A-1 [x]DP-1 [x]DP-2 [x]DP-3   DP-3: Geteilt   Profile: None  New  Select  Save  [x]Profile-bound wallpaper`
   — the button is present, labeled **"DP-3: Geteilt"**, correctly matching DP-3's actual live state at the time (`5120x1440@239.76`, i.e. currently split). A second, pre-existing nwg-displays instance (the user's already-running installed 0.4.3 package, unmodified) was visible in the same screenshot for contrast and has no such button, confirming the new control is specific to this change.
5. **No live side effects:** The toggle button was **never clicked**. Before and after the test launch, `~/.config/hypr/monitors.conf` and `hyprctl monitors -j` output for all four monitors (`HDMI-A-1`, `DP-1`, `DP-2`, `DP-3`) were byte-identical. The test process was killed cleanly (`kill`) after the screenshot; `ps aux` and `hyprctl clients` afterward confirm no orphaned process or window remains, and only the user's normal pre-existing instance is still running, untouched.

### What was NOT exercised (acknowledged limitation)

Full interactive GTK click-testing (actually clicking the button and watching `hyprctl monitors`,
`monitors.conf`, and the "Keep these settings?" countdown/revert flow react, per the plan's Step 6
items 2–5) was **not** performed. Per the task's own instructions, driving real GTK clicks
headlessly on the user's live desktop wasn't attempted; this is a deliberate scope decision to
avoid any risk of touching the user's live monitor configuration or needing a revert, rather than
a verification gap I overlooked. Everything that doesn't require a click (syntax, import, startup,
visual rendering with the correct live-matching label, and non-interference with current state)
was verified directly and passed.

### Step 7 — Commit

```
git add nwg_displays/main.py
git commit -m "Add DP-3 split/whole toggle button to the main toolbar"
```
→ `19384cd`, clean working tree afterward (confirmed via `git status`).

## Files touched

- `/home/marvhae/nwg-displays/nwg_displays/main.py` (only file changed)

## Concerns

None blocking. The one open item is the acknowledged lack of interactive click-testing (see
above) — recommend the user does a single real click next time they're at the machine to confirm
the full apply/confirm/revert round-trip, though the code is a verbatim transcription of the
plan's reviewed design and reuses the existing, already-proven `on_apply_button` /
`SettingsApplier.apply_from_gui` pipeline rather than introducing new logic there.
