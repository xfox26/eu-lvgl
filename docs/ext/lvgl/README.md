# eu-lvgl

Modern, lightweight, portable, and multithreading-ready GUI extension for **Threaded Euphoria**, built on **LVGL v9.6.1** (MIT) over a slim static **SDL3 3.4.22** (zlib) backend.

## Highlights

- **Single self-contained binary:** `libeulvgl.so` (Linux, X11 + Wayland dynamically loaded) / `eulvgl.dll` (Windows, zero `libgcc`/`libwinpthread`/`libstdc++`).
- **Slim SDL3:** `audio`, `camera`, `haptic`, `sensor`, `joystick`, `gamepad`, `hidapi`, `power`, `dialog`, `gpu`, `vulkan`, `tray`, `xtest`, and `test` subsystems disabled (`OFF`).
- **Low idle CPU:** event-driven loop via `SDL_WaitEventTimeout()` respecting LVGL's next timer tick.
- **Headless CI support:** `SDL_VIDEODRIVER=dummy` works seamlessly with `eui`, `euc`, ASan/UBSan + LSan, and TSan.
- **2-layer Euphoria API:** choose simplicity (`ui.e`) or full control (`widgets.e`, `layout.e`, `style.e`, `events.e`).

## API Layers Overview

| Layer | Modules | Best For | Key Features |
| :--- | :--- | :--- | :--- |
| **Layer 1 (Simple)** | `ui.e` (re-exported by `lvgl.e`) | Rapid apps, low learning curve | Integer widget IDs (`1, 2, ...`), dark-theme defaults, 1-based dropdowns/tabs, zero `call_back()`, polymorphic `ui_set_*`/`ui_get_*` |
| **Layer 2 (Full)** | `widgets.e`, `layout.e`, `style.e`, `events.e` | Complex dashboards, custom layouts | Every widget (Table, Chart, List, TabView, MsgBox, Spinner, Arc), Flexbox/Grid from Euphoria sequences, RGB styling, polled queue or raw C callbacks |
| **Internal FFI** | `loader.e` | Maintainers / low-level bindings | Zero-config shared library discovery, cross-arch `EU_C_HANDLE`, Win32 x86 `'+'` `cdecl` prefix, 137 `C_*` shim bindings |

## Quick Start (Layer 1)

```euphoria
include ext/lvgl/lvgl.e

integer lbl_status, clicks = 0

procedure on_click(integer id)
    clicks += 1
    ui_set_text(lbl_status, sprintf("Clicked %d time(s)!", {clicks}))
end procedure

integer win = ui_window("Hello eu-lvgl", 480, 280)
integer card = ui_card(win)
ui_title(card, "Threaded Euphoria GUI")
lbl_status = ui_label(card, "Ready.")
{} = ui_button(card, "Click me", routine_id("on_click"))
ui_run()
```

## Quick Start (Layer 2 — Grid, Chart & Theme)

```euphoria
include ext/lvgl/lvgl.e

{} = lvgl_init("Dashboard", 720, 440, 1)
atom scr = lvgl_screen_active()
lvgl_pad_all(scr, 14)

atom grid = lvgl_panel_create(scr)
lvgl_set_size(grid, lvgl_pct(100), lvgl_pct(100))
{} = lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(2)}, {lvgl_grid_content(), lvgl_fr(1)})

atom tbl = lvgl_table_create(grid, 2, 2)
lvgl_table_set_cell(tbl, 0, 0, "Engine")
lvgl_table_set_cell(tbl, 0, 1, lvgl_engine_version())
lvgl_grid_cell(tbl, 0, 0)

atom ch = lvgl_chart_create(grid, CHART_TYPE_LINE, 8)
lvgl_chart_set_range(ch, 0, 100)
atom s = lvgl_chart_add_series(ch, COLOR_PRIMARY)
lvgl_chart_set_next_value(ch, s, 60)
lvgl_chart_refresh(ch)
lvgl_grid_cell(ch, 1, 0)

lvgl_run_loop()
lvgl_shutdown()
```

## Installation (Bundle Layout)

Extract `eu-lvgl-<tag>-<platform>.tar.gz` / `.zip` directly over `<eu_root>/` (`lib/`, `include/ext/lvgl/`, `demo/ext/lvgl/`, `docs/ext/lvgl/`, `THIRD_PARTY_NOTICES.txt`).

## Documentation

- [API Reference](./API.md) — Complete reference for every module, routine, constant, and variable
- [Threading & Concurrency Guide](./THREADING.md) — Safe usage with `std/thread.e` and `std/try.e`
- [Demos](../../../demo/ext/lvgl/README.md) — Progressive runnable examples (`01..07`, including themes, live resize modes, and complete widget gallery)
