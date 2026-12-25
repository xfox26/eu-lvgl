# eu-lvgl — Threading & Concurrency Guide

## Thread-Safety Contract

- **Main thread owns the GUI:** `ui_*`, `lvgl_init()`, `lvgl_step()`, `lvgl_shutdown()`, and all widget/layout/style/event functions must be called **only** on the thread that initialized `eu-lvgl`.
- **Safe from any OS thread:** `lvgl_wake()`, `ui_post()`, `lvgl_post()`, `lvgl_try_post()`, and `lvgl_last_error()` (backed by native Win32 TLS / POSIX `pthread_key_t`).
- **Safe startup & shutdown (`[RISK-061]`):**
  - `SDL_RegisterEvents(1)` is executed inside `lvgl_init()` **before** any worker threads should be spawned.
  - `eulvgl_wake()` is guarded by an atomic `g_running` flag and mutex/`SRWLOCK`, so calling `wake()` before `init()`, concurrently during `shutdown()`, or after `shutdown()` is always a safe no-op.

## Recommended Pattern with `std/thread.e`

Workers perform blocking I/O or computation and send plain Euphoria messages to a channel via `ui_post(ch, payload)` (or non-blocking `lvgl_try_post(ch, payload)`), which immediately wakes `SDL_WaitEventTimeout()` on the main thread:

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

## Event Delivery & Callbacks

- **Preferred (zero callbacks):** `ui_on_click()`, `ui_on_change()`, and `lvgl_bind_event()` + `lvgl_poll_event()` use a built-in C event queue and avoid `call_back()` trampolines entirely.
- **Direct C callbacks (Layer 2):** `lvgl_on_event()` requires a Euphoria **`function`** returning `0` (not a `procedure`). On Windows 32-bit, `loader.e` automatically applies the `'+'` `cdecl` prefix (`[EINS-002]`).

## Platform Notes

- **Linux (`linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`):** `libeulvgl.so` depends only on `libm.so.6` and `libc.so.6` (display drivers load dynamically at runtime).
- **Windows (`windows-x64`, `windows-x86`):** `eulvgl.dll` links `-static-libgcc` and uses native Win32 TLS (`TlsAlloc`/`DllMain`), requiring zero `libgcc`, `libwinpthread-1.dll`, or `libstdc++` runtime DLLs.
- **Headless CI:** set `SDL_VIDEODRIVER=dummy` to run tests and demos without a display server.
