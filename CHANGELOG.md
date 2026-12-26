# Changelog

All notable changes to `eu-lvgl` will be documented in this file.

## [0.2.3] - 2026-12-26

### Fixed
- **Linux glibc compatibility (`GLIBC_2.43` / `GLIBC_2.38` not found on older distros):** switched `linux-x64` and `linux-arm64` release builds in `.github/workflows/release.yml` to run inside `debian:bookworm` containers (lowering the glibc floor to `<= 2.36` across all 4 Linux targets, compatible with Debian 12+, Ubuntu 22.04+, Mint 21/22+, etc.) and added a strict CI assertion enforcing `GLIBC <= 2.36`.
- **Actionable `open_dll()` diagnostics on Linux:** `include/ext/lvgl/loader.e` now reports the actual `dlerror()` reason when a library file exists on disk but fails to load.

## [0.2.2] - 2026-12-25

### Fixed
- **Typing accented / UTF-8 characters (`ç`, `ã`, `õ`, `é`, `í`, `ó`, `漢字`, ...) in text boxes:** LVGL's `lv_textarea_add_char()` expects raw null-terminated UTF-8 bytes packed inside `uint32_t`, not a decoded Unicode scalar value. Updated `SDL_EVENT_TEXT_INPUT` in `c_src/eulvgl.c` to pack 1–4 byte UTF-8 sequences directly in little-endian order (`b0 | (b1 << 8) | ...`).
- **Focus highlight border shifting widgets:** removed `border_width` change (`1` → `2`) from `st_input_focused` and replaced it with a non-layout-shifting `outline` ring (`outline_width = 2`, `outline_pad = 0`) while keeping `border_width` constant.
- **Closing MsgBox jumping to the last tab in TabView:** removed MsgBox close/footer buttons from the default focus group so deleting them does not trigger `lv_group_refocus()` onto widgets inside hidden tabs (e.g. Tab 5 in `07_widget_gallery.ex`).

## [0.2.1] - 2026-12-25

### Fixed
- **Unicode / accented / CJK text rendering (Windows & Linux):** enabled LVGL's pure-C99 `TinyTTF` (`stb_truetype`, `LV_TINY_TTF_FILE_SUPPORT=0`, zero external dependencies) and auto-loaded native OS sans-serif (`Segoe UI` / `DejaVu Sans`), CJK fallback (`msyh.ttc` / `msgothic.ttc` / `NotoSansCJK`), and monospace (`Consolas` / `DejaVu Sans Mono`) fonts with fallback to `Montserrat` for icons and `unscii-16` for monospace. Fixed `SDL_EVENT_TEXT_INPUT` to decode multi-byte UTF-8 into Unicode codepoints for interactive text input.
- **Demo 05 external theme path:** switched `demo/ext/lvgl/05_themes_and_external_file.ex` to `"themes/<name>.theme"` with a script-directory fallback when run from outside `demo/ext/lvgl/`.

### Added
- **Line-numbered code editor widget:** `lvgl_code_editor_*` (Layer 2) and `ui_code_editor()` (Layer 1) featuring a synchronized scrollable line-number gutter, dynamic gutter width, monospace font, read-only toggle, live line count, and full dynamic-theme integration. Added as **Tab 5 (`5. Code Editor`)** in `demo/ext/lvgl/07_widget_gallery.ex`.
- **Automatic version macro from Git tag:** `c_src/CMakeLists.txt` now derives `EULVGL_VERSION_STR` and `SOVERSION` from `git describe --tags --always --dirty` (or `-DEULVGL_VERSION=...` in `release.yml`) instead of a hardcoded `"0.1.0-dev"`.
- Regenerated `docs/ext/lvgl/API.md` (185 routines, 228 constants, 1 variable, zero gaps).

## [0.2.0] - 2026-12-25

### Added
- **Built-in OS-inspired themes & external `.theme` files:** reusable LVGL `lv_theme_t` style table (in-place updates, zero leaks on theme switch) with `THEME_DEFAULT`, `THEME_FLUENT`, `THEME_ADWAITA`, `THEME_NORD`, `THEME_DRACULA`, and `THEME_AUTO` (Fluent on Windows, Adwaita on Linux), dark/light variants, 17 customizable `THEME_TOK_*` tokens, and pure-Euphoria `.theme` (`key = value`) loader (`lvgl_load_theme_file()` / `ui_load_theme()`).
- **Selectable live (realtime) window resizing:** continuous redraw while dragging window borders via `SDL_AddEventWatch()` (`RESIZE_REALTIME` default, switchable to `RESIZE_DEFERRED` via `lvgl_set_resize_mode()` / `ui_set_resize_mode()`, inspectable via `*_get_resize_mode()`).
- **3 new demos + sample external themes:**
  - `demo/ext/lvgl/05_themes_and_external_file.ex` + `demo/ext/lvgl/themes/{cyber_amber,forest_mint,fluent_light}.theme`
  - `demo/ext/lvgl/06_live_resize_modes.ex`
  - `demo/ext/lvgl/07_widget_gallery.ex` (heavily commented 4-tab copy-paste reference for all widgets and layouts)
- Regenerated `docs/ext/lvgl/API.md` (177 routines, 221 constants, 1 variable, zero gaps).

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
