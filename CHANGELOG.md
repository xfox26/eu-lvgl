# Changelog

All notable changes to `eu-lvgl` will be documented in this file.

## [0.1.2] - 2026-12-25

### Fixed
- **Critical rendering corruption on partial redraws (all platforms, reported on Windows demos 01–04):** in `LV_DISPLAY_RENDER_MODE_DIRECT`, LVGL already writes directly into `g_state.fb` at screen coordinates with stride `g_state.width`. `eulvgl_flush_cb()` previously self-copied `px_map` using the dirty rectangle's width as stride, overwriting clicked buttons with black pixels and shearing larger controls diagonally. Now `eulvgl_flush_cb()` skips self-copy when `px_map == g_state.fb` and flags `dirty` on `lv_display_flush_is_last(disp)`.
- Invalidated the active screen on `SDL_EVENT_WINDOW_RESIZED` so the full resized framebuffer redraws cleanly.
- Added `eulvgl_pixel(x, y)` and a partial-redraw pixel integrity regression test to `c_src/test_smoke.c`.

## [0.1.1] - 2026-12-25

### Fixed
- Enabled full **X11 + Wayland** dynamic desktop drivers on **all 4 Linux targets** (`linux-x64`, `linux-arm64` via native `ubuntu-24.04-arm` runner, `linux-x86` and `linux-arm` via clean `debian:bookworm` multiarch cross containers).
- Added strict release assertions requiring `x11(dynamic)` and `wayland(dynamic)` on all Linux builds (removed silent `MULTIARCH_FALLBACK`).

## [0.1.0] - 2026-12-24

### Added
- Pure-C99 static CMake build bundling **LVGL v9.6.1** (MIT, no ThorVG/demos/examples) and slim **SDL3 3.4.22** (zlib, unused subsystems disabled) into a single `libeulvgl.so` / `eulvgl.dll` with zero external runtime deps (`libgcc`/`libwinpthread`/`libstdc++`).
- `c_src/patch_sdl3.cmake` removing unused Windows C++ `GameInput` requirement for pure-C MinGW builds.
- Complete flat C99 shim (`131` exported `eulvgl_*` symbols, zero symbol leakage): lifecycle, event-driven `SDL_WaitEventTimeout()` loop, thread-safe `eulvgl_wake()` (`[RISK-061]`), native Win32 TLS (`[EINS-013]`), mouse/wheel/keyboard input, widgets (Screen, Panel, Label, Button, TextArea, Checkbox, Switch, Slider, Bar, Dropdown, Flex-based List, Table, Chart, TabView, MsgBox, Spinner, Arc), Flexbox/Grid, styling, theme toggle, direct C event callback, and built-in polled event queue.
- Idiomatic 2-layer Euphoria wrapper (`include/ext/lvgl/`):
  - Layer 1 (`ui.e`): simple declarative `ui_*` helpers with integer widget IDs, dark-theme defaults, and zero `call_back()` boilerplate.
  - Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`): detailed APIs abstracting raw C allocations, string marshaling, and grid arrays.
  - Canonical zero-config `loader.e` (no `SetDllDirectoryW`, cross-arch `EU_C_HANDLE`, Win32 x86 `'+'` `cdecl` prefix).
- 4 progressive demos (`demo/ext/lvgl/01..04`) and headless test suites (`tests/t_lvgl_wrapper.e`, `tests/t_lvgl_threads.e`, `c_src/test_smoke.c`, `c_src/test_threads.c`).
- Unified docs (`docs/ext/lvgl/{README,API,THREADING}.md`).
- GitHub Actions CI (`linux-x64` w/ X11/Wayland, ASan/UBSan+LSan, TSan, `windows-x64`) and 6-architecture release workflow with `SHA256SUMS.txt`.
