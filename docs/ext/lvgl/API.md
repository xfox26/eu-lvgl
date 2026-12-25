# eu-lvgl — API Reference

> Auto-generated from `--**` docstrings in `include/ext/lvgl/` by `gen_ext_docs.py`.

## Modules

| Module | Summary | Exports |
| :--- | :--- | :--- |
| [`lvgl.e`](#lvgle) | **eu-lvgl** — Official GUI extension for Threaded Euphoria. | entrypoint / re-exports |
| [`events.e`](#eventse) | **Layer 2 — Events & Thread Bridge API** (`namespace lvgl_events`). | 8 routines, 11 constants |
| [`layout.e`](#layoute) | **Layer 2 — Layout API** (`namespace lvgl_layout`). | 17 routines, 27 constants |
| [`style.e`](#stylee) | **Layer 2 — Styling API** (`namespace lvgl_style`). | 13 routines, 11 constants |
| [`ui.e`](#uie) | **Layer 1 — Simple Declarative UI API** (`namespace lvgl_ui`). | 29 routines, 0 constants |
| [`widgets.e`](#widgetse) | **Layer 2 — Widgets & Lifecycle API** (`namespace lvgl_widgets`). | 92 routines, 9 constants |
| [`loader.e`](#loadere) | **Low-Level FFI Loader & Raw Bindings** (`namespace eulvgl_loader`). | 7 routines, 132 constants, 1 variable |

## `lvgl.e`

**eu-lvgl** — Official GUI extension for Threaded Euphoria.

Single public entry point re-exporting both layers:
- **Layer 1 (`ui.e`):** simple, declarative, zero-callback `ui_*` API with
  dark-theme defaults (recommended for most apps).
- **Layer 2 (`widgets.e`, `layout.e`, `style.e`, `events.e`):** full widget,
  Flexbox/Grid, styling, event, and `std/thread.e` channel bridge API.

## `events.e`

**Layer 2 — Events & Thread Bridge API** (`namespace lvgl_events`).

Provides two event delivery models:
1. **Built-in polled queue (recommended):** `lvgl_bind_event()` + `lvgl_poll_event()`
   with zero C callbacks or `call_back()` trampolines.
2. **Direct C callback:** `lvgl_on_event()` (automatically applies `'+'` `cdecl`
   on Windows 32-bit).

Also provides the `std/thread.e` channel bridge (`lvgl_post()`, `lvgl_try_post()`,
`lvgl_run_loop()`). Worker threads must NEVER call widget APIs directly; send
messages over a channel via `lvgl_post()` so the main thread applies UI updates.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `EVENT_ALL` | `0` | Subscribe to all events. |
| `EVENT_PRESSED` | `1` | Pointer pressed down on widget. |
| `EVENT_RELEASED` | `2` | Pointer released. |
| `EVENT_CLICKED` | `3` | Short press & release click. |
| `EVENT_LONG_PRESSED` | `4` | Long press threshold reached. |
| `EVENT_VALUE_CHANGED` | `5` | Widget value/text/selection changed. |
| `EVENT_READY` | `6` | Input confirmed (e.g. Enter pressed in TextArea). |
| `EVENT_CANCEL` | `7` | Action cancelled (e.g. Escape key). |
| `EVENT_FOCUSED` | `8` | Widget gained focus. |
| `EVENT_DEFOCUSED` | `9` | Widget lost focus. |
| `EVENT_DELETE` | `10` | Widget is being deleted. |

### Routines

#### `lvgl_bind_event`

```euphoria
public function lvgl_bind_event(atom obj, integer event_code, atom tag = 0)
```

Subscribe `obj` to `event_code` on the built-in zero-callback event queue.
Returns a registration ID (`>= 1`) or `0` on failure.

#### `lvgl_poll_event`

```euphoria
public function lvgl_poll_event()
```

Pop the next queued event. Returns `{}` if empty, or `{obj, event_code, tag}`.

#### `lvgl_on_event`

```euphoria
public function lvgl_on_event(atom obj, integer event_code, integer rid, atom user_data = 0)
```

Register a raw Euphoria callback `function cb(atom obj, integer code, atom user_data)`
(returning `0`; Euphoria's `call_back()` requires a function, not a procedure)
on `obj`. Uses `{'+', rid}` (`cdecl`) automatically on Windows 32-bit (`[EINS-002]`).
Returns a registration ID (`>= 1`) or `0` on failure.

#### `lvgl_off_event`

```euphoria
public procedure lvgl_off_event(integer reg_id)
```

Remove an event subscription created by `lvgl_bind_event()` or `lvgl_on_event()`.

#### `lvgl_post`

```euphoria
public function lvgl_post(atom chan_ui, object payload)
```

Thread-safe: send `payload` to `chan_ui` and immediately wake the UI event loop.
Returns `CHAN_OK` (`1`) on success, `CHAN_CLOSED` (`-1`) if closed.

#### `lvgl_try_post`

```euphoria
public function lvgl_try_post(atom chan_ui, object payload)
```

Thread-safe non-blocking variant of `lvgl_post()`.
Returns `CHAN_OK` (`1`) if enqueued, `CHAN_FULL` (`0`), or `CHAN_CLOSED` (`-1`).

#### `lvgl_drain_channel`

```euphoria
public procedure lvgl_drain_channel(atom chan_ui, integer on_message_rid)
```

Drain pending messages from `chan_ui` (if non-zero) and invoke `on_message_rid(msg)`.

#### `lvgl_run_loop`

```euphoria
public procedure lvgl_run_loop(atom chan_ui = 0, integer on_message_rid = -1, integer max_wait_ms = 16, integer on_event_rid = -1, integer max_frames = 0)
```

Run the event-driven main loop until window close, `lvgl_request_quit()`, or
optional `max_frames` limit (`0` = unlimited).

Parameters:
- `chan_ui`: optional `std/thread.e` channel handle for worker -> UI messages (`0` = none).
- `on_message_rid`: optional `routine_id` of `procedure on_msg(object msg)` (`-1` = none).
- `max_wait_ms`: max milliseconds to sleep in `SDL_WaitEventTimeout()` (`16` default).
- `on_event_rid`: optional `routine_id` of `procedure on_ev(atom obj, integer code, atom tag)` (`-1` = none).
- `max_frames`: stop after N frames when `> 0` (useful for headless CI tests).

## `layout.e`

**Layer 2 — Layout API** (`namespace lvgl_layout`).

Geometry, alignment, Flexbox, and CSS-style Grid helpers. Accepts plain
Euphoria sequences for grid tracks (no raw C array allocation required).

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `FLEX_ROW` | `0` | Horizontal flex row. |
| `FLEX_COLUMN` | `1` | Vertical flex column. |
| `FLEX_ROW_WRAP` | `2` | Wrapping horizontal flex row. |
| `FLEX_COLUMN_WRAP` | `3` | Wrapping vertical flex column. |
| `FLEX_ALIGN_START` | `0` | Pack items at start. |
| `FLEX_ALIGN_END` | `1` | Pack items at end. |
| `FLEX_ALIGN_CENTER` | `2` | Center items along axis. |
| `FLEX_ALIGN_SPACE_EVENLY` | `3` | Distribute equal space around and between items. |
| `FLEX_ALIGN_SPACE_AROUND` | `4` | Distribute equal half-space at edges. |
| `FLEX_ALIGN_SPACE_BETWEEN` | `5` | Push first/last items to edges, space evenly between. |
| `GRID_ALIGN_START` | `0` | Align grid item at track start. |
| `GRID_ALIGN_CENTER` | `1` | Center grid item in track. |
| `GRID_ALIGN_END` | `2` | Align grid item at track end. |
| `GRID_ALIGN_STRETCH` | `3` | Stretch grid item to fill track. |
| `GRID_ALIGN_SPACE_EVENLY` | `4` | Distribute grid tracks evenly. |
| `GRID_ALIGN_SPACE_AROUND` | `5` | Distribute grid tracks with half-space at edges. |
| `GRID_ALIGN_SPACE_BETWEEN` | `6` | Distribute grid tracks edge to edge. |
| `ALIGN_DEFAULT` | `0` | — |
| `ALIGN_TOP_LEFT` | `1` | — |
| `ALIGN_TOP_MID` | `2` | — |
| `ALIGN_TOP_RIGHT` | `3` | — |
| `ALIGN_BOTTOM_LEFT` | `4` | — |
| `ALIGN_BOTTOM_MID` | `5` | — |
| `ALIGN_BOTTOM_RIGHT` | `6` | — |
| `ALIGN_LEFT_MID` | `7` | — |
| `ALIGN_RIGHT_MID` | `8` | — |
| `ALIGN_CENTER` | `9` | — |

### Routines

#### `lvgl_pct`

```euphoria
public function lvgl_pct(integer pct)
```

Return an LVGL percentage size value (e.g. `lvgl_pct(100)`).

#### `lvgl_content`

```euphoria
public function lvgl_content()
```

Return the LVGL `SIZE_CONTENT` automatic sizing value.

#### `lvgl_fr`

```euphoria
public function lvgl_fr(integer weight = 1)
```

Return a proportional grid track unit (`fr(weight)`).

#### `lvgl_grid_content`

```euphoria
public function lvgl_grid_content()
```

Return a grid track sized to fit its content.

#### `lvgl_set_size`

```euphoria
public procedure lvgl_set_size(atom obj, integer w, integer h)
```

Set object width and height (pixels, `lvgl_pct(n)`, or `lvgl_content()`).

#### `lvgl_set_width`

```euphoria
public procedure lvgl_set_width(atom obj, integer w)
```

Set object width.

#### `lvgl_set_height`

```euphoria
public procedure lvgl_set_height(atom obj, integer h)
```

Set object height.

#### `lvgl_get_size`

```euphoria
public function lvgl_get_size(atom obj)
```

Return object size as `{width, height}`.

#### `lvgl_get_pos`

```euphoria
public function lvgl_get_pos(atom obj)
```

Return object position relative to parent as `{x, y}`.

#### `lvgl_set_pos`

```euphoria
public procedure lvgl_set_pos(atom obj, integer x, integer y)
```

Set object position `(x, y)` relative to parent.

#### `lvgl_center`

```euphoria
public procedure lvgl_center(atom obj)
```

Center `obj` inside its parent.

#### `lvgl_align`

```euphoria
public procedure lvgl_align(atom obj, integer align, integer x_ofs = 0, integer y_ofs = 0)
```

Align `obj` inside its parent using an `ALIGN_*` constant and pixel offsets.

#### `lvgl_flex_flow`

```euphoria
public procedure lvgl_flex_flow(atom obj, integer flow)
```

Enable Flexbox layout on `obj` with flow `FLEX_ROW`, `FLEX_COLUMN`, etc.

#### `lvgl_flex_align`

```euphoria
public procedure lvgl_flex_align(atom obj, integer main_place = FLEX_ALIGN_START, integer cross_place = FLEX_ALIGN_START, integer track_cross = FLEX_ALIGN_START)
```

Configure Flexbox main-axis, cross-axis, and multi-track alignment.

#### `lvgl_flex_grow`

```euphoria
public procedure lvgl_flex_grow(atom obj, integer grow = 1)
```

Set flex grow weight so `obj` expands to consume remaining container space.

#### `lvgl_grid_set`

```euphoria
public function lvgl_grid_set(atom obj, sequence col_specs, sequence row_specs)
```

Configure CSS-style Grid tracks on `obj` from Euphoria integer sequences
(e.g. `lvgl_grid_set(panel, {lvgl_fr(1), lvgl_fr(2)}, {lvgl_grid_content()})`).
Returns `0` on success, negative on error.

#### `lvgl_grid_cell`

```euphoria
public procedure lvgl_grid_cell(atom obj, integer col_pos, integer row_pos, integer col_span = 1, integer row_span = 1, integer col_align = GRID_ALIGN_STRETCH, integer row_align = GRID_ALIGN_CENTER)
```

Place `obj` into a Grid cell `(col_pos, row_pos)` (0-based) with optional spans and alignment.

## `style.e`

**Layer 2 — Styling API** (`namespace lvgl_style`).

Padding, margin, RGB colors, border, radius, opacity, font size (Montserrat
12–24 px), and shadow helpers with clean dark-theme palette constants.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `COLOR_BG_DARK` | `#181B22` | Dark theme window background (`#181B22`). |
| `COLOR_SURFACE` | `#232833` | Dark theme elevated card surface (`#232833`). |
| `COLOR_BORDER` | `#343B4A` | Subtle dark border (`#343B4A`). |
| `COLOR_TEXT` | `#E6EAF2` | Primary readable text on dark background (`#E6EAF2`). |
| `COLOR_MUTED` | `#9AA4B8` | Muted secondary label text (`#9AA4B8`). |
| `COLOR_PRIMARY` | `#3B82F6` | Primary accent blue (`#3B82F6`). |
| `COLOR_SUCCESS` | `#10B981` | Success green (`#10B981`). |
| `COLOR_WARNING` | `#F59E0B` | Warning amber (`#F59E0B`). |
| `COLOR_DANGER` | `#EF4444` | Danger red (`#EF4444`). |
| `OPA_COVER` | `255` | Full opacity (`255`). |
| `OPA_TRANSP` | `0` | Fully transparent (`0`). |

### Routines

#### `lvgl_rgb`

```euphoria
public function lvgl_rgb(integer r, integer g, integer b)
```

Pack 8-bit `r`, `g`, `b` channels into a `0xRRGGBB` color integer.

#### `lvgl_pad_all`

```euphoria
public procedure lvgl_pad_all(atom obj, integer pad)
```

Set uniform padding on all four sides (pixels).

#### `lvgl_pad`

```euphoria
public procedure lvgl_pad(atom obj, integer top, integer right, integer bottom, integer left)
```

Set individual padding `(top, right, bottom, left)` in pixels.

#### `lvgl_pad_gap`

```euphoria
public procedure lvgl_pad_gap(atom obj, integer row_gap, integer col_gap = -1)
```

Set row and column gap spacing between children (Flexbox / Grid).

#### `lvgl_margin_all`

```euphoria
public procedure lvgl_margin_all(atom obj, integer margin)
```

Set uniform outer margin on all four sides.

#### `lvgl_margin`

```euphoria
public procedure lvgl_margin(atom obj, integer top, integer right, integer bottom, integer left)
```

Set individual outer margin `(top, right, bottom, left)`.

#### `lvgl_bg_color`

```euphoria
public procedure lvgl_bg_color(atom obj, atom rgb, integer opa = 255)
```

Set background color (`0xRRGGBB`) and opacity (`0..255`).

#### `lvgl_text_color`

```euphoria
public procedure lvgl_text_color(atom obj, atom rgb)
```

Set foreground text color (`0xRRGGBB`).

#### `lvgl_border`

```euphoria
public procedure lvgl_border(atom obj, integer width, atom rgb = COLOR_BORDER, integer opa = 255)
```

Set border width, color (`0xRRGGBB`), and opacity (`0..255`).

#### `lvgl_radius`

```euphoria
public procedure lvgl_radius(atom obj, integer radius)
```

Set corner radius in pixels.

#### `lvgl_opa`

```euphoria
public procedure lvgl_opa(atom obj, integer opa)
```

Set overall widget opacity (`0..255`).

#### `lvgl_font_size`

```euphoria
public procedure lvgl_font_size(atom obj, integer px)
```

Set Montserrat font size (`12`, `14`, `16`, `18`, `20`, or `24` px).

#### `lvgl_shadow`

```euphoria
public procedure lvgl_shadow(atom obj, integer width, integer ofs_x = 0, integer ofs_y = 2, atom rgb = #000000, integer opa = 96)
```

Set drop shadow parameters on `obj`.

## `ui.e`

**Layer 1 — Simple Declarative UI API** (`namespace lvgl_ui`).

Designed for maximum simplicity and rapid prototyping with **zero** raw C
pointers, **zero** `call_back()` trampolines, and sensible dark-theme
defaults (padding, gaps, surface cards, typography).

Widgets are referenced by small positive integer IDs (`1, 2, 3, ...`) and
events invoke plain Euphoria procedures `procedure handler(integer id)`.
A complete interactive GUI app fits in ~20 lines.

Example:
```euphoria
include ext/lvgl/lvgl.e
integer status, count = 0
procedure on_click(integer id)
    count += 1
    ui_set_text(status, sprintf("Clicks: %d", {count}))
end procedure
integer win = ui_window("Demo", 420, 260)
integer col = ui_vbox(win, 10)
ui_title(col, "Hello, Threaded Euphoria!")
status = ui_label(col, "Clicks: 0")
ui_button(col, "Click me", routine_id("on_click"))
ui_run()
```

### Routines

#### `ui_window`

```euphoria
public function ui_window(sequence title = "Euphoria App", integer width = 800, integer height = 600, integer dark = 1)
```

Create and initialize the main application window with dark-theme defaults,
clean padding, and vertical flex flow.

Returns: window container ID (`>= 1`), or `0` on initialization error.

#### `ui_vbox`

```euphoria
public function ui_vbox(integer parent = 0, integer gap = 8, integer pad = 0)
```

Create a vertical layout box (`parent = 0` places inside the main window).

#### `ui_hbox`

```euphoria
public function ui_hbox(integer parent = 0, integer gap = 8, integer pad = 0)
```

Create a horizontal layout box (`parent = 0` places inside the main window).

#### `ui_card`

```euphoria
public function ui_card(integer parent = 0, integer pad = 14, integer gap = 8)
```

Create a rounded surface card container with padding and vertical layout.

#### `ui_title`

```euphoria
public function ui_title(integer parent, sequence text, integer size = 20)
```

Create a larger heading label (default 20 px).

#### `ui_label`

```euphoria
public function ui_label(integer parent, sequence text, integer size = 14, integer color = -1)
```

Create a text label (`color = -1` uses the active theme text color).

#### `ui_on_click`

```euphoria
public procedure ui_on_click(integer id, integer rid)
```

Attach a click handler `procedure handler(integer id)` to a widget.

#### `ui_on_change`

```euphoria
public procedure ui_on_change(integer id, integer rid)
```

Attach a change handler `procedure handler(integer id)` to a widget.

#### `ui_button`

```euphoria
public function ui_button(integer parent, sequence text, integer on_click_rid = -1)
```

Create a clickable button with optional click handler `routine_id`.

#### `ui_input`

```euphoria
public function ui_input(integer parent, sequence placeholder = "", integer password = 0, integer on_change_rid = -1)
```

Create a single-line text input box with placeholder and optional password masking.

#### `ui_checkbox`

```euphoria
public function ui_checkbox(integer parent, sequence text, integer checked = 0, integer on_change_rid = -1)
```

Create a checkbox with label text and initial checked state.

#### `ui_switch`

```euphoria
public function ui_switch(integer parent, integer checked = 0, integer on_change_rid = -1)
```

Create a toggle switch with initial checked state.

#### `ui_slider`

```euphoria
public function ui_slider(integer parent, integer min_val = 0, integer max_val = 100, integer value = 0, integer on_change_rid = -1)
```

Create a slider spanning `[min_val, max_val]`.

#### `ui_progress`

```euphoria
public function ui_progress(integer parent, integer value = 0, integer max_val = 100)
```

Create a progress bar with value in `[0, max_val]`.

#### `ui_dropdown`

```euphoria
public function ui_dropdown(integer parent, sequence options, integer selected = 1, integer on_change_rid = -1)
```

Create a dropdown menu from a sequence of option strings.
`selected` is **1-based** (Euphoria style).

#### `ui_tabs`

```euphoria
public function ui_tabs(integer parent, sequence tab_names)
```

Create a tabbed view from `tab_names` (e.g. `{"Overview", "Logs"}`).
Returns a sequence of tab container IDs matching `tab_names`.

#### `ui_alert`

```euphoria
public procedure ui_alert(sequence title, sequence body, sequence ok_text = "OK")
```

Show a simple modal alert dialog with an optional OK button.

#### `ui_set_text`

```euphoria
public procedure ui_set_text(integer id, sequence text)
```

Update text on a label, button, input, or checkbox.

#### `ui_get_text`

```euphoria
public function ui_get_text(integer id)
```

Read text from a label, button, input, or selected dropdown item.

#### `ui_set_value`

```euphoria
public procedure ui_set_value(integer id, integer value)
```

Set numeric value on a slider, progress bar, or dropdown (1-based index).

#### `ui_get_value`

```euphoria
public function ui_get_value(integer id)
```

Get numeric value from a slider, progress bar, or dropdown (1-based index).

#### `ui_set_checked`

```euphoria
public procedure ui_set_checked(integer id, integer checked)
```

Set checked state (`1`/`0`) on a checkbox or switch.

#### `ui_is_checked`

```euphoria
public function ui_is_checked(integer id)
```

Return `1` if a checkbox or switch is checked, `0` otherwise.

#### `ui_set_enabled`

```euphoria
public procedure ui_set_enabled(integer id, integer enabled)
```

Enable (`1`) or disable (`0`) a widget.

#### `ui_set_visible`

```euphoria
public procedure ui_set_visible(integer id, integer visible)
```

Show (`1`) or hide (`0`) a widget.

#### `ui_post`

```euphoria
public function ui_post(atom chan_ui, object payload)
```

Thread-safe: send a message from any worker thread to the UI loop and wake it.

#### `ui_quit`

```euphoria
public procedure ui_quit()
```

Request the UI loop to exit cleanly.

#### `ui_step`

```euphoria
public function ui_step(atom chan_ui = 0, integer on_msg_rid = -1, integer wait_ms = 16)
```

Process one UI iteration (channel messages, widget events, SDL/LVGL tick).
Returns `1` while running, `0` when closing.

#### `ui_run`

```euphoria
public procedure ui_run(atom chan_ui = 0, integer on_msg_rid = -1, integer max_frames = 0)
```

Run the main UI event loop until window close, `ui_quit()`, or `max_frames`
(`0` = unlimited). Automatically shuts down LVGL/SDL3 on exit.

## `widgets.e`

**Layer 2 — Widgets & Lifecycle API** (`namespace lvgl_widgets`).

Exposes detailed control over lifecycle, theme, screens, containers, and all
widgets while abstracting away raw C string allocations (`allocate_string`,
`free`, `peek_string`).

Indices in this layer are **0-based** to match LVGL documentation. For a
declarative, minimal-boilerplate API, use `ui.e` instead.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `LABEL_LONG_WRAP` | `0` | Wrap text onto multiple lines. |
| `LABEL_LONG_DOTS` | `1` | Replace overflow text with ellipsis (`...`). |
| `LABEL_LONG_SCROLL` | `2` | Scroll text back and forth horizontally. |
| `LABEL_LONG_SCROLL_CIRC` | `3` | Scroll text circularly. |
| `LABEL_LONG_CLIP` | `4` | Clip text at widget boundary. |
| `CHART_TYPE_NONE` | `0` | Empty chart (no series rendered). |
| `CHART_TYPE_LINE` | `1` | Line chart. |
| `CHART_TYPE_BAR` | `2` | Bar chart. |
| `CHART_TYPE_SCATTER` | `3` | Scatter plot chart. |

### Routines

#### `lvgl_version`

```euphoria
public function lvgl_version()
```

Return the `eu-lvgl` version string.

#### `lvgl_engine_version`

```euphoria
public function lvgl_engine_version()
```

Return the embedded LVGL version string (e.g. `"9.6.1"`).

#### `lvgl_sdl_version`

```euphoria
public function lvgl_sdl_version()
```

Return the embedded SDL3 version integer (`MAJOR*1000000 + MINOR*1000 + PATCH`).

#### `lvgl_last_error`

```euphoria
public function lvgl_last_error()
```

Return the last error message recorded on the calling thread.

#### `lvgl_init`

```euphoria
public function lvgl_init(sequence title = "eu-lvgl", integer width = 800, integer height = 600, integer dark_mode = 1)
```

Initialize SDL3 video, register the thread-safe wake event, create the window,
and initialize LVGL 9.x with dark or light theme.

Returns: `0` on success, negative on failure (check `lvgl_last_error()`).

#### `lvgl_step`

```euphoria
public function lvgl_step(integer max_wait_ms = 16)
```

Process LVGL timers/rendering and wait up to `max_wait_ms` for SDL events.
Returns `1` while running, `0` after quit request or shutdown.

#### `lvgl_wake`

```euphoria
public function lvgl_wake()
```

Thread-safe wake signal to break `lvgl_step()` out of its wait immediately.
Safe to call before init, concurrently from workers, and after shutdown.

#### `lvgl_request_quit`

```euphoria
public procedure lvgl_request_quit()
```

Request the event loop to stop cleanly on the next iteration.

#### `lvgl_is_running`

```euphoria
public function lvgl_is_running()
```

Return `1` while the UI runtime is active, `0` otherwise.

#### `lvgl_window_size`

```euphoria
public function lvgl_window_size()
```

Return the current window size as `{width, height}`.

#### `lvgl_set_window_title`

```euphoria
public procedure lvgl_set_window_title(sequence title)
```

Update the window title bar text.

#### `lvgl_set_theme`

```euphoria
public procedure lvgl_set_theme(integer dark_mode = 1, atom primary_rgb = 0, atom secondary_rgb = 0)
```

Switch between dark (`1`) and light (`0`) theme with optional RGB accent colors (`0` = default).

#### `lvgl_shutdown`

```euphoria
public procedure lvgl_shutdown()
```

Tear down LVGL, destroy SDL resources, and quit video cleanly. Safe to call multiple times.

#### `lvgl_screen_active`

```euphoria
public function lvgl_screen_active()
```

Return the currently active screen object.

#### `lvgl_screen_create`

```euphoria
public function lvgl_screen_create()
```

Create a new detached screen object.

#### `lvgl_screen_load`

```euphoria
public procedure lvgl_screen_load(atom scr)
```

Load `scr` as the active screen.

#### `lvgl_obj_create`

```euphoria
public function lvgl_obj_create(atom parent = 0)
```

Create a base LVGL object inside `parent` (`0` = active screen).

#### `lvgl_panel_create`

```euphoria
public function lvgl_panel_create(atom parent = 0)
```

Create a transparent, borderless container panel inside `parent` (`0` = active screen).

#### `lvgl_obj_delete`

```euphoria
public procedure lvgl_obj_delete(atom obj)
```

Delete an object and all its descendants.

#### `lvgl_obj_clean`

```euphoria
public procedure lvgl_obj_clean(atom obj)
```

Remove all children from `obj` while keeping `obj` itself.

#### `lvgl_obj_set_enabled`

```euphoria
public procedure lvgl_obj_set_enabled(atom obj, integer enabled)
```

Enable (`1`) or disable (`0`) interaction on `obj`.

#### `lvgl_obj_is_enabled`

```euphoria
public function lvgl_obj_is_enabled(atom obj)
```

Return `1` if `obj` is enabled, `0` otherwise.

#### `lvgl_obj_set_visible`

```euphoria
public procedure lvgl_obj_set_visible(atom obj, integer visible)
```

Show (`1`) or hide (`0`) `obj`.

#### `lvgl_obj_is_visible`

```euphoria
public function lvgl_obj_is_visible(atom obj)
```

Return `1` if `obj` is visible, `0` otherwise.

#### `lvgl_obj_set_checked`

```euphoria
public procedure lvgl_obj_set_checked(atom obj, integer checked)
```

Set checked state (`1`/`0`) on `obj`.

#### `lvgl_obj_is_checked`

```euphoria
public function lvgl_obj_is_checked(atom obj)
```

Return `1` if `obj` is checked, `0` otherwise.

#### `lvgl_obj_set_clickable`

```euphoria
public procedure lvgl_obj_set_clickable(atom obj, integer clickable)
```

Enable or disable clicking on `obj`.

#### `lvgl_obj_set_scrollable`

```euphoria
public procedure lvgl_obj_set_scrollable(atom obj, integer scrollable)
```

Enable or disable scrolling on `obj`.

#### `lvgl_obj_child_count`

```euphoria
public function lvgl_obj_child_count(atom obj)
```

Return the number of direct children of `obj`.

#### `lvgl_obj_child`

```euphoria
public function lvgl_obj_child(atom obj, integer index)
```

Return the 0-based child at `index` inside `obj`.

#### `lvgl_group_add`

```euphoria
public procedure lvgl_group_add(atom obj)
```

Add `obj` to the default keyboard focus group (`Tab` / `Shift+Tab`).

#### `lvgl_focus_next`

```euphoria
public procedure lvgl_focus_next()
```

Move keyboard focus to the next object in the default group.

#### `lvgl_focus_prev`

```euphoria
public procedure lvgl_focus_prev()
```

Move keyboard focus to the previous object in the default group.

#### `lvgl_label_create`

```euphoria
public function lvgl_label_create(atom parent = 0, sequence text = "")
```

Create a text label inside `parent` (`0` = active screen).

#### `lvgl_label_set_text`

```euphoria
public procedure lvgl_label_set_text(atom lbl, sequence text)
```

Set the UTF-8 text of a label.

#### `lvgl_label_get_text`

```euphoria
public function lvgl_label_get_text(atom lbl)
```

Get the UTF-8 text of a label.

#### `lvgl_label_set_long_mode`

```euphoria
public procedure lvgl_label_set_long_mode(atom lbl, integer mode)
```

Set long-text wrapping/scrolling mode (`LABEL_LONG_*`).

#### `lvgl_button_create`

```euphoria
public function lvgl_button_create(atom parent = 0, sequence text = "")
```

Create a clickable button with an optional centered caption.

#### `lvgl_button_set_text`

```euphoria
public procedure lvgl_button_set_text(atom btn, sequence text)
```

Set a button's caption text.

#### `lvgl_button_get_text`

```euphoria
public function lvgl_button_get_text(atom btn)
```

Get a button's caption text.

#### `lvgl_textarea_create`

```euphoria
public function lvgl_textarea_create(atom parent = 0, sequence placeholder = "", integer one_line = 1)
```

Create a single-line or multi-line text input widget.

#### `lvgl_textarea_set_text`

```euphoria
public procedure lvgl_textarea_set_text(atom ta, sequence text)
```

Set the text content of a text area.

#### `lvgl_textarea_get_text`

```euphoria
public function lvgl_textarea_get_text(atom ta)
```

Get the text content of a text area.

#### `lvgl_textarea_set_placeholder`

```euphoria
public procedure lvgl_textarea_set_placeholder(atom ta, sequence placeholder)
```

Set placeholder hint text for a text area.

#### `lvgl_textarea_set_password_mode`

```euphoria
public procedure lvgl_textarea_set_password_mode(atom ta, integer enabled)
```

Enable (`1`) or disable (`0`) masked password entry.

#### `lvgl_textarea_set_max_length`

```euphoria
public procedure lvgl_textarea_set_max_length(atom ta, integer max_len)
```

Limit maximum character count in a text area (`0` = unlimited).

#### `lvgl_textarea_set_accepted_chars`

```euphoria
public procedure lvgl_textarea_set_accepted_chars(atom ta, sequence chars)
```

Restrict accepted characters in a text area (e.g. `"0123456789.-"`).

#### `lvgl_checkbox_create`

```euphoria
public function lvgl_checkbox_create(atom parent = 0, sequence text = "")
```

Create a checkbox with label text.

#### `lvgl_checkbox_set_text`

```euphoria
public procedure lvgl_checkbox_set_text(atom cb, sequence text)
```

Update a checkbox's label text.

#### `lvgl_checkbox_is_checked`

```euphoria
public function lvgl_checkbox_is_checked(atom cb)
```

Return `1` if the checkbox is checked, `0` otherwise.

#### `lvgl_checkbox_set_checked`

```euphoria
public procedure lvgl_checkbox_set_checked(atom cb, integer checked)
```

Set checkbox checked state (`1`/`0`).

#### `lvgl_switch_create`

```euphoria
public function lvgl_switch_create(atom parent = 0)
```

Create a toggle switch widget.

#### `lvgl_switch_is_checked`

```euphoria
public function lvgl_switch_is_checked(atom sw)
```

Return `1` if the switch is on, `0` otherwise.

#### `lvgl_switch_set_checked`

```euphoria
public procedure lvgl_switch_set_checked(atom sw, integer checked)
```

Set switch state (`1`/`0`).

#### `lvgl_slider_create`

```euphoria
public function lvgl_slider_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
```

Create a slider widget with range `[min_val, max_val]` and initial `val`.

#### `lvgl_slider_set_value`

```euphoria
public procedure lvgl_slider_set_value(atom slider, integer val, integer anim = 0)
```

Set a slider's value (optionally animated).

#### `lvgl_slider_get_value`

```euphoria
public function lvgl_slider_get_value(atom slider)
```

Get a slider's current integer value.

#### `lvgl_slider_set_range`

```euphoria
public procedure lvgl_slider_set_range(atom slider, integer min_val, integer max_val)
```

Change a slider's min/max range.

#### `lvgl_bar_create`

```euphoria
public function lvgl_bar_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
```

Create a progress bar with range `[min_val, max_val]` and initial `val`.

#### `lvgl_bar_set_value`

```euphoria
public procedure lvgl_bar_set_value(atom bar, integer val, integer anim = 0)
```

Set a progress bar's value (optionally animated).

#### `lvgl_bar_get_value`

```euphoria
public function lvgl_bar_get_value(atom bar)
```

Get a progress bar's current value.

#### `lvgl_bar_set_range`

```euphoria
public procedure lvgl_bar_set_range(atom bar, integer min_val, integer max_val)
```

Change a progress bar's min/max range.

#### `lvgl_dropdown_create`

```euphoria
public function lvgl_dropdown_create(atom parent = 0, object options = {})
```

Create a dropdown menu. `options` accepts either a sequence of strings
(`{"One", "Two"}`) or a newline-delimited string (`"One\nTwo"`).

#### `lvgl_dropdown_set_options`

```euphoria
public procedure lvgl_dropdown_set_options(atom dd, object options)
```

Replace dropdown options (sequence of strings or newline-delimited string).

#### `lvgl_dropdown_set_selected`

```euphoria
public procedure lvgl_dropdown_set_selected(atom dd, integer index)
```

Select dropdown option by 0-based `index`.

#### `lvgl_dropdown_get_selected`

```euphoria
public function lvgl_dropdown_get_selected(atom dd)
```

Return the 0-based index of the selected dropdown option.

#### `lvgl_dropdown_get_selected_text`

```euphoria
public function lvgl_dropdown_get_selected_text(atom dd)
```

Return the text label of the selected dropdown option.

#### `lvgl_list_create`

```euphoria
public function lvgl_list_create(atom parent = 0)
```

Create a scrollable vertical list container.

#### `lvgl_list_add_text`

```euphoria
public function lvgl_list_add_text(atom list, sequence text)
```

Append a section header label to `list`.

#### `lvgl_list_add_button`

```euphoria
public function lvgl_list_add_button(atom list, sequence text)
```

Append a clickable button item to `list`.

#### `lvgl_list_get_button_text`

```euphoria
public function lvgl_list_get_button_text(atom list, atom btn)
```

Return the caption text of a list button item.

#### `lvgl_table_create`

```euphoria
public function lvgl_table_create(atom parent = 0, integer rows = 1, integer cols = 1)
```

Create a table with `rows` rows and `cols` columns.

#### `lvgl_table_set_size`

```euphoria
public procedure lvgl_table_set_size(atom table, integer rows, integer cols)
```

Resize a table's row and column counts.

#### `lvgl_table_set_cell`

```euphoria
public procedure lvgl_table_set_cell(atom table, integer row, integer col, sequence text)
```

Set the UTF-8 text of cell `(row, col)` (0-based indices).

#### `lvgl_table_get_cell`

```euphoria
public function lvgl_table_get_cell(atom table, integer row, integer col)
```

Get the UTF-8 text of cell `(row, col)` (0-based indices).

#### `lvgl_table_set_col_width`

```euphoria
public procedure lvgl_table_set_col_width(atom table, integer col, integer width)
```

Set width in pixels for column `col` (0-based).

#### `lvgl_chart_create`

```euphoria
public function lvgl_chart_create(atom parent = 0, integer chart_type = CHART_TYPE_LINE, integer point_count = 20)
```

Create a chart widget (`CHART_TYPE_LINE`, `CHART_TYPE_BAR`, `CHART_TYPE_SCATTER`).

#### `lvgl_chart_set_range`

```euphoria
public procedure lvgl_chart_set_range(atom chart, integer min_val, integer max_val)
```

Set the primary Y-axis range `[min_val, max_val]`.

#### `lvgl_chart_add_series`

```euphoria
public function lvgl_chart_add_series(atom chart, atom color_rgb)
```

Add a colored data series (`0xRRGGBB`) to a chart.

#### `lvgl_chart_set_next_value`

```euphoria
public procedure lvgl_chart_set_next_value(atom chart, atom series, integer val)
```

Append the next integer sample to `series`.

#### `lvgl_chart_refresh`

```euphoria
public procedure lvgl_chart_refresh(atom chart)
```

Refresh chart rendering after updating series values.

#### `lvgl_tabview_create`

```euphoria
public function lvgl_tabview_create(atom parent = 0)
```

Create a tabbed view container.

#### `lvgl_tabview_add_tab`

```euphoria
public function lvgl_tabview_add_tab(atom tv, sequence name)
```

Add a named tab page to a tabview and return its content container.

#### `lvgl_tabview_set_active`

```euphoria
public procedure lvgl_tabview_set_active(atom tv, integer index, integer anim = 0)
```

Select the active tab by 0-based `index`.

#### `lvgl_tabview_get_active`

```euphoria
public function lvgl_tabview_get_active(atom tv)
```

Return the 0-based index of the active tab.

#### `lvgl_msgbox_create`

```euphoria
public function lvgl_msgbox_create(sequence title, sequence body, integer add_close_btn = 1)
```

Create a modal message box with optional close button.

#### `lvgl_msgbox_add_button`

```euphoria
public function lvgl_msgbox_add_button(atom mbox, sequence text)
```

Add a footer action button to a message box.

#### `lvgl_msgbox_close`

```euphoria
public procedure lvgl_msgbox_close(atom mbox)
```

Close and destroy a message box.

#### `lvgl_spinner_create`

```euphoria
public function lvgl_spinner_create(atom parent = 0, integer spin_time_ms = 1000, integer arc_deg = 60)
```

Create an animated loading spinner.

#### `lvgl_arc_create`

```euphoria
public function lvgl_arc_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
```

Create a circular arc gauge/control with range `[min_val, max_val]`.

#### `lvgl_arc_set_value`

```euphoria
public procedure lvgl_arc_set_value(atom arc, integer val)
```

Set an arc's value.

#### `lvgl_arc_get_value`

```euphoria
public function lvgl_arc_get_value(atom arc)
```

Get an arc's value.

## `loader.e`

**Low-Level FFI Loader & Raw Bindings** (`namespace eulvgl_loader`).

Handles zero-config native library discovery (`<eu_root>/lib/`, `$EUDIR/lib/`,
`./lib/`, then OS fallback — never calls `SetDllDirectoryW`), defines portable
cross-architecture C types (`EU_C_HANDLE`), and binds all 131 flat C shim
functions exported by `libeulvgl.so` / `eulvgl.dll`.

Application code should normally `include ext/lvgl/lvgl.e` (or `ui.e`)
instead of calling symbols in this module directly.

### Variables

| Name | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `eulvgl_dll` | `atom` | `0` | Cached native library handle (`libeulvgl.so` / `eulvgl.dll`). |

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `EU_C_HANDLE` | `C_POINTER / C_UINT` | Pointer-width opaque handle type (`uintptr_t`, 64-bit on `BITS64`). Pointer-width opaque handle type (`uintptr_t`, 32-bit on `BITS32`). |
| `C_VERSION` | — | Version & Diagnostics |
| `C_LVGL_VERSION` | — | — |
| `C_SDL_VERSION` | — | — |
| `C_LAST_ERROR` | — | — |
| `C_INIT` | — | Lifecycle |
| `C_STEP` | — | — |
| `C_WAKE` | — | — |
| `C_REQUEST_QUIT` | — | — |
| `C_IS_RUNNING` | — | — |
| `C_WINDOW_WIDTH` | — | — |
| `C_WINDOW_HEIGHT` | — | — |
| `C_SET_WINDOW_TITLE` | — | — |
| `C_SET_THEME` | — | — |
| `C_SHUTDOWN` | — | — |
| `C_SCREEN_ACTIVE` | — | Screens, Containers & Generic Object Ops |
| `C_SCREEN_CREATE` | — | — |
| `C_SCREEN_LOAD` | — | — |
| `C_OBJ_CREATE` | — | — |
| `C_PANEL_CREATE` | — | — |
| `C_OBJ_DELETE` | — | — |
| `C_OBJ_CLEAN` | — | — |
| `C_OBJ_SET_ENABLED` | — | — |
| `C_OBJ_IS_ENABLED` | — | — |
| `C_OBJ_SET_VISIBLE` | — | — |
| `C_OBJ_IS_VISIBLE` | — | — |
| `C_OBJ_SET_CHECKED` | — | — |
| `C_OBJ_IS_CHECKED` | — | — |
| `C_OBJ_SET_CLICKABLE` | — | — |
| `C_OBJ_SET_SCROLLABLE` | — | — |
| `C_OBJ_GET_CHILD_COUNT` | — | — |
| `C_OBJ_GET_CHILD` | — | — |
| `C_GROUP_ADD` | — | — |
| `C_FOCUS_NEXT` | — | — |
| `C_FOCUS_PREV` | — | — |
| `C_LABEL_CREATE` | — | Label |
| `C_LABEL_SET_TEXT` | — | — |
| `C_LABEL_GET_TEXT` | — | — |
| `C_LABEL_SET_LONG_MODE` | — | — |
| `C_BUTTON_CREATE` | — | Button |
| `C_BUTTON_SET_TEXT` | — | — |
| `C_BUTTON_GET_TEXT` | — | — |
| `C_TEXTAREA_CREATE` | — | TextArea |
| `C_TEXTAREA_SET_TEXT` | — | — |
| `C_TEXTAREA_GET_TEXT` | — | — |
| `C_TEXTAREA_SET_PLACEHOLDER` | — | — |
| `C_TEXTAREA_SET_PASSWORD` | — | — |
| `C_TEXTAREA_SET_MAX_LENGTH` | — | — |
| `C_TEXTAREA_SET_ACCEPTED` | — | — |
| `C_CHECKBOX_CREATE` | — | Checkbox |
| `C_CHECKBOX_SET_TEXT` | — | — |
| `C_CHECKBOX_IS_CHECKED` | — | — |
| `C_CHECKBOX_SET_CHECKED` | — | — |
| `C_SWITCH_CREATE` | — | Switch |
| `C_SWITCH_IS_CHECKED` | — | — |
| `C_SWITCH_SET_CHECKED` | — | — |
| `C_SLIDER_CREATE` | — | Slider |
| `C_SLIDER_SET_VALUE` | — | — |
| `C_SLIDER_GET_VALUE` | — | — |
| `C_SLIDER_SET_RANGE` | — | — |
| `C_BAR_CREATE` | — | Bar |
| `C_BAR_SET_VALUE` | — | — |
| `C_BAR_GET_VALUE` | — | — |
| `C_BAR_SET_RANGE` | — | — |
| `C_DROPDOWN_CREATE` | — | Dropdown |
| `C_DROPDOWN_SET_OPTIONS` | — | — |
| `C_DROPDOWN_SET_SELECTED` | — | — |
| `C_DROPDOWN_GET_SELECTED` | — | — |
| `C_DROPDOWN_GET_SEL_TEXT` | — | — |
| `C_LIST_CREATE` | — | List |
| `C_LIST_ADD_TEXT` | — | — |
| `C_LIST_ADD_BUTTON` | — | — |
| `C_LIST_GET_BUTTON_TEXT` | — | — |
| `C_TABLE_CREATE` | — | Table |
| `C_TABLE_SET_SIZE` | — | — |
| `C_TABLE_SET_CELL` | — | — |
| `C_TABLE_GET_CELL` | — | — |
| `C_TABLE_SET_COL_WIDTH` | — | — |
| `C_CHART_CREATE` | — | Chart |
| `C_CHART_SET_RANGE` | — | — |
| `C_CHART_ADD_SERIES` | — | — |
| `C_CHART_SET_NEXT_VALUE` | — | — |
| `C_CHART_REFRESH` | — | — |
| `C_TABVIEW_CREATE` | — | TabView |
| `C_TABVIEW_ADD_TAB` | — | — |
| `C_TABVIEW_SET_ACTIVE` | — | — |
| `C_TABVIEW_GET_ACTIVE` | — | — |
| `C_MSGBOX_CREATE` | — | MsgBox |
| `C_MSGBOX_ADD_BUTTON` | — | — |
| `C_MSGBOX_CLOSE` | — | — |
| `C_SPINNER_CREATE` | — | Spinner & Arc |
| `C_ARC_CREATE` | — | — |
| `C_ARC_SET_VALUE` | — | — |
| `C_ARC_GET_VALUE` | — | — |
| `C_SIZE_PERCENT` | — | Geometry, Flexbox & Grid |
| `C_SIZE_CONTENT` | — | — |
| `C_GRID_FR` | — | — |
| `C_GRID_CONTENT` | — | — |
| `C_OBJ_SET_SIZE` | — | — |
| `C_OBJ_SET_WIDTH` | — | — |
| `C_OBJ_SET_HEIGHT` | — | — |
| `C_OBJ_GET_WIDTH` | — | — |
| `C_OBJ_GET_HEIGHT` | — | — |
| `C_OBJ_GET_X` | — | — |
| `C_OBJ_GET_Y` | — | — |
| `C_OBJ_SET_POS` | — | — |
| `C_OBJ_CENTER` | — | — |
| `C_OBJ_ALIGN` | — | — |
| `C_OBJ_SET_FLEX_FLOW` | — | — |
| `C_OBJ_SET_FLEX_ALIGN` | — | — |
| `C_OBJ_SET_FLEX_GROW` | — | — |
| `C_OBJ_SET_GRID` | — | — |
| `C_OBJ_SET_GRID_CELL` | — | — |
| `C_OBJ_SET_PAD_ALL` | — | Styling |
| `C_OBJ_SET_PAD` | — | — |
| `C_OBJ_SET_PAD_GAP` | — | — |
| `C_OBJ_SET_MARGIN_ALL` | — | — |
| `C_OBJ_SET_MARGIN` | — | — |
| `C_OBJ_SET_BG_COLOR` | — | — |
| `C_OBJ_SET_TEXT_COLOR` | — | — |
| `C_OBJ_SET_BORDER` | — | — |
| `C_OBJ_SET_RADIUS` | — | — |
| `C_OBJ_SET_OPA` | — | — |
| `C_OBJ_SET_FONT_SIZE` | — | — |
| `C_OBJ_SET_SHADOW` | — | — |
| `C_ON_EVENT` | — | Events |
| `C_OFF_EVENT` | — | — |
| `C_BIND_EVENT` | — | — |
| `C_POLL_EVENT` | — | — |
| `C_EVENT_OBJ` | — | — |
| `C_EVENT_CODE` | — | — |
| `C_EVENT_TAG` | — | — |

### Routines

#### `load_ext_library`

```euphoria
public function load_ext_library(sequence candidates, sequence display_name)
```

Locate and open a shared library using the canonical zero-config Bundle search
order (`<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
Never calls `SetDllDirectoryW`.

Parameters:
- `candidates`: sequence of library filenames to try.
- `display_name`: human-readable package label (reserved for diagnostics).

Returns:
Non-zero `open_dll()` handle on success, or `0` if not found.

#### `c_sym`

```euphoria
public function c_sym(sequence name)
```

Apply the `'+'` `cdecl` symbol prefix automatically on Windows 32-bit builds (`[EINS-002]`).

Parameters:
- `name`: bare exported C symbol name.

Returns:
`"+" & name` on Windows 32-bit, or `name` unchanged on all other targets.

#### `make_c_callback`

```euphoria
public function make_c_callback(integer rid)
```

Create a portable C callback address from a Euphoria routine ID.
Uses `{'+', rid}` (`cdecl`) automatically on Windows 32-bit (`[EINS-002]`).

Parameters:
- `rid`: Euphoria routine ID returned by `routine_id()`.

Returns:
Callable C function pointer address.

#### `get_eulvgl_dll`

```euphoria
public function get_eulvgl_dll()
```

Lazily load and return the native `eu-lvgl` shared library handle.
Aborts with a clear message on `stderr` if the library cannot be found.

Returns:
Non-zero `open_dll()` handle.

#### `lv_bind_func`

```euphoria
public function lv_bind_func(sequence name, sequence args, atom ret)
```

Bind a C function exported by `eulvgl` using portable `cdecl` naming.

#### `lv_bind_proc`

```euphoria
public function lv_bind_proc(sequence name, sequence args)
```

Bind a C procedure (void return) exported by `eulvgl` using portable `cdecl` naming.

#### `lv_c_str`

```euphoria
public function lv_c_str(atom ptr)
```

Safely convert a C `const char*` address into a Euphoria string (`""` for NULL).
