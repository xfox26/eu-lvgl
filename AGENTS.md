# AGENTS.md — `eu-lvgl`

## Project Overview
- **Package:** `eu-lvgl` (official GUI extension for the **Threaded Euphoria Bundle**)
- **Underlying C Libraries:** **LVGL 9.x** (MIT) + slim static **SDL3** (zlib) — single self-contained binary (`libeulvgl.so` / `eulvgl.dll`)
- **Targets:** `linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`, `windows-x64`, `windows-x86` (validate `linux-x64` and `windows-x64` first, then expand to the remaining 4 targets)

## Shared Ecosystem Hub (READ FIRST)
Before starting any phase, read `/home/doug/eu-ecosystem/`:
- `SPEC_BUNDLE.md` — package layout (`lib/`, `include/ext/lvgl/`, `demo/ext/lvgl/`, `docs/ext/lvgl/`), archive naming, `linux-arm`
- `SPEC_API_STYLE.md` — mandatory **2-layer API** ("Euphoria style": simple declarative `ui_*` + full submodules)
- `LOADER_TEMPLATE.e` — canonical shared-library loader (no `SetDllDirectoryW`, `object env_eudir = getenv("EUDIR")`)
- `DOCS_TEMPLATE.md` & `gen_ext_docs.py` — `--**` Markdown docstrings → `docs/ext/lvgl/{README,API,THREADING}.md` (with GFM/`#anchor` links)
- `CI_MATRIX.md` & `INSIGHTS_SHARED.md` — MinGW `-static-libgcc`, TSan/ASan, WSL2 3.8 GiB RAM limit (`-j2`), `[EINS-002]` (`'+'` prefix for Win32 `cdecl` callbacks), `[EINS-011]` (`C_SIZE_T`/`C_ULONGLONG` cross-arch), `[EINS-013]` (native Win32 TLS `TlsAlloc`/`DllMain` instead of `_Thread_local` to avoid `libwinpthread-1.dll` on MinGW `posix` runners), `[EINS-016..017]` (`v4.2.0-threaded.7` zero-config Bundle + `BUG-012` fix)
- `BUGS_AND_RISKS.md` — track `[RISK-060..062]`

## Rules
- Git identity: `Douglas Pereira <xfox26@gmail.com>`.
- Local repo initialized on `main` (configure remote `https://github.com/xfox26/eu-lvgl` when created on GitHub, then push on every commit).
- Execute strictly **one phase at a time** following `/home/doug/eu-ecosystem/prompts/07_eu_lvgl.md`. Present a concise plan and wait for approval before starting each phase.
- Always pass `-batch </dev/null` when running Windows `.exe` binaries under WSL2 interop (and relative paths only).
- Cap parallel builds at `-j2` (WSL2 has ~3.8 GiB RAM + 1 GiB swap).
- **Slim SDL3 (`[RISK-060]`):** explicitly disable `SDL_AUDIO=OFF`, `SDL_CAMERA=OFF`, `SDL_HAPTIC=OFF`, `SDL_SENSOR=OFF`, `SDL_JOYSTICK=OFF`, `SDL_GAMEPAD=OFF`, `SDL_TEST=OFF` in CMake. Audio belongs to `eu-audio`.
- **Thread-safe wake & shutdown (`[RISK-061]`):** register custom event via `SDL_RegisterEvents(1)` **before** spawning any worker threads, and guard `eulvgl_wake()` with an atomic `g_running` flag to prevent `SDL_PushEvent()` after `SDL_Quit()`.
- **Ergonomic Layer 1 (`[RISK-062]`):** expose declarative `ui_window`, `ui_vbox`, `ui_hbox`, `ui_label`, `ui_button`, `ui_on_click`, `ui_run` with dark theme and sensible padding defaults (a minimal app should fit in ~20–25 lines).
- **API Abstraction Principle (user directive):**
  - **Layer 1 (Simple / `ui.e`):** maximize abstraction and simplicity for rapid implementation and low learning curve.
  - **Layer 2 (Full / `widgets.e`, `layout.e`, `style.e`, `events.e`):** expose detailed functions, while still abstracting away raw pointers, handles, offsets, etc. wherever practical to aid understanding.
  - Layers 1 and 2 do **not** need to be interoperable if interoperability adds excessive complexity.
- **Headless CI:** support `SDL_VIDEODRIVER=dummy` for CI, ASan, and TSan tests.
- **Unified Docs:** include `docs/ext/lvgl/` in all 6 release archives per `SPEC_BUNDLE.md`.
- **Ecosystem Sync:** update `/home/doug/eu-ecosystem/STATUS.md` and `ECOSYSTEM_STATE.json` after each milestone (local commit only in `eu-ecosystem`, never push).
