# DP-3 Split/Whole Toggle Button Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add one toolbar button to nwg-displays' main window that flips `DP-3` between `2560x1440@240` ("Ganz") and `5120x1440@239.76` ("Geteilt") in one click, through the app's existing Hyprland apply pipeline.

**Architecture:** A new button lives in the same `form_wrapper_box` container the existing sway-only toggle button already uses, built with plain GTK calls (no Glade editing). Its click handler mutates the one `DisplayButton` object named `DP-3` directly (the same in-memory objects every other control in this app already mutates), then calls the exact same `on_apply_button(None)` function the real "Apply" button calls — not an equivalent, the same function — so the result is indistinguishable from using the normal editor. The button's label always reflects `DP-3`'s current live width, refreshed both immediately on click and again whenever `create_display_buttons()` rebuilds the monitor list (which also covers the case where the user lets the apply-confirmation countdown expire and nwg-displays reverts).

**Tech Stack:** Python, GTK3 (`gi.repository.Gtk`), no new dependencies.

## Global Constraints

- Target modes (from spec, exact): "Geteilt" (split) = `5120x1440@239.76`; "Ganz" (whole) = `2560x1440@240`.
- Only `physical_width`/`physical_height`/`refresh` change on toggle — `x`/`y`/`scale`/`transform` and every other `DisplayButton` attribute are left exactly as they are.
- Must go through `SettingsApplier.apply_from_gui` via the existing `on_apply_button` function — not a reimplementation, not a narrower "apply one monitor" path (none exists in this codebase).
- Must not call `HyprSplitMon`'s `splitmon:toggle` dispatcher or any other `HyprSplitMon`-specific code — the button only ever changes `DP-3`'s resolution; `HyprSplitMon`'s own `monitor.layoutChanged` listener reacts to that on its own.
- Button only appears when running under Hyprland (`hypr` flag) and only when a monitor named exactly `DP-3` is present; hidden otherwise (per spec's error-handling section — "if DP-3 isn't connected/detected at all when the button would be shown, hide or disable it").
- No automated test suite exists anywhere in this repo (confirmed: no `tests/` directory, no `*_test.py`/`test_*.py` files) and this plan does not introduce one — this feature is GTK UI wired to live Hyprland side effects with no pure-logic surface worth isolating into a unit test. Verification is manual, matching the spec's own "Testing" section.
- New UI strings are hardcoded German literals ("Geteilt"/"Ganz"), not threaded through the `voc` i18n dict — this is a personal fork for one user who wants exactly these German labels, not an upstream contribution; adding `voc` entries across every locale file for a label only this fork uses would be solving a problem that doesn't exist here.

---

### Task 1: Add the DP-3 split/whole toggle button

**Files:**
- Modify: `nwg_displays/main.py`

**Interfaces:**
- Produces: `find_display_button(name)` — module-level helper, `(str) -> DisplayButton | None`, searches the global `display_buttons` list by `.name`.
- Produces: `update_split_toggle_label()` — module-level helper, `() -> None`, no-ops if the button doesn't exist or `DP-3` isn't found; otherwise sets the button's label from `DP-3`'s current `physical_width`.
- Produces: `on_split_toggle_button(btn)` — the click handler, `(Gtk.Button) -> None`.
- Consumes (pre-existing, unchanged): `display_buttons` (global `list[DisplayButton]`, main.py:128), `DisplayButton.physical_width`/`.physical_height`/`.refresh`/`.rescale_transform()` (main.py:448+), `on_apply_button(widget, p_manager=None)` (main.py:770), `create_display_buttons()` (main.py ~816), `hypr` (global bool, set in `main()` from the detected compositor), `form_wrapper_box` (global `Gtk.Box`, fetched via `builder.get_object("wrapper-box")` in `main()`).

- [ ] **Step 1: Re-verify the exact current line numbers before editing**

Run:
```bash
grep -n "^display_buttons = \[\]\|^def create_display_buttons\|^def on_apply_button\|^def on_toggle_button\|form_wrapper_box = builder\|btn = Gtk.Button.new_with_label(voc\[\"toggle\"\])" nwg_displays/main.py
```
Line numbers below are from the commit this plan was written against (`841ceec`); if any have drifted, use the actual current locations — the surrounding code shown here is the real anchor, not the line number.

- [ ] **Step 2: Add `find_display_button` and `update_split_toggle_label` helpers**

Add these two module-level functions directly above `def create_display_buttons():` (main.py, currently line 814):

```python
def find_display_button(name):
    for b in display_buttons:
        if b.name == name:
            return b
    return None


def update_split_toggle_label():
    if not split_toggle_button:
        return

    db = find_display_button("DP-3")
    if not db:
        split_toggle_button.set_visible(False)
        return

    split_toggle_button.set_visible(True)
    if round(db.physical_width) == 5120:
        split_toggle_button.set_label("DP-3: Geteilt")
    else:
        split_toggle_button.set_label("DP-3: Ganz")
```

The label reflects `DP-3`'s **current** state (not the action a click would take) — "DP-3: Geteilt" is shown while it's currently split (`5120` wide), "DP-3: Ganz" while it's currently whole (`2560` wide), matching the spec's own example strings read as current-state labels.

- [ ] **Step 3: Declare the `split_toggle_button` global and add `create_display_buttons()`'s relabel hook**

Find the global declarations near the top of the file (alongside `display_buttons = []` at line 128) and add:

```python
split_toggle_button = None
```

Find `create_display_buttons()` (currently starting at line 814) — its final lines currently read:

```python
    if display_buttons:
        display_buttons[0].select()
        update_form_from_widget(display_buttons[0])
```

Change them to:

```python
    if display_buttons:
        display_buttons[0].select()
        update_form_from_widget(display_buttons[0])

    update_split_toggle_label()
```

This is the step that makes the button's label self-correct after any path that rebuilds `display_buttons` from live state — including the one case that matters most here: `restore_old_settings`'s Hyprland branch (main.py, inside `elif os.getenv("HYPRLAND_INSTANCE_SIGNATURE"):`) writes the backed-up `monitors.conf` back to disk and then calls `GLib.timeout_add(2000, create_display_buttons)` — it does **not** touch the in-memory `DisplayButton` objects directly, so if the user lets the apply-confirmation countdown (`create_confirm_win`, main.py:1093) expire and nwg-displays reverts the change, the button's label would otherwise keep showing the no-longer-true state until something re-reads live config. Hooking into `create_display_buttons()` itself — the one function every revert/reload path already calls to refresh the UI from live state — means this plan doesn't need to scatter relabel calls across every compositor branch in `restore_old_settings`; it's covered for free, including the niri/mango/sway restore paths too (`update_split_toggle_label()` simply no-ops safely if `DP-3` doesn't exist on those systems).

