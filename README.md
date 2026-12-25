# eu-lvgl

[![CI](https://github.com/xfox26/eu-lvgl/actions/workflows/ci.yml/badge.svg)](https://github.com/xfox26/eu-lvgl/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/xfox26/eu-lvgl)](https://github.com/xfox26/eu-lvgl/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Modern, lightweight, portable, and multithreading-ready GUI extension for **[Threaded Euphoria](https://github.com/xfox26/threaded_euphoria)**, built on **LVGL v9.6.1** (MIT) over a slim static **SDL3 3.4.22** (zlib) backend.

## Highlights

- **Single self-contained binary:** `libeulvgl.so` (Linux, depends only on `libm` + `libc`) / `eulvgl.dll` (Windows, zero `libgcc`, `libwinpthread`, or `libstdc++`).
- **Slim SDL3:** `SDL_AUDIO`, `SDL_CAMERA`, `SDL_HAPTIC`, `SDL_SENSOR`, `SDL_JOYSTICK`, `SDL_GAMEPAD`, `SDL_HIDAPI`, `SDL_POWER`, `SDL_DIALOG`, `SDL_GPU`, `SDL_VULKAN`, `SDL_TRAY`, and `SDL_TEST` disabled (`OFF`). Audio belongs to `eu-audio`.
- **Event-driven & low idle CPU:** `SDL_WaitEventTimeout()` sleeps until the next SDL event or LVGL timer tick.
- **Thread-safe by design:** main thread owns LVGL and the SDL window; worker threads post messages via `std/thread.e` channels and safely wake the loop via `ui_post()` / `lvgl_wake()`.
- **Headless CI support:** `SDL_VIDEODRIVER=dummy` works with `eui`, `euc`, ASan/UBSan + LSan, and TSan.
- **2-layer Euphoria API:**
  - **Layer 1 (`include/ext/lvgl/ui.e`):** declarative `ui_*` API with integer widget IDs, dark-theme defaults, and zero `call_back()` trampolines.
  - **Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`):** full widget, Flexbox/Grid, styling, event queue / raw callback, and channel bridge APIs.
- **Dynamic themes & external `.theme` files:** built-in OS-inspired presets (`auto`, `fluent`, `adwaita`, `nord`, `dracula`, `default`) with dark/light modes plus hot-reloadable plain-text `.theme` files (`key = value`).
- **Selectable live window resizing:** continuous `realtime` redraw during drag by default (via `SDL_AddEventWatch`), switchable to `deferred` at runtime with `ui_set_resize_mode()` / `lvgl_set_resize_mode()`.

## Quick Start (Layer 1 — ~20 lines)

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

## Multithreading Example (`std/thread.e`)

```euphoria
include std/thread.e
include ext/lvgl/lvgl.e

integer g_status = 0

procedure on_msg(object msg)
    ui_set_text(g_status, sprintf("Progress: %d%%", {msg}))
end procedure

procedure worker(atom ch)
    for i = 1 to 10 do
        {} = ui_post(ch, i * 10)
    end for
end procedure

integer win = ui_window("Worker Demo", 420, 220)
g_status = ui_label(win, "Starting...")
atom ch = chan_create(32)
atom t = thread_create(routine_id("worker"), {ch}, 1)
ui_run(ch, routine_id("on_msg"))
chan_close(ch)
{} = thread_join(t)
chan_destroy(ch)
```

## Target Platforms

Prebuilt archives are published for all 6 canonical Threaded Euphoria targets:

- `linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`
- `windows-x64`, `windows-x86`

## Installation (Bundle Layout)

Extract the release archive (`eu-lvgl-<tag>-<platform>.tar.gz` / `.zip`) directly over your Threaded Euphoria root directory (`<eu_root>/`):

- `lib/libeulvgl.so` or `lib/eulvgl.dll`
- `include/ext/lvgl/*.e`
- `demo/ext/lvgl/*.ex`
- `docs/ext/lvgl/{README,API,THREADING}.md`
- `THIRD_PARTY_NOTICES.txt`

Then run any demo directly with zero extra configuration:

```bash
eui demo/ext/lvgl/01_hello_lvgl.ex
```

## Documentation

- [Extension Overview](docs/ext/lvgl/README.md)
- [API Reference](docs/ext/lvgl/API.md) (177 routines, 221 constants, 1 variable)
- [Threading & Concurrency Guide](docs/ext/lvgl/THREADING.md)
- [Demos](demo/ext/lvgl/README.md) (`01..07`, including themes, live resize, and complete widget gallery)

## License

MIT License — see [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).
