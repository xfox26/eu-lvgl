--**
-- **eu-lvgl** — Official GUI extension for Threaded Euphoria.
--
-- Single public entry point re-exporting both layers:
-- - **Layer 1 (`ui.e`):** simple, declarative, zero-callback `ui_*` API with
--   dark-theme defaults (recommended for most apps).
-- - **Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`):** full widget,
--   Flexbox/Grid, styling, event, and `std/thread.e` channel bridge API.

namespace lvgl

public include ext/lvgl/widgets.e
public include ext/lvgl/layout.e
public include ext/lvgl/style.e
public include ext/lvgl/events.e
public include ext/lvgl/ui.e