- [ ] **Step 4: Add the click handler**

Add this function directly above `def on_output_toggled(check_btn, name):` (currently line 792, right after `on_apply_button`):

```python
def on_split_toggle_button(btn):
    db = find_display_button("DP-3")
    if not db:
        return

    if round(db.physical_width) == 5120:
        db.physical_width = 2560
        db.physical_height = 1440
        db.refresh = 240
    else:
        db.physical_width = 5120
        db.physical_height = 1440
        db.refresh = 239.76

    db.rescale_transform()
    on_apply_button(None)
    update_split_toggle_label()
```

`on_apply_button(None)` is the exact function `form_apply` (the real "Apply"/"Anwenden" button) calls — its `widget` parameter is never read in its body (main.py:770-784), so passing `None` is safe and this is not a reimplementation or an equivalent call, it is the identical code path, satisfying the spec's "runs it through SettingsApplier's existing apply path" requirement precisely. `update_split_toggle_label()` runs immediately after for instant visual feedback; `create_display_buttons()`'s hook (Step 3) corrects it again if a later revert changes reality.

- [ ] **Step 5: Construct the button and pack it into `form_wrapper_box`**

Find this existing block in `main()` (currently around line 1678-1683):

```python
    btn = Gtk.Button.new_with_label(voc["toggle"])
    if sway:
        btn.set_tooltip_text(voc["toggle-tooltip"])
        btn.connect("clicked", on_toggle_button)
        form_wrapper_box.pack_start(btn, False, False, 3)
    else:
        btn.destroy()
```

Add directly after it:

```python
    global split_toggle_button
    split_toggle_button = Gtk.Button.new_with_label("DP-3: Ganz")
    if hypr:
        split_toggle_button.set_tooltip_text("DP-3 zwischen geteilt und ganz umschalten")
        split_toggle_button.connect("clicked", on_split_toggle_button)
        form_wrapper_box.pack_start(split_toggle_button, False, False, 3)
        update_split_toggle_label()
    else:
        split_toggle_button.destroy()
        split_toggle_button = None
```

This must come after `create_display_buttons()` has already run once (confirm via Step 1's grep output that the existing `btn = Gtk.Button.new_with_label(voc["toggle"])` block — which this is inserted after — is itself already after the `create_display_buttons()` call in `main()`; it is, per the investigation this plan was built from). Setting `split_toggle_button` to `None` in the non-Hyprland branch means `update_split_toggle_label()`'s `if not split_toggle_button: return` guard (Step 2) makes every other code path's relabel calls safe no-ops on non-Hyprland compositors, consistent with this button being Hyprland-only per the Global Constraints.

- [ ] **Step 6: Manual verification**

There is no automated test for this (see Global Constraints). Verify live:

```bash
cd /home/marvhae/nwg-displays
python3 -m nwg_displays.main
```

1. Confirm a button labeled "DP-3: Ganz" or "DP-3: Geteilt" (matching `DP-3`'s actual current resolution — check with `hyprctl monitors -j | jq '.[] | select(.name=="DP-3") | .width'`) appears in the toolbar area alongside the "Active:" checkboxes.
2. Click it. Confirm:
   - `hyprctl monitors -j | jq '.[] | select(.name=="DP-3")'` shows the new resolution within ~1 second.
   - `cat ~/.config/hypr/monitors.conf` shows the updated `monitor=DP-3,...` line, with `x`/`y`/`scale` unchanged from before the click.
   - The button's label flips to match the new state immediately.
   - The normal "Keep these settings?" confirmation popup (`create_confirm_win`) appears, exactly as it does after using the regular editor + Apply button.
3. Let the confirmation countdown expire without clicking "keep" (or click "restore" explicitly). Confirm `DP-3` reverts to its prior resolution within ~2-3 seconds, and the toggle button's label updates to match the reverted state (this exercises the `create_display_buttons()` relabel hook from Step 3 — it is the only thing that corrects the label in the revert path).
4. Disconnect/mock `DP-3` not being present (or review code path manually if no second physical setup is available) and confirm the button hides rather than acting on a nonexistent monitor, per the Global Constraints' hide-when-absent requirement.
5. Confirm the other monitors (`DP-1`, `DP-2`, `HDMI-A-1`) are completely unaffected by the click — their lines in `monitors.conf` and their live `hyprctl monitors` output should be byte-identical before and after.

- [ ] **Step 7: Commit**

```bash
git add nwg_displays/main.py
git commit -m "Add DP-3 split/whole toggle button to the main toolbar"
```
