# nwg-displays Split/Whole Toggle — Design

## Problem

`DP-3` (Samsung Odyssey G95C, 49" ultrawide) can run at `2560x1440` (the user's gaming profile, a normal single monitor) or `5120x1440` (full native width, at which point the separately-built `HyprSplitMon` Hyprland plugin — see `~/HyprSplitMon` — treats it as two independently-switchable halves). Switching between these two states today means going into `nwg-displays`' full monitor editor, finding DP-3, changing its resolution, and clicking Apply — more friction than a state the user expects to flip often.

## Goal

A single, dedicated control in `nwg-displays` that flips `DP-3` between its two known resolutions in one click/toggle, using `nwg-displays`' own existing config-writing pipeline so the result is identical to using the normal editor (persists to `monitors.conf`, takes effect immediately) — without requiring the user to open/navigate the monitor editor at all.

## Approach

Fork `nwg-piotr/nwg-displays` (MIT-licensed, forked to `marvinhfn/nwg-displays`) rather than building a new monitor-configuration app. `nwg-displays` already has the drag-and-drop editor, profile system, and — critically — a `SettingsApplier` class (`nwg_displays/settings_applier/settings_applier.py`) that already knows how to write a per-monitor configuration to `monitors.conf` and make it live for Hyprland (and niri/sway/mango). The toggle button is a thin new entry point into that existing pipeline, not a reimplementation of it.

- **UI:** one new button in the main window's toolbar, labeled with DP-3's current state (e.g. "DP-3: Geteilt" / "DP-3: Ganz"), derived live from DP-3's currently-configured width (`5120` → "Geteilt" is active, `2560` → "Ganz" is active) — not a separately-persisted flag, so it can never drift out of sync with the real configuration.
- **Action:** clicking it takes DP-3's current full configuration, overrides only `physical_width`/`physical_height`/`refresh` to the target mode's values (`2560x1440@240` ↔ `5120x1440@239.76`), leaves `x`/`y`/`scale`/transform exactly as they are (both modes sit at the same `x=1920, y=1440` — `5120` wide places DP-3's right edge exactly under where `DP-1`+`DP-2` already end, so no other monitor needs to move), and runs it through `SettingsApplier`'s existing apply path — the same code path the normal "Anwenden" button uses, just invoked directly with the one changed value instead of requiring the user to open the editor and change it by hand.
- **No direct coupling to `HyprSplitMon`:** the button only ever changes DP-3's resolution. `HyprSplitMon`'s own `monitor.layoutChanged` listener (already built, see `~/HyprSplitMon`'s Task 4) detects the resulting resolution change and engages/disengages its split behavior automatically. The button deliberately does not call `HyprSplitMon`'s `splitmon:toggle` dispatcher — that dispatcher is a separate, independent debug kill-switch (forces split off even at `5120x1440`), not the primary control path, and giving this button two different ways to affect the same outcome would create a race between them for no benefit.

## Error Handling

- If `HyprSplitMon` isn't currently loaded when the button is used, the result is simply a normal resolution change with no splitting — not an error state, just inactive until the plugin loads.
- If `DP-3` isn't connected/detected at all when the button would be shown, hide or disable it rather than acting on a monitor that doesn't exist.

## Testing

No automated test exists for live Hyprland monitor behavior (same constraint as `HyprSplitMon` itself). Manual verification: click the toggle, confirm `monitors.conf` shows the new resolution, confirm `hyprctl monitors` reports it live, and (once `HyprSplitMon` Task 10 is complete) confirm the plugin's split behavior engages/disengages accordingly.

## Out of Scope

- Any other `nwg-displays` feature changes — this is additive only.
- A separate persisted "mode" setting — the toggle always derives its state from DP-3's live configured width, by design (see above).
- Calling `HyprSplitMon`'s dispatchers directly — resolution change alone is the full mechanism (see above).
