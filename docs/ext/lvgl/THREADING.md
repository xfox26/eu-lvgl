# eu-lvgl — Threading & Concurrency Guide

## Thread-Safety Contract

| Operation | Thread-Safe from Workers? | Notes |
| :--- | :---: | :--- |
| `ui_post()`, `lvgl_post()`, `lvgl_try_post()` | Yes | Sends message on `std/thread.e` channel and calls `lvgl_wake()` on `CHAN_OK` |
| `lvgl_wake()` | Yes | Guarded by atomic `g_running` + `SRWLOCK`/`pthread_mutex_t` (`[RISK-061]`); safe before init, during shutdown, and after shutdown |
| `lvgl_last_error()` | Yes | Backed by native Win32 TLS (`TlsAlloc`/`DllMain` — `[EINS-013]`) / POSIX `pthread_key_t` |
| `ui_*`, `lvgl_init()`, `lvgl_step()`, `lvgl_shutdown()`, all widget/layout/style calls | **No (main thread only)** | Only the thread that called `ui_window()` / `lvgl_init()` may touch LVGL objects |

## Recommended Pattern with `std/thread.e`

1. Initialize the window on the main thread **before** spawning workers (`SDL_RegisterEvents(1)` runs during init).
2. Create a buffered channel with `chan_create()` and a stop flag with `shared_create(0)`.
3. Spawn workers with `thread_create(rid, args, 1)` (`auto_start = 1`).
4. Inside workers, send plain Euphoria data via `ui_post(ch, payload)` (blocking) or `lvgl_try_post(ch, payload)` (non-blocking backpressure).
5. On exit, set the stop flag, close the channel, join all workers, then destroy the channel and shared flag.

```euphoria
include std/thread.e
include ext/lvgl/lvgl.e

integer g_status = 0

procedure on_msg(object msg)
    ui_set_text(g_status, sprintf("Progress: %d%%", {msg}))
end procedure

procedure worker(atom ch, atom stop_flag)
    for i = 1 to 10 do
        if shared_get(stop_flag) != 0 then
            exit
        end if
        if ui_post(ch, i * 10) != CHAN_OK then
            exit
        end if
    end for
end procedure

integer win = ui_window("Worker Demo", 420, 220)
g_status = ui_label(win, "Starting...")

atom ch = chan_create(32)
atom stop_flag = shared_create(0)
atom t = thread_create(routine_id("worker"), {ch, stop_flag}, 1)

ui_run(ch, routine_id("on_msg"))

shared_set(stop_flag, 1)
chan_close(ch)
{} = thread_join(t)
chan_destroy(ch)
shared_destroy(stop_flag)
```

## Error Isolation with `std/try.e`

Threaded Euphoria uses `std/try.e:try_call()` (rather than `try/catch` syntax). Remember that **`try_call()` rolls back mutations to global variables** on return, so update UI counters outside the `try_call()` callback after inspecting `res[1] = TRY_OK` / `TRY_ERROR`:

```euphoria
sequence res = try_call(routine_id("process_item"), {msg})
if res[1] = TRY_ERROR then
    g_errors += 1
else
    g_processed += 1
end if
```

## Event Delivery & Callbacks

- **Preferred (zero callbacks):** `ui_on_click()`, `ui_on_change()`, and `lvgl_bind_event()` + `lvgl_poll_event()` use the built-in C event queue and never need `call_back()` trampolines.
- **Direct C callbacks (Layer 2):** `lvgl_on_event()` requires a Euphoria **`function`** returning `0` (not a `procedure`). On Windows 32-bit, `loader.e` automatically applies the `'+'` `cdecl` prefix (`[EINS-002]`).

## Platform & CI Notes

- **Linux (`linux-x64`, `linux-x86`, `linux-arm64`, `linux-arm`):** `libeulvgl.so` depends only on `libm.so.6` and `libc.so.6` and dynamically loads X11 (`x11(dynamic)`) and Wayland (`wayland(dynamic)`) at runtime.
- **Windows (`windows-x64`, `windows-x86`):** `eulvgl.dll` links `-static-libgcc` with native Win32 TLS — zero `libgcc`, `libwinpthread-1.dll`, or `libstdc++` dependencies.
- **Windows `eui.exe` tip (`[RISK-063]`):** `widgets.e` uses explicit `allocate_string()` + `free()` (avoiding `allocate_string(s, 1)` `delete_routine` crashes on Windows x64).
- **Headless CI:** set `SDL_VIDEODRIVER=dummy` to run tests and demos without a display server.
