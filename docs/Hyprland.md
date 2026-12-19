# Hyprland settings

[Back to README](../README.md)

> [!WARNING]
> Requires **Hyprland 0.57.0 or later** (Lua config). Other versions are untested.

The Settings window has a **Hyprland Configurations** section for editing Hyprland options from a UI:

- **Monitors:** per-monitor position, mode, scale, color and more.
- **General options:** one page per category (general, decoration, input, render, misc, and so on).
- **Window Rules** and **Layer Rules.**
- **Environment:** compositor environment variables via `hl.env`, with Hyprland wiki presets and optional D-Bus/systemd export.

## Setup

Add these lines to your `~/.config/hypr/hyprland.lua` (`require("vast_shell_env")` can also be placed near the top before autostart hooks):

```lua
require("vast_shell_env")
require("vast_shell")
require("vast_shell_rules")
```

## How it works

**Apply** on a page writes your changes to JSON files and runs `hyprctl reload`. On every reload, three Lua files read the JSON and register it with Hyprland.

| File | Purpose |
|---|---|
| `~/.config/vast-shell/monitor.json` | Monitor settings, applied with `hl.monitor{...}` |
| `~/.config/vast-shell/generals.json` | General options, applied with `hl.config{...}` |
| `~/.config/vast-shell/windowrules.json` | Window rules, applied with `hl.window_rule{...}` |
| `~/.config/vast-shell/layerrules.json` | Layer rules, applied with `hl.layer_rule{...}` |
| `~/.config/vast-shell/env.json` | Environment variables, applied with `hl.env(name, value[, true])` |
| `~/.config/hypr/vast_shell.lua` | Reads the monitor and general JSON |
| `~/.config/hypr/vast_shell_rules.lua` | Reads the rule JSON, in array order |
| `~/.config/hypr/vast_shell_env.lua` | Reads the environment JSON, in array order |

The three Lua files are created once, when you first open a Hyprland settings page, and are never overwritten.

## Monitors

- Options: mode, scale, transform, bit depth, color preset (`cm`), SDR brightness and saturation, ICC profile (absolute path), a primary monitor switch (pins the bar, dock, OSD, and shell drawers to that monitor; only one monitor can be primary), and a disabled switch.
- `monitor.json` only holds monitors you changed and applied. If the file is missing, vast-shell emits nothing and your setup is untouched.
- Monitors are identified by `description` (falling back to `model`), not connector name, so settings survive unplugging.
- Monitors that are saved but disconnected or disabled are listed below the connected ones, so you can edit or re-enable them.

## Window and layer rules

- **Window Rules** supports every match property and effect that `hl.window_rule` has on 0.57.0. Each effect is labeled **static** or **dynamic**.
- **Layer Rules** matches on `namespace` only and offers the ten layer effects.
- Rules apply top to bottom, and the **last matching rule wins**. Reorder them with the arrows.
- Regular expressions are RE2 and must match the **whole** value, so use `.*Hyprland.*` for a substring.
- Prefix a value with `negative:` to invert it (`class = "negative:^kitty$"`). Set a boolean property to `false` to negate it.
- Rule names are optional but must be unique across your whole config, because Hyprland silently merges rules with the same name.
- **Pick from running** fills regex fields from live windows, or for layers from `hyprctl layers -j` and the shell's own namespaces (`shell:drawers`, `shell:wallpaper`, `shell:dynamicIsland`, `shell:screenshot-overlay`).
- Apply is disabled while a rule has no match property, a duplicate name, or a value outside its range. Anything Hyprland itself rejects is reported on reload.

## Environment variables

- **Presets:** includes quick-add presets and value suggestions from the official Hyprland Wiki (Toolkit Backend, XDG Specifications, Qt, Theming & Cursors, NVIDIA, Hyprland, and Aquamarine), plus arbitrary custom `KEY=VALUE` variables.
- **D-Bus & systemd export:** toggling **Export to systemd and D-Bus** calls `hl.env(name, value, true)` (equivalent to legacy `envd`), propagating the variable to systemd user services and D-Bus activation environments.
- **Raw values:** Hyprland treats values as raw strings; do not wrap values in quotes.
- **Restart & UWSM:** compositor-startup variables (`HYPRLAND_*`, `AQ_*`) and already-running apps require restarting Hyprland to take full effect. If you launch Hyprland with UWSM, prefer `~/.config/uwsm/env` and `~/.config/uwsm/env-hyprland` as recommended by the Hyprland Wiki.

## ScreenCast Share Picker (`xdph.conf`)

vast-shell includes `vast-share-picker`, a custom picker binary for `xdg-desktop-portal-hyprland` that opens a centered modal with live `ScreencopyView` previews for **Monitor**, **Workspace**, **Window**, and **Region** targets (used by `gpu-screen-recorder -w portal`, OBS, browsers, and other ScreenCast clients).

Enable it in `~/.config/hypr/xdph.conf`:

```ini
screencopy {
    custom_picker_binary = vast-share-picker
}
```

- **Workspace sharing** requires `xdg-desktop-portal-hyprland` 1.5.0 or newer; on older versions the Workspace tab is disabled automatically while Monitor, Window, and Region continue to work.
- **Fallback:** if `vast-shell` is not running when a ScreenCast request arrives, `vast-share-picker` falls back to `hyprland-share-picker`.

## Not in the UI

- Keybinds, animations and curves, workspace rules, permissions, gestures and autostart.
- Gradient options (`general.col.*`, `group.col.*`, `group.groupbar.col.*`, `decoration.shadow.color` and `color_inactive`).
- Per-device properties that need `hl.device`. Device-class tables such as `input.touchpad.*` are on the Input page.
- Monitor fields mirror, vrr, sdr_eotf, reserved_area, luminance and modeline. Set these in your own config.
