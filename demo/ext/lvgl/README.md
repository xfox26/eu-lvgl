# `eu-lvgl` Demos

Progressive examples demonstrating both the declarative **Layer 1 (`ui_*`)** API and the full **Layer 2 (`lvgl_*`)** API with `std/thread.e`.

## Running Locally

From the repository root (with `libeulvgl.so` / `eulvgl.dll` placed in `lib/`):

```bash
eui demo/ext/lvgl/01_hello_lvgl.ex
eui demo/ext/lvgl/02_widgets_showcase.ex
eui demo/ext/lvgl/03_threaded_workers_dashboard.ex
eui demo/ext/lvgl/04_stress_threads_and_try.ex
eui demo/ext/lvgl/05_themes_and_external_file.ex
eui demo/ext/lvgl/06_live_resize_modes.ex
eui demo/ext/lvgl/07_widget_gallery.ex
```

For headless CI or environments without a display server:

```bash
SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=10 eui demo/ext/lvgl/07_widget_gallery.ex
```

## Demos

| Demo | API Layer | Highlights |
| :--- | :--- | :--- |
| `01_hello_lvgl.ex` | Layer 1 (`ui_*`) | Minimal ~25-line dark-theme window with click counter |
| `02_widgets_showcase.ex` | Layer 2 (`lvgl_*`) | Tabs, inputs, dropdown, slider, progress bar, table, chart, list, grid, spinner, arc, light/dark toggle |
| `03_threaded_workers_dashboard.ex` | Layer 1 + `std/thread.e` | 3 worker threads streaming telemetry safely via `ui_post()` |
| `04_stress_threads_and_try.ex` | Layer 1/2 + `std/try.e` | 4 concurrent workers with non-blocking `lvgl_try_post()`, error recovery, and safe shutdown (`[RISK-061]`) |
| `05_themes_and_external_file.ex` | Layer 1 (`ui_*`) | Dynamic switching across built-in presets (`auto`, `fluent`, `adwaita`, `nord`, `dracula`, `default`) + hot-reloading external `.theme` files from `themes/` |
| `06_live_resize_modes.ex` | Layer 2 (`lvgl_*`) | Toggle between `RESIZE_REALTIME` (default continuous drag redraw) and `RESIZE_DEFERRED` (redraw on release) with a responsive Grid |
| `07_widget_gallery.ex` | Layer 2 (`lvgl_*`) | Heavily commented copy-paste quick reference covering **every** widget and layout primitive across 4 tabs |
