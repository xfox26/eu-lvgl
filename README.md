# eu-lvgl

Modern, lightweight, portable, and multithreading-ready GUI library for **Threaded Euphoria**, built on **LVGL 9.x** over a slim static **SDL3** backend.

> **Status:** Phase 4 complete — 4 progressive demos, headless test suite (`t_lvgl_wrapper.e`, `t_lvgl_threads.e`), and unified `docs/ext/lvgl/{README,API,THREADING}.md` (166 routines, 190 constants, 1 var) validated 12/12 across `eui` and `euc`. Ready for Phase 5 (6-arch CI/CD & release).

## Planned Architecture

- **Single self-contained library:** `libeulvgl.so` (Linux) / `eulvgl.dll` (Windows, `-static-libgcc`).
- **Slim SDL3:** `SDL_AUDIO`, `SDL_CAMERA`, `SDL_HAPTIC`, `SDL_SENSOR`, `SDL_JOYSTICK`, `SDL_GAMEPAD`, and `SDL_TEST` disabled (`OFF`).
- **Headless CI support:** `SDL_VIDEODRIVER=dummy`.
- **Thread-safe bridge:** main thread owns LVGL and SDL window; workers send messages via `std/thread.e` channels and wake the event loop safely via `eulvgl_wake()`.
- **2-layer Euphoria API:**
  - **Layer 1 (`include/ext/lvgl/ui.e`, re-exported by `lvgl.e`):** declarative helpers (`ui_window`, `ui_vbox`, `ui_hbox`, `ui_label`, `ui_button`, `ui_on_click`, `ui_run`) with dark theme defaults.
  - **Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`):** full widget, Flexbox/Grid, styling, event, and channel bridge APIs.

## Target Platforms

`linux-x64`, `windows-x64`, `linux-arm64`, `windows-x86`, `linux-x86`, `linux-arm`.

## License

MIT License — see [LICENSE](LICENSE) and [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).
