--**
-- **eu-lvgl** — Official GUI extension for **Threaded Euphoria**, built on
-- **LVGL v9.6.1** (MIT) over a slim static **SDL3 3.4.22** (zlib) backend.
--
-- Including `ext/lvgl/lvgl.e` re-exports both API layers through one entry point:
--
-- - **Layer 1 — Simple Declarative API (`ui.e`):** recommended for most apps.
--   Exposes small integer widget IDs (`1, 2, 3, ...`), dark-theme defaults with
--   padding/gaps/rounded cards, 1-based dropdown/tab indices, polymorphic
--   `ui_set_*` / `ui_get_*` helpers, and zero `call_back()` boilerplate
--   (`ui_window`, `ui_vbox`, `ui_hbox`, `ui_card`, `ui_title`, `ui_label`,
--   `ui_button`, `ui_input`, `ui_checkbox`, `ui_switch`, `ui_slider`,
--   `ui_progress`, `ui_dropdown`, `ui_tabs`, `ui_alert`, `ui_on_click`,
--   `ui_on_change`, `ui_post`, `ui_step`, `ui_run`, `ui_quit`).
-- - **Layer 2 — Full API (`widgets.e`, `layout.e`, `style.e`, `events.e`):**
--   granular control over lifecycle, theme, screens, containers, tables, charts,
--   lists, message boxes, spinners, arcs, Flexbox/Grid (using plain Euphoria
--   sequences), RGB styling, fonts (Montserrat 12–24 px), polled event queue,
--   optional direct C callbacks (`lvgl_on_event`), and `std/thread.e` channel
--   bridge (`lvgl_post`, `lvgl_try_post`, `lvgl_run_loop`).
--
-- Note: `loader.e` is the internal FFI layer used by the modules above.
--
-- Quick Start:
-- ```euphoria
-- include ext/lvgl/lvgl.e
--
-- integer lbl, count = 0
-- procedure on_click(integer id)
--     count += 1
--     ui_set_text(lbl, sprintf("Clicked %d time(s)", {count}))
-- end procedure
--
-- integer win = ui_window("Hello", 420, 240)
-- integer card = ui_card(win)
-- ui_title(card, "eu-lvgl")
-- lbl = ui_label(card, "Ready.")
-- {} = ui_button(card, "Click me", routine_id("on_click"))
-- ui_run()
-- ```

namespace lvgl

public include ext/lvgl/widgets.e
public include ext/lvgl/layout.e
public include ext/lvgl/style.e
public include ext/lvgl/events.e
public include ext/lvgl/ui.e
