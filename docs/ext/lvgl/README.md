# eu-lvgl

Modern, lightweight, portable, and multithreading-ready GUI extension for **Threaded Euphoria**, built on **LVGL v9.6.1** (MIT) over a slim static **SDL3 3.4.22** (zlib) backend.

## Highlights

- **Single self-contained binary:** `libeulvgl.so` (Linux) / `eulvgl.dll` (Windows, zero `libgcc`/`libwinpthread`/`libstdc++`).
- **Slim SDL3:** `audio`, `camera`, `haptic`, `sensor`, `joystick`, `gamepad`, `hidapi`, `power`, `dialog`, `gpu`, `vulkan`, `tray`, and `test` subsystems disabled (`OFF`).
- **Low idle CPU:** event-driven loop via `SDL_WaitEventTimeout()` respecting LVGL's next timer tick.
- **Headless CI support:** `SDL_VIDEODRIVER=dummy` works seamlessly with `eui`, `euc`, ASan/UBSan, and TSan.
- **2-layer Euphoria API:**
  - **Layer 1 (`ui.e`):** declarative `ui_*` helpers with integer IDs, dark-theme defaults, and zero `call_back()` boilerplate.
  - **Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`):** full widget, Flexbox/Grid, styling, event queue / raw callback, and `std/thread.e` channel bridge APIs.

## Quick Start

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

## Documentation

- [API Reference](./API.md) — Layer 1 (`ui.e`) + Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`) reference
- [Threading & Concurrency Guide](./THREADING.md) — Safe usage with `std/thread.e`
- [Demos](../../../demo/ext/lvgl/README.md) — Progressive runnable examples
