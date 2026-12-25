# eu-lvgl — API Reference

> Auto-generated from `--**` docstrings in `include/ext/lvgl/` by `gen_ext_docs.py`.

## Modules

| Module | Summary | Exports |
| :--- | :--- | :--- |
| [`lvgl.e`](#lvgle) | **eu-lvgl** — Official GUI extension for **Threaded Euphoria**, built on | entrypoint / re-exports |
| [`events.e`](#eventse) | **Layer 2 — Events & Thread Bridge API** (`namespace lvgl_events`). | 8 routines, 11 constants |
| [`layout.e`](#layoute) | **Layer 2 — Layout API** (`namespace lvgl_layout`). | 17 routines, 27 constants |
| [`style.e`](#stylee) | **Layer 2 — Styling API** (`namespace lvgl_style`). | 17 routines, 34 constants |
| [`ui.e`](#uie) | **Layer 1 — Simple Declarative UI API** (`namespace lvgl_ui`). | 34 routines, 0 constants |
| [`widgets.e`](#widgetse) | **Layer 2 — Widgets & Lifecycle API** (`namespace lvgl_widgets`). | 102 routines, 11 constants |
| [`loader.e`](#loadere) | **Internal / Low-Level FFI Layer** (`namespace eulvgl_loader`). | 7 routines, 145 constants, 1 variable |

## `lvgl.e`

**eu-lvgl** — Official GUI extension for **Threaded Euphoria**, built on
**LVGL v9.6.1** (MIT) over a slim static **SDL3 3.4.22** (zlib) backend.

Including `ext/lvgl/lvgl.e` re-exports both API layers through one entry point:

- **Layer 1 — Simple Declarative API (`ui.e`):** recommended for most apps.
  Exposes small integer widget IDs (`1, 2, 3, ...`), dark-theme defaults with
  padding/gaps/rounded cards, 1-based dropdown/tab indices, polymorphic
  `ui_set_*` / `ui_get_*` helpers, and zero `call_back()` boilerplate
  (`ui_window`, `ui_vbox`, `ui_hbox`, `ui_card`, `ui_title`, `ui_label`,
  `ui_button`, `ui_input`, `ui_checkbox`, `ui_switch`, `ui_slider`,
  `ui_progress`, `ui_dropdown`, `ui_tabs`, `ui_alert`, `ui_on_click`,
  `ui_on_change`, `ui_post`, `ui_step`, `ui_run`, `ui_quit`).
- **Layer 2 — Full API (`widgets.e`, `layout.e`, `style.e`, `events.e`):**
  granular control over lifecycle, theme, screens, containers, tables, charts,
  lists, message boxes, spinners, arcs, Flexbox/Grid (using plain Euphoria
  sequences), RGB styling, fonts (Montserrat 12–24 px), polled event queue,
  optional direct C callbacks (`lvgl_on_event`), and `std/thread.e` channel
  bridge (`lvgl_post`, `lvgl_try_post`, `lvgl_run_loop`).

Note: `loader.e` is the internal FFI layer used by the modules above.

Quick Start:
```euphoria
include ext/lvgl/lvgl.e

integer lbl, count = 0
procedure on_click(integer id)
    count += 1
    ui_set_text(lbl, sprintf("Clicked %d time(s)", {count}))
end procedure

integer win = ui_window("Hello", 420, 240)
integer card = ui_card(win)
ui_title(card, "eu-lvgl")
lbl = ui_label(card, "Ready.")
{} = ui_button(card, "Click me", routine_id("on_click"))
ui_run()
```

## `events.e`

**Layer 2 — Events & Thread Bridge API** (`namespace lvgl_events`).

Provides two event delivery models:
1. **Built-in polled queue (recommended):** `lvgl_bind_event()` + `lvgl_poll_event()`
   with zero C callbacks or `call_back()` trampolines.
2. **Direct C callback:** `lvgl_on_event()` (automatically applies `'+'` `cdecl`
   on Windows 32-bit; requires a Euphoria **`function`** returning `0`).

Also provides the `std/thread.e` channel bridge (`lvgl_post()`, `lvgl_try_post()`,
`lvgl_drain_channel()`, `lvgl_run_loop()`). Worker threads must **never** call
widget APIs directly; send messages over a channel via `lvgl_post()` so the
main thread applies UI updates safely.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `EVENT_ALL` | `0` | Subscribe to all event types on a widget. |
| `EVENT_PRESSED` | `1` | Pointer button pressed down on widget. |
| `EVENT_RELEASED` | `2` | Pointer button released. |
| `EVENT_CLICKED` | `3` | Short press and release click. |
| `EVENT_LONG_PRESSED` | `4` | Press held past long-press threshold. |
| `EVENT_VALUE_CHANGED` | `5` | Widget value, text, checked state, or selection changed. |
| `EVENT_READY` | `6` | Input confirmed (e.g. Enter pressed in a single-line TextArea). |
| `EVENT_CANCEL` | `7` | Action cancelled (e.g. Escape key pressed). |
| `EVENT_FOCUSED` | `8` | Widget gained keyboard/input focus. |
| `EVENT_DEFOCUSED` | `9` | Widget lost keyboard/input focus. |
| `EVENT_DELETE` | `10` | Widget is being deleted (emitted right before memory is freed). |

### Routines

#### `lvgl_bind_event`

```euphoria
public function lvgl_bind_event(atom obj, integer event_code, atom tag = 0)
```

Subscribe a widget to `event_code` using the built-in zero-callback event queue.
The subscription is cleaned up automatically when the widget is deleted.

Parameters:
- `obj`: widget handle.
- `event_code`: one of `EVENT_*` (e.g. `EVENT_CLICKED`, `EVENT_VALUE_CHANGED`).
- `tag`: optional integer/atom identifier echoed back by `lvgl_poll_event()` (default `0`).

Returns:
Positive registration ID (`>= 1`) suitable for `lvgl_off_event()`, or `0` on failure.

Example:
```euphoria
integer reg = lvgl_bind_event(btn, EVENT_CLICKED, 1)
```

#### `lvgl_poll_event`

```euphoria
public function lvgl_poll_event()
```

Pop the next event from the built-in event queue (non-blocking).

Returns:
Empty sequence `{}` when no events are pending, or a 3-element sequence
`{obj, event_code, tag}`.

Example:
```euphoria
sequence ev = lvgl_poll_event()
if length(ev) = 3 and ev[2] = EVENT_CLICKED then
    printf(1, "Clicked tag=%d\n", {ev[3]})
end if
```

#### `lvgl_on_event`

```euphoria
public function lvgl_on_event(atom obj, integer event_code, integer rid, atom user_data = 0)
```

Register a direct Euphoria callback on `obj`.
Because Euphoria's `call_back()` does not accept procedures, `rid` **must**
refer to a **`function`** with signature:
`function handler(atom obj, integer code, atom user_data)` returning `0`.
On Windows 32-bit, `'+'` (`cdecl`) is applied automatically (`[EINS-002]`).

Parameters:
- `obj`: widget handle.
- `event_code`: one of `EVENT_*`.
- `rid`: `routine_id()` of a Euphoria **function** taking 3 arguments.
- `user_data`: optional atom passed through to the callback (default `0`).

Returns:
Positive registration ID (`>= 1`) suitable for `lvgl_off_event()`, or `0` on failure.

Example:
```euphoria
function on_btn(atom obj, integer code, atom tag)
    printf(1, "Event %d on tag %d\n", {code, tag})
    return 0
end function
integer reg = lvgl_on_event(btn, EVENT_CLICKED, routine_id("on_btn"), 42)
```

#### `lvgl_off_event`

```euphoria
public procedure lvgl_off_event(integer reg_id)
```

Remove an event subscription previously created by `lvgl_bind_event()` or
`lvgl_on_event()`.

Parameters:
- `reg_id`: registration ID returned by `lvgl_bind_event()` or `lvgl_on_event()`.

#### `lvgl_post`

```euphoria
public function lvgl_post(atom chan_ui, object payload)
```

Thread-safe blocking send: push `payload` to `chan_ui` and immediately wake
the main UI event loop via `lvgl_wake()`.

Parameters:
- `chan_ui`: `std/thread.e` channel handle created by `chan_create()`.
- `payload`: any Euphoria object (integer, atom, string, sequence).

Returns:
`CHAN_OK` (`1`) on success, or `CHAN_CLOSED` (`-1`) if the channel was closed.

Example:
```euphoria
{} = lvgl_post(ch_ui, {"progress", 75})
```

#### `lvgl_try_post`

```euphoria
public function lvgl_try_post(atom chan_ui, object payload)
```

Thread-safe non-blocking send: enqueue `payload` if space is available and
wake the UI event loop. Ideal for high-frequency worker updates with backpressure.

Parameters:
- `chan_ui`: `std/thread.e` channel handle created by `chan_create()`.
- `payload`: any Euphoria object.

Returns:
`CHAN_OK` (`1`) if enqueued, `CHAN_FULL` (`0`) if full, or `CHAN_CLOSED` (`-1`) if closed.

#### `lvgl_drain_channel`

```euphoria
public procedure lvgl_drain_channel(atom chan_ui, integer on_message_rid)
```

Drain all currently queued messages from `chan_ui` without blocking and pass
each message to `on_message_rid(msg)`. Stops cleanly when empty or closed.

Parameters:
- `chan_ui`: `std/thread.e` channel handle (`0` is a safe no-op).
- `on_message_rid`: `routine_id()` of `procedure handler(object msg)` (`-1` is a safe no-op).

#### `lvgl_run_loop`

```euphoria
public procedure lvgl_run_loop(atom chan_ui = 0, integer on_message_rid = -1, integer max_wait_ms = 16, integer on_event_rid = -1, integer max_frames = 0)
```

Run the event-driven Layer 2 main loop until the window is closed,
`lvgl_request_quit()` is called, or `max_frames` is reached.
Does **not** call `lvgl_shutdown()` automatically — call it after this loop exits.

Parameters:
- `chan_ui`: optional `std/thread.e` channel handle for worker -> UI messages (default `0`).
- `on_message_rid`: optional `routine_id()` of `procedure on_msg(object msg)` (default `-1`).
- `max_wait_ms`: max milliseconds to sleep in `SDL_WaitEventTimeout()` (default `16`).
- `on_event_rid`: optional `routine_id()` of `procedure on_ev(atom obj, integer code, atom tag)` (default `-1`).
- `max_frames`: stop after N frames when `> 0` (useful for headless CI tests; default `0` = unlimited).

Example:
```euphoria
lvgl_run_loop(ch_ui, routine_id("on_worker_msg"), 16, routine_id("on_ui_event"))
lvgl_shutdown()
```

## `layout.e`

**Layer 2 — Layout API** (`namespace lvgl_layout`).

Geometry, alignment, Flexbox, and CSS-style Grid helpers. Accepts plain
Euphoria sequences for Grid tracks (no raw C array allocation or `poke4()`
required). Grid row/column positions are **0-based** to match LVGL docs.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `FLEX_ROW` | `0` | Horizontal Flexbox row (`left -> right`). |
| `FLEX_COLUMN` | `1` | Vertical Flexbox column (`top -> bottom`). |
| `FLEX_ROW_WRAP` | `2` | Horizontal Flexbox row that wraps onto additional lines. |
| `FLEX_COLUMN_WRAP` | `3` | Vertical Flexbox column that wraps onto additional columns. |
| `FLEX_ALIGN_START` | `0` | Pack Flexbox items at the start of the axis. |
| `FLEX_ALIGN_END` | `1` | Pack Flexbox items at the end of the axis. |
| `FLEX_ALIGN_CENTER` | `2` | Center Flexbox items along the axis. |
| `FLEX_ALIGN_SPACE_EVENLY` | `3` | Distribute equal space around and between Flexbox items. |
| `FLEX_ALIGN_SPACE_AROUND` | `4` | Distribute equal half-space at container edges and full space between items. |
| `FLEX_ALIGN_SPACE_BETWEEN` | `5` | Push first/last items to container edges and space remaining items evenly. |
| `GRID_ALIGN_START` | `0` | Align Grid item at the start of its track. |
| `GRID_ALIGN_CENTER` | `1` | Center Grid item within its track. |
| `GRID_ALIGN_END` | `2` | Align Grid item at the end of its track. |
| `GRID_ALIGN_STRETCH` | `3` | Stretch Grid item to fill its track. |
| `GRID_ALIGN_SPACE_EVENLY` | `4` | Distribute Grid tracks evenly. |
| `GRID_ALIGN_SPACE_AROUND` | `5` | Distribute Grid tracks with half-space at edges. |
| `GRID_ALIGN_SPACE_BETWEEN` | `6` | Distribute Grid tracks edge to edge. |
| `ALIGN_DEFAULT` | `0` | Default LVGL alignment (`top-left` inside content area). |
| `ALIGN_TOP_LEFT` | `1` | Align to parent's top-left corner. |
| `ALIGN_TOP_MID` | `2` | Align to parent's top edge, horizontally centered. |
| `ALIGN_TOP_RIGHT` | `3` | Align to parent's top-right corner. |
| `ALIGN_BOTTOM_LEFT` | `4` | Align to parent's bottom-left corner. |
| `ALIGN_BOTTOM_MID` | `5` | Align to parent's bottom edge, horizontally centered. |
| `ALIGN_BOTTOM_RIGHT` | `6` | Align to parent's bottom-right corner. |
| `ALIGN_LEFT_MID` | `7` | Align to parent's left edge, vertically centered. |
| `ALIGN_RIGHT_MID` | `8` | Align to parent's right edge, vertically centered. |
| `ALIGN_CENTER` | `9` | Center both horizontally and vertically inside parent. |

### Routines

#### `lvgl_pct`

```euphoria
public function lvgl_pct(integer pct)
```

Convert a percentage (`0..100`) into an LVGL percentage coordinate value.

Parameters:
- `pct`: percentage of parent size (e.g. `100` for full width/height).

Returns:
Encoded LVGL coordinate integer suitable for `lvgl_set_size()`, `lvgl_set_width()`, or `lvgl_set_height()`.

Example:
```euphoria
lvgl_set_size(panel, lvgl_pct(100), lvgl_content())
```

#### `lvgl_content`

```euphoria
public function lvgl_content()
```

Return the LVGL `SIZE_CONTENT` automatic sizing sentinel so a widget shrinks
or expands to fit its children or text.

Returns:
Encoded LVGL coordinate integer.

#### `lvgl_fr`

```euphoria
public function lvgl_fr(integer weight = 1)
```

Create a proportional Grid track unit (equivalent to CSS `fr`).

Parameters:
- `weight`: relative share of remaining Grid space (default `1`).

Returns:
Encoded Grid track descriptor integer for `lvgl_grid_set()`.

Example:
```euphoria
{} = lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(2)}, {lvgl_grid_content()})
```

#### `lvgl_grid_content`

```euphoria
public function lvgl_grid_content()
```

Return a Grid track descriptor that fits the largest cell content in that row/column.

Returns:
Encoded Grid track descriptor integer for `lvgl_grid_set()`.

#### `lvgl_set_size`

```euphoria
public procedure lvgl_set_size(atom obj, integer w, integer h)
```

Set both width and height of a widget.

Parameters:
- `obj`: widget handle.
- `w`: width in pixels, `lvgl_pct(n)`, or `lvgl_content()`.
- `h`: height in pixels, `lvgl_pct(n)`, or `lvgl_content()`.

#### `lvgl_set_width`

```euphoria
public procedure lvgl_set_width(atom obj, integer w)
```

Set widget width.

Parameters:
- `obj`: widget handle.
- `w`: width in pixels, `lvgl_pct(n)`, or `lvgl_content()`.

#### `lvgl_set_height`

```euphoria
public procedure lvgl_set_height(atom obj, integer h)
```

Set widget height.

Parameters:
- `obj`: widget handle.
- `h`: height in pixels, `lvgl_pct(n)`, or `lvgl_content()`.

#### `lvgl_get_size`

```euphoria
public function lvgl_get_size(atom obj)
```

Query the computed size of a widget.

Parameters:
- `obj`: widget handle.

Returns:
2-element sequence `{width, height}` in pixels.

#### `lvgl_get_pos`

```euphoria
public function lvgl_get_pos(atom obj)
```

Query the position of a widget relative to its parent.

Parameters:
- `obj`: widget handle.

Returns:
2-element sequence `{x, y}` in pixels.

#### `lvgl_set_pos`

```euphoria
public procedure lvgl_set_pos(atom obj, integer x, integer y)
```

Move a widget to explicit coordinates relative to its parent (ignored when
managed by Flexbox or Grid).

Parameters:
- `obj`: widget handle.
- `x`: horizontal offset in pixels.
- `y`: vertical offset in pixels.

#### `lvgl_center`

```euphoria
public procedure lvgl_center(atom obj)
```

Center a widget both horizontally and vertically inside its parent.

Parameters:
- `obj`: widget handle.

#### `lvgl_align`

```euphoria
public procedure lvgl_align(atom obj, integer align, integer x_ofs = 0, integer y_ofs = 0)
```

Align a widget relative to its parent using an `ALIGN_*` constant.

Parameters:
- `obj`: widget handle.
- `align`: alignment constant (`ALIGN_TOP_LEFT` .. `ALIGN_CENTER`).
- `x_ofs`: optional horizontal shift in pixels (default `0`).
- `y_ofs`: optional vertical shift in pixels (default `0`).

#### `lvgl_flex_flow`

```euphoria
public procedure lvgl_flex_flow(atom obj, integer flow)
```

Enable Flexbox layout on a container with the given flow direction.

Parameters:
- `obj`: container widget handle.
- `flow`: `FLEX_ROW`, `FLEX_COLUMN`, `FLEX_ROW_WRAP`, or `FLEX_COLUMN_WRAP`.

#### `lvgl_flex_align`

```euphoria
public procedure lvgl_flex_align(atom obj, integer main_place = FLEX_ALIGN_START, integer cross_place = FLEX_ALIGN_START, integer track_cross = FLEX_ALIGN_START)
```

Configure Flexbox main-axis, cross-axis, and multi-track alignment.

Parameters:
- `obj`: container widget handle.
- `main_place`: placement along main axis (`FLEX_ALIGN_*`, default `FLEX_ALIGN_START`).
- `cross_place`: placement along cross axis (default `FLEX_ALIGN_START`).
- `track_cross`: placement of wrapped tracks (default `FLEX_ALIGN_START`).

#### `lvgl_flex_grow`

```euphoria
public procedure lvgl_flex_grow(atom obj, integer grow = 1)
```

Set a child's Flexbox grow factor so it expands to fill remaining space.

Parameters:
- `obj`: child widget handle.
- `grow`: relative grow weight (`0` disables growing, default `1`).

#### `lvgl_grid_set`

```euphoria
public function lvgl_grid_set(atom obj, sequence col_specs, sequence row_specs)
```

Configure CSS-style Grid tracks on a container from Euphoria integer sequences.
Track descriptor memory is copied into C and freed automatically when the
container is deleted.

Parameters:
- `obj`: container widget handle.
- `col_specs`: non-empty sequence of column sizes (pixels, `lvgl_fr(n)`, or `lvgl_grid_content()`).
- `row_specs`: non-empty sequence of row sizes (pixels, `lvgl_fr(n)`, or `lvgl_grid_content()`).

Returns:
`0` on success, `-1` if either track list is empty or allocation failed.

Example:
```euphoria
{} = lvgl_grid_set(grid, {120, lvgl_fr(1)}, {lvgl_grid_content(), lvgl_fr(1)})
```

#### `lvgl_grid_cell`

```euphoria
public procedure lvgl_grid_cell(atom obj, integer col_pos, integer row_pos, integer col_span = 1, integer row_span = 1, integer col_align = GRID_ALIGN_STRETCH, integer row_align = GRID_ALIGN_CENTER)
```

Place a child widget into a Grid cell `(col_pos, row_pos)`.

Parameters:
- `obj`: child widget handle.
- `col_pos`: 0-based column index.
- `row_pos`: 0-based row index.
- `col_span`: number of columns to span (default `1`).
- `row_span`: number of rows to span (default `1`).
- `col_align`: horizontal alignment inside cell (`GRID_ALIGN_*`, default `GRID_ALIGN_STRETCH`).
- `row_align`: vertical alignment inside cell (`GRID_ALIGN_*`, default `GRID_ALIGN_CENTER`).

## `style.e`

**Layer 2 — Styling API** (`namespace lvgl_style`).

Padding, margin, RGB colors (`0xRRGGBB`), border, corner radius, opacity,
Montserrat font sizes (`12..24` px), and drop shadows, plus ready-to-use
dark-theme palette constants.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `THEME_DEFAULT` | `0` | Built-in default LVGL-inspired desktop theme. |
| `THEME_FLUENT` | `1` | Windows 11 Fluent-inspired preset (subtle borders, `#0067C0`/`#60CDFF`). |
| `THEME_ADWAITA` | `2` | Linux/GTK Adwaita-inspired preset (rounded 8 px controls, `#3584E4`). |
| `THEME_NORD` | `3` | Arctic slate Nord palette preset. |
| `THEME_DRACULA` | `4` | Vibrant Dracula dark/light palette preset. |
| `THEME_AUTO` | `5` | Automatically picks `THEME_FLUENT` on Windows and `THEME_ADWAITA` on Linux. |
| `THEME_TOK_DARK` | `0` | Token: dark mode flag (`1` = dark, `0` = light). |
| `THEME_TOK_BG` | `1` | Token: window background color (`0xRRGGBB`). |
| `THEME_TOK_SURFACE` | `2` | Token: card / input / table surface color (`0xRRGGBB`). |
| `THEME_TOK_SURFACE_ALT` | `3` | Token: secondary surface / disabled button / bar track color (`0xRRGGBB`). |
| `THEME_TOK_HOVER` | `4` | Token: hover highlight background (`0xRRGGBB`). |
| `THEME_TOK_PRESSED` | `5` | Token: pressed control background (`0xRRGGBB`). |
| `THEME_TOK_BORDER` | `6` | Token: border color (`0xRRGGBB`). |
| `THEME_TOK_TEXT` | `7` | Token: primary foreground text color (`0xRRGGBB`). |
| `THEME_TOK_MUTED` | `8` | Token: muted/secondary text color (`0xRRGGBB`). |
| `THEME_TOK_PRIMARY` | `9` | Token: primary accent color (`0xRRGGBB`). |
| `THEME_TOK_PRIMARY_HOVER` | `10` | Token: primary accent hover color (`0xRRGGBB`). |
| `THEME_TOK_SECONDARY` | `11` | Token: secondary accent color (`0xRRGGBB`). |
| `THEME_TOK_PRIMARY_TEXT` | `12` | Token: text color drawn on top of primary buttons (`0xRRGGBB`). |
| `THEME_TOK_RADIUS` | `13` | Token: default corner radius in pixels (`0..48`). |
| `THEME_TOK_BORDER_WIDTH` | `14` | Token: default border width in pixels (`0..8`). |
| `THEME_TOK_PAD` | `15` | Token: default control padding in pixels (`0..40`). |
| `THEME_TOK_FONT_SIZE` | `16` | Token: default Montserrat font size (`12`, `14`, `16`, `18`, `20`, or `24`). |
| `COLOR_BG_DARK` | `#181B22` | Dark theme window background (`#181B22`). |
| `COLOR_SURFACE` | `#232833` | Dark theme elevated card surface (`#232833`). |
| `COLOR_BORDER` | `#343B4A` | Subtle dark border color (`#343B4A`). |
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

Pack 8-bit red, green, and blue channels into a `0xRRGGBB` color integer.

Parameters:
- `r`: red channel (`0..255`).
- `g`: green channel (`0..255`).
- `b`: blue channel (`0..255`).

Returns:
Packed 24-bit `0xRRGGBB` integer suitable for `lvgl_bg_color()`, `lvgl_text_color()`, etc.

Example:
```euphoria
lvgl_bg_color(card, lvgl_rgb(35, 40, 51), OPA_COVER)
```

#### `lvgl_pad_all`

```euphoria
public procedure lvgl_pad_all(atom obj, integer pad)
```

Set uniform inner padding on all four sides of a widget.

Parameters:
- `obj`: widget handle.
- `pad`: padding in pixels.

#### `lvgl_pad`

```euphoria
public procedure lvgl_pad(atom obj, integer top, integer right, integer bottom, integer left)
```

Set individual inner padding on each side of a widget.

Parameters:
- `obj`: widget handle.
- `top`: top padding in pixels.
- `right`: right padding in pixels.
- `bottom`: bottom padding in pixels.
- `left`: left padding in pixels.

#### `lvgl_pad_gap`

```euphoria
public procedure lvgl_pad_gap(atom obj, integer row_gap, integer col_gap = -1)
```

Set row and column gap spacing between children in Flexbox or Grid layouts.

Parameters:
- `obj`: container widget handle.
- `row_gap`: vertical gap between rows/children in pixels.
- `col_gap`: horizontal gap between columns/children in pixels (defaults to `row_gap` when `< 0`).

#### `lvgl_margin_all`

```euphoria
public procedure lvgl_margin_all(atom obj, integer margin)
```

Set uniform outer margin on all four sides of a widget.

Parameters:
- `obj`: widget handle.
- `margin`: margin in pixels.

#### `lvgl_margin`

```euphoria
public procedure lvgl_margin(atom obj, integer top, integer right, integer bottom, integer left)
```

Set individual outer margins on each side of a widget.

Parameters:
- `obj`: widget handle.
- `top`: top margin in pixels.
- `right`: right margin in pixels.
- `bottom`: bottom margin in pixels.
- `left`: left margin in pixels.

#### `lvgl_bg_color`

```euphoria
public procedure lvgl_bg_color(atom obj, atom rgb, integer opa = 255)
```

Set widget background color and opacity.

Parameters:
- `obj`: widget handle.
- `rgb`: 24-bit color (`0xRRGGBB`, e.g. `COLOR_SURFACE` or `lvgl_rgb(35, 40, 51)`).
- `opa`: background opacity `0..255` (default `255` / `OPA_COVER`).

#### `lvgl_text_color`

```euphoria
public procedure lvgl_text_color(atom obj, atom rgb)
```

Set foreground text color.

Parameters:
- `obj`: widget handle.
- `rgb`: 24-bit color (`0xRRGGBB`, e.g. `COLOR_TEXT`).

#### `lvgl_border`

```euphoria
public procedure lvgl_border(atom obj, integer width, atom rgb = COLOR_BORDER, integer opa = 255)
```

Set border width, color, and opacity.

Parameters:
- `obj`: widget handle.
- `width`: border thickness in pixels (`0` hides border).
- `rgb`: border color (`0xRRGGBB`, default `COLOR_BORDER`).
- `opa`: border opacity `0..255` (default `255`).

#### `lvgl_radius`

```euphoria
public procedure lvgl_radius(atom obj, integer radius)
```

Set corner rounding radius in pixels.

Parameters:
- `obj`: widget handle.
- `radius`: radius in pixels (`0` for sharp corners).

#### `lvgl_opa`

```euphoria
public procedure lvgl_opa(atom obj, integer opa)
```

Set overall widget opacity (affects background, border, and children).

Parameters:
- `obj`: widget handle.
- `opa`: opacity `0..255` (`0` = invisible, `255` = opaque).

#### `lvgl_font_size`

```euphoria
public procedure lvgl_font_size(atom obj, integer px)
```

Select the built-in Montserrat font closest to `px`.
Embedded sizes: `12`, `14` (default), `16`, `18`, `20`, and `24` px.

Parameters:
- `obj`: widget handle (typically a label, title, or container).
- `px`: desired font size in pixels.

#### `lvgl_shadow`

```euphoria
public procedure lvgl_shadow(atom obj, integer width, integer ofs_x = 0, integer ofs_y = 2, atom rgb = #000000, integer opa = 96)
```

Configure a drop shadow under a widget.

Parameters:
- `obj`: widget handle.
- `width`: blur spread width in pixels (`0` disables shadow).
- `ofs_x`: horizontal shadow offset in pixels (default `0`).
- `ofs_y`: vertical shadow offset in pixels (default `2`).
- `rgb`: shadow color (`0xRRGGBB`, default `#000000`).
- `opa`: shadow opacity `0..255` (default `96`).

#### `lvgl_set_preset_theme`

```euphoria
public procedure lvgl_set_preset_theme(integer preset_id, integer dark_mode = 1)
```

Switch the active theme to a built-in desktop preset and immediately refresh
all existing widgets on the active screen.

Parameters:
- `preset_id`: one of `THEME_DEFAULT`, `THEME_FLUENT`, `THEME_ADWAITA`, `THEME_NORD`, `THEME_DRACULA`, or `THEME_AUTO`.
- `dark_mode`: `1` for dark variant (default), `0` for light variant.

Example:
```euphoria
lvgl_set_preset_theme(THEME_AUTO, 1)
```

#### `lvgl_theme_set_token`

```euphoria
public procedure lvgl_theme_set_token(integer token_id, atom value)
```

Stage a single theme token value (`THEME_TOK_*`). Call `lvgl_theme_apply()`
after updating one or more tokens to refresh the UI.

Parameters:
- `token_id`: one of `THEME_TOK_*`.
- `value`: `0xRRGGBB` color integer or numeric metric (px / flag).

#### `lvgl_theme_apply`

```euphoria
public procedure lvgl_theme_apply()
```

Commit staged theme tokens and dynamically refresh the active screen and all
existing widgets.

#### `lvgl_load_theme_file`

```euphoria
public function lvgl_load_theme_file(sequence path)
```

Load a custom plain-text `.theme` file (`key = value` pairs, `#` comments,
`#RRGGBB` / `0xRRGGBB` hex colors, integer sizes) and apply it dynamically.
Unknown keys and blank/comment lines are safely ignored.

Supported keys: `base` (`default`/`fluent`/`adwaita`/`nord`/`dracula`/`auto`),
`dark`, `bg`, `surface`, `surface_alt`, `hover`, `pressed`, `border`, `text`,
`muted`, `primary`, `primary_hover`, `secondary`, `primary_text`, `radius`,
`border_width`, `pad`, `font_size`.

Parameters:
- `path`: filesystem path to the `.theme` file.

Returns:
`1` if the file was loaded and applied successfully, `0` if it could not be opened.

Example:
```euphoria
if lvgl_load_theme_file("demo/ext/lvgl/themes/cyber_amber.theme") = 0 then
    puts(2, "Failed to load theme file\n")
end if
```

## `ui.e`

**Layer 1 — Simple Declarative UI API** (`namespace lvgl_ui`).

Designed for maximum simplicity and a minimal learning curve:
- **No raw C pointers** (widgets are small positive integer IDs: `1, 2, 3, ...`)
- **No `call_back()` trampolines** (handlers are plain `procedure handler(integer id)`)
- **1-based indices** for `ui_dropdown()` and `ui_tabs()` (Euphoria style)
- **Dark theme defaults** with clean padding, gaps, and rounded cards
- **Polymorphic helpers** (`ui_set_text`/`ui_get_text`, `ui_set_value`/`ui_get_value`,
  `ui_set_checked`/`ui_is_checked`)

Example:
```euphoria
include ext/lvgl/lvgl.e

integer status, count = 0
procedure on_click(integer id)
    count += 1
    ui_set_text(status, sprintf("Clicks: %d", {count}))
end procedure

integer win = ui_window("Demo", 420, 260)
integer card = ui_card(win)
ui_title(card, "Hello, Threaded Euphoria!")
status = ui_label(card, "Clicks: 0")
{} = ui_button(card, "Click me", routine_id("on_click"))
ui_run()
```

### Routines

#### `ui_window`

```euphoria
public function ui_window(sequence title = "Euphoria App", integer width = 800, integer height = 600, integer dark = 1)
```

Create and initialize the main application window with dark-theme defaults,
`16 px` padding, `10 px` spacing, and vertical Flexbox flow.

Parameters:
- `title`: window title bar text (default `"Euphoria App"`).
- `width`: initial window width in pixels (default `800`).
- `height`: initial window height in pixels (default `600`).
- `dark`: `1` for dark theme (default), `0` for light theme.

Returns:
Window container ID (`>= 1`), or `0` if initialization failed (inspect `lvgl_last_error()`).

Example:
```euphoria
integer win = ui_window("My App", 640, 480)
```

#### `ui_set_theme`

```euphoria
public procedure ui_set_theme(object preset = "auto", object mode = "dark")
```

Switch the active theme dynamically using a preset name (or `THEME_*` constant)
and mode (`"dark"` / `"light"` or `1` / `0`).

Parameters:
- `preset`: `"auto"` (Fluent on Windows, Adwaita on Linux), `"default"`, `"fluent"`, `"adwaita"`, `"nord"`, `"dracula"`, or a `THEME_*` integer constant.
- `mode`: `"dark"` / `1` (default) or `"light"` / `0`.

Example:
```euphoria
ui_set_theme("fluent", "dark")
ui_set_theme("adwaita", "light")
```

#### `ui_load_theme`

```euphoria
public function ui_load_theme(sequence path)
```

Load and apply a custom external `.theme` file dynamically.

Parameters:
- `path`: path to a plain-text `.theme` file (`key = value`).

Returns:
`1` on success, `0` if the file could not be read.

Example:
```euphoria
{} = ui_load_theme("demo/ext/lvgl/themes/cyber_amber.theme")
```

#### `ui_set_resize_mode`

```euphoria
public procedure ui_set_resize_mode(object mode)
```

Choose whether window borders redraw continuously while dragging (`"realtime"`,
default) or only after releasing the mouse (`"deferred"`).

Parameters:
- `mode`: `"realtime"` / `RESIZE_REALTIME` (`1`, default) or `"deferred"` / `RESIZE_DEFERRED` (`0`).

Example:
```euphoria
ui_set_resize_mode("realtime")
ui_set_resize_mode("deferred")
```

#### `ui_get_resize_mode`

```euphoria
public function ui_get_resize_mode()
```

Query the active window resize redraw mode.

Returns:
`RESIZE_REALTIME` (`1`) or `RESIZE_DEFERRED` (`0`).

#### `ui_vbox`

```euphoria
public function ui_vbox(integer parent = 0, integer gap = 8, integer pad = 0)
```

Create a transparent vertical layout box (stacks children top to bottom).

Parameters:
- `parent`: parent container ID (`0` places inside the main window).
- `gap`: vertical spacing between children in pixels (default `8`).
- `pad`: inner padding in pixels (default `0`).

Returns:
Container widget ID (`>= 1`).

#### `ui_hbox`

```euphoria
public function ui_hbox(integer parent = 0, integer gap = 8, integer pad = 0)
```

Create a transparent horizontal layout box (places children left to right).

Parameters:
- `parent`: parent container ID (`0` places inside the main window).
- `gap`: horizontal spacing between children in pixels (default `8`).
- `pad`: inner padding in pixels (default `0`).

Returns:
Container widget ID (`>= 1`).

#### `ui_card`

```euphoria
public function ui_card(integer parent = 0, integer pad = 14, integer gap = 8)
```

Create a rounded elevated card container with vertical layout, subtle border,
and padding — ideal for grouping related controls.

Parameters:
- `parent`: parent container ID (`0` places inside the main window).
- `pad`: inner padding in pixels (default `14`).
- `gap`: spacing between children in pixels (default `8`).

Returns:
Card container widget ID (`>= 1`).

#### `ui_title`

```euphoria
public function ui_title(integer parent, sequence text, integer size = 20)
```

Create a larger heading text label.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `text`: UTF-8 heading text.
- `size`: font size in pixels (`12..24`, default `20`).

Returns:
Label widget ID (`>= 1`).

#### `ui_label`

```euphoria
public function ui_label(integer parent, sequence text, integer size = 14, integer color = -1)
```

Create a text label.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `text`: UTF-8 text to display.
- `size`: font size in pixels (`12..24`, default `14`).
- `color`: optional `0xRRGGBB` color (`-1` uses active theme default).

Returns:
Label widget ID (`>= 1`).

#### `ui_on_click`

```euphoria
public procedure ui_on_click(integer id, integer rid)
```

Attach or replace a click handler on a widget (no `call_back()` required).

Parameters:
- `id`: widget ID returned by `ui_button()` (or another clickable control).
- `rid`: `routine_id()` of `procedure handler(integer id)`.

#### `ui_on_change`

```euphoria
public procedure ui_on_change(integer id, integer rid)
```

Attach or replace a value-change handler on a widget (input, checkbox,
switch, slider, or dropdown).

Parameters:
- `id`: widget ID.
- `rid`: `routine_id()` of `procedure handler(integer id)`.

#### `ui_code_editor`

```euphoria
public function ui_code_editor(integer parent = 0, sequence text = "", integer readonly = 0, integer height = 240, integer on_change_rid = -1)
```

Create a multi-line monospace code editor with synchronized line numbers.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `text`: initial UTF-8 code content (default `""`).
- `readonly`: `1` for read-only viewing, `0` for editing (default `0`).
- `height`: editor height in pixels (default `240`).
- `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Code editor widget ID (`>= 1`).

#### `ui_button`

```euphoria
public function ui_button(integer parent, sequence text, integer on_click_rid = -1)
```

Create a clickable button with an optional click handler.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `text`: button caption text.
- `on_click_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Button widget ID (`>= 1`).

Example:
```euphoria
integer btn = ui_button(card, "Save", routine_id("on_save"))
```

#### `ui_input`

```euphoria
public function ui_input(integer parent, sequence placeholder = "", integer password = 0, integer on_change_rid = -1)
```

Create a single-line text input box (full parent width).

Parameters:
- `parent`: parent container ID (`0` = main window).
- `placeholder`: hint text shown when empty (default `""`).
- `password`: `1` to mask entered characters, `0` for plain text (default `0`).
- `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Input widget ID (`>= 1`).

#### `ui_checkbox`

```euphoria
public function ui_checkbox(integer parent, sequence text, integer checked = 0, integer on_change_rid = -1)
```

Create a labeled checkbox.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `text`: label displayed beside the checkbox.
- `checked`: initial state (`1` = checked, `0` = unchecked, default `0`).
- `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Checkbox widget ID (`>= 1`).

#### `ui_switch`

```euphoria
public function ui_switch(integer parent, integer checked = 0, integer on_change_rid = -1)
```

Create an on/off toggle switch.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `checked`: initial state (`1` = on, `0` = off, default `0`).
- `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Switch widget ID (`>= 1`).

#### `ui_slider`

```euphoria
public function ui_slider(integer parent, integer min_val = 0, integer max_val = 100, integer value = 0, integer on_change_rid = -1)
```

Create a horizontal numeric slider (full parent width).

Parameters:
- `parent`: parent container ID (`0` = main window).
- `min_val`: minimum integer value (default `0`).
- `max_val`: maximum integer value (default `100`).
- `value`: initial value (default `0`).
- `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Slider widget ID (`>= 1`).

#### `ui_progress`

```euphoria
public function ui_progress(integer parent, integer value = 0, integer max_val = 100)
```

Create a horizontal progress bar (`0..max_val`, full parent width).

Parameters:
- `parent`: parent container ID (`0` = main window).
- `value`: initial progress value (default `0`).
- `max_val`: maximum value (default `100`).

Returns:
Progress bar widget ID (`>= 1`).

#### `ui_dropdown`

```euphoria
public function ui_dropdown(integer parent, sequence options, integer selected = 1, integer on_change_rid = -1)
```

Create a dropdown menu from a sequence of option strings.
Selection index is **1-based** (Euphoria style).

Parameters:
- `parent`: parent container ID (`0` = main window).
- `options`: sequence of UTF-8 strings (e.g. `{"Low", "Medium", "High"}`).
- `selected`: 1-based initial selected index (default `1`).
- `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).

Returns:
Dropdown widget ID (`>= 1`).

Example:
```euphoria
integer dd = ui_dropdown(card, {"Alpha", "Beta", "Gamma"}, 2)
-- ui_get_value(dd) -> 2, ui_get_text(dd) -> "Beta"
```

#### `ui_tabs`

```euphoria
public function ui_tabs(integer parent, sequence tab_names)
```

Create a tabbed view container with named pages.

Parameters:
- `parent`: parent container ID (`0` = main window).
- `tab_names`: sequence of tab titles (e.g. `{"General", "Logs"}`).

Returns:
Sequence of tab page container IDs in the same order as `tab_names` (`tabs[1]`, `tabs[2]`, ...).

Example:
```euphoria
sequence tabs = ui_tabs(win, {"Main", "Settings"})
{} = ui_label(tabs[1], "Home content")
{} = ui_label(tabs[2], "Options here")
```

#### `ui_alert`

```euphoria
public procedure ui_alert(sequence title, sequence body, sequence ok_text = "OK")
```

Display a simple modal alert dialog with an optional footer button and close icon.

Parameters:
- `title`: dialog header title.
- `body`: dialog message body text.
- `ok_text`: footer button label (default `"OK"`; `""` omits footer button).

#### `ui_set_text`

```euphoria
public procedure ui_set_text(integer id, sequence text)
```

Update text on a label, title, button, input, or checkbox.

Parameters:
- `id`: widget ID.
- `text`: new UTF-8 string.

#### `ui_get_text`

```euphoria
public function ui_get_text(integer id)
```

Read text from a label, title, button, input, or the selected dropdown option.

Parameters:
- `id`: widget ID.

Returns:
UTF-8 string, or `""` for invalid/unsupported widget IDs.

#### `ui_set_value`

```euphoria
public procedure ui_set_value(integer id, integer value)
```

Set the numeric value on a slider, progress bar, or dropdown (1-based index).

Parameters:
- `id`: widget ID.
- `value`: new integer value (1-based for dropdowns).

#### `ui_get_value`

```euphoria
public function ui_get_value(integer id)
```

Read the numeric value from a slider, progress bar, or dropdown (1-based index).

Parameters:
- `id`: widget ID.

Returns:
Current integer value (1-based for dropdowns), or `0` for invalid/unsupported IDs.

#### `ui_set_checked`

```euphoria
public procedure ui_set_checked(integer id, integer checked)
```

Set checked state on a checkbox or switch.

Parameters:
- `id`: widget ID.
- `checked`: `1` (checked/on) or `0` (unchecked/off).

#### `ui_is_checked`

```euphoria
public function ui_is_checked(integer id)
```

Read checked state from a checkbox or switch.

Parameters:
- `id`: widget ID.

Returns:
`1` if checked/on, `0` otherwise.

#### `ui_set_enabled`

```euphoria
public procedure ui_set_enabled(integer id, integer enabled)
```

Enable or disable user interaction on a widget.

Parameters:
- `id`: widget ID.
- `enabled`: `1` to enable, `0` to disable (greyed out).

#### `ui_set_visible`

```euphoria
public procedure ui_set_visible(integer id, integer visible)
```

Show or hide a widget without deleting it.

Parameters:
- `id`: widget ID.
- `visible`: `1` to show, `0` to hide.

#### `ui_post`

```euphoria
public function ui_post(atom chan_ui, object payload)
```

Thread-safe: send `payload` from any worker thread to `chan_ui` and
immediately wake the UI event loop.

Parameters:
- `chan_ui`: `std/thread.e` channel handle.
- `payload`: any Euphoria object.

Returns:
`CHAN_OK` (`1`) on success, or `CHAN_CLOSED` (`-1`) if closed.

#### `ui_quit`

```euphoria
public procedure ui_quit()
```

Request the `ui_run()` loop to exit cleanly on the next iteration.

#### `ui_step`

```euphoria
public function ui_step(atom chan_ui = 0, integer on_msg_rid = -1, integer wait_ms = 16)
```

Execute a single UI iteration (drain channel messages, dispatch click/change
handlers, process LVGL/SDL tick). Useful for custom loops or headless tests.

Parameters:
- `chan_ui`: optional `std/thread.e` channel handle (default `0`).
- `on_msg_rid`: optional `routine_id()` of `procedure handler(object msg)` (default `-1`).
- `wait_ms`: max milliseconds to wait for SDL events (default `16`).

Returns:
`1` while running, `0` when quit was requested or window was closed.

#### `ui_run`

```euphoria
public procedure ui_run(atom chan_ui = 0, integer on_msg_rid = -1, integer max_frames = 0)
```

Run the main UI event loop until window close, `ui_quit()`, or `max_frames`.
Automatically shuts down LVGL/SDL3 and resets the Layer 1 widget registry on exit.

Parameters:
- `chan_ui`: optional `std/thread.e` channel handle for worker -> UI messages (default `0`).
- `on_msg_rid`: optional `routine_id()` of `procedure handler(object msg)` (default `-1`).
- `max_frames`: stop after N frames when `> 0` (default `0` = unlimited).

Example:
```euphoria
ui_run(ch_ui, routine_id("on_worker_msg"))
```

## `widgets.e`

**Layer 2 — Widgets & Lifecycle API** (`namespace lvgl_widgets`).

Exposes detailed control over lifecycle, theme, screens, containers, and all
widgets while abstracting away raw C string allocations (`allocate_string`,
`free`, `peek_string`).

Indices in this layer (`lvgl_dropdown_*`, `lvgl_table_*`, `lvgl_tabview_*`,
`lvgl_obj_child`) are **0-based** to match LVGL documentation. For a simpler
declarative API with 1-based indices and integer widget IDs, use `ui.e`.

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `LABEL_LONG_WRAP` | `0` | Wrap long label text onto multiple lines. |
| `LABEL_LONG_DOTS` | `1` | Replace overflowing label text with ellipsis (`...`). |
| `LABEL_LONG_SCROLL` | `2` | Scroll overflowing label text back and forth horizontally. |
| `LABEL_LONG_SCROLL_CIRC` | `3` | Scroll overflowing label text circularly in a continuous marquee. |
| `LABEL_LONG_CLIP` | `4` | Clip overflowing label text at the widget boundary. |
| `CHART_TYPE_NONE` | `0` | Empty chart (hide series drawing). |
| `CHART_TYPE_LINE` | `1` | Connected line chart. |
| `CHART_TYPE_BAR` | `2` | Vertical bar chart. |
| `CHART_TYPE_SCATTER` | `3` | Scatter plot chart. |
| `RESIZE_DEFERRED` | `0` | Update window contents only after mouse button release on resize. |
| `RESIZE_REALTIME` | `1` | Continuously re-render window contents while dragging borders (default). |

### Routines

#### `lvgl_version`

```euphoria
public function lvgl_version()
```

Return the `eu-lvgl` library version string.

Returns:
Version string (e.g. `"0.1.0-dev"`).

#### `lvgl_engine_version`

```euphoria
public function lvgl_engine_version()
```

Return the embedded LVGL engine version string.

Returns:
Version string (e.g. `"9.6.1"`).

#### `lvgl_sdl_version`

```euphoria
public function lvgl_sdl_version()
```

Return the embedded SDL3 version packed as an integer.

Returns:
Integer encoded as `MAJOR*1000000 + MINOR*1000 + PATCH` (e.g. `3004022` for `3.4.22`).

#### `lvgl_last_error`

```euphoria
public function lvgl_last_error()
```

Return the last error message recorded on the calling thread (thread-local).

Returns:
UTF-8 error message string, or `""` if no error has been recorded.

#### `lvgl_init`

```euphoria
public function lvgl_init(sequence title = "eu-lvgl", integer width = 800, integer height = 600, integer dark_mode = 1)
```

Initialize SDL3 video, register the thread-safe custom wake event (before
spawning any worker threads), create the resizable window, and initialize
LVGL 9.x with the selected default theme.

Parameters:
- `title`: window title bar text (default `"eu-lvgl"`).
- `width`: initial window width in pixels (default `800`).
- `height`: initial window height in pixels (default `600`).
- `dark_mode`: `1` for dark theme (default), `0` for light theme.

Returns:
`0` on success, negative on failure (inspect `lvgl_last_error()`).

Example:
```euphoria
if lvgl_init("My Window", 800, 600, 1) != 0 then
    puts(2, lvgl_last_error() & "\n")
    abort(1)
end if
```

#### `lvgl_step`

```euphoria
public function lvgl_step(integer max_wait_ms = 16)
```

Process LVGL timers/rendering and wait up to `max_wait_ms` for SDL events.
Respects LVGL's next timer deadline to stay near 0% CPU when idle.

Parameters:
- `max_wait_ms`: max milliseconds to sleep in `SDL_WaitEventTimeout()` (default `16`; `-1` lets LVGL decide up to `500 ms`).

Returns:
`1` while the UI runtime is active, `0` after quit request or shutdown.

#### `lvgl_wake`

```euphoria
public function lvgl_wake()
```

Thread-safe wake signal to break `lvgl_step()` out of its wait immediately.
Guarded by an atomic running flag and lock, so calls before `lvgl_init()`,
concurrently during `lvgl_shutdown()`, or after shutdown are safe no-ops (`[RISK-061]`).

Returns:
`0` if posted (or safely skipped when not running), negative on SDL push error.

#### `lvgl_request_quit`

```euphoria
public procedure lvgl_request_quit()
```

Request the main event loop to stop cleanly on the next iteration.

#### `lvgl_is_running`

```euphoria
public function lvgl_is_running()
```

Check whether the UI runtime is currently initialized and running.

Returns:
`1` while active, `0` before init or after quit/shutdown.

#### `lvgl_window_size`

```euphoria
public function lvgl_window_size()
```

Query the current window framebuffer dimensions.

Returns:
2-element sequence `{width, height}` in pixels.

#### `lvgl_pixel`

```euphoria
public function lvgl_pixel(integer x, integer y)
```

Read a raw `XRGB8888` pixel value from the internal framebuffer. Useful for
headless visual regression checks and diagnostics.

Parameters:
- `x`: horizontal pixel coordinate (`0 .. width - 1`).
- `y`: vertical pixel coordinate (`0 .. height - 1`).

Returns:
Packed `0xXXRRGGBB` pixel value, or `0` if out of bounds or not initialized.

#### `lvgl_set_window_title`

```euphoria
public procedure lvgl_set_window_title(sequence title)
```

Update the window title bar text at runtime.

Parameters:
- `title`: new UTF-8 window title.

#### `lvgl_set_resize_mode`

```euphoria
public procedure lvgl_set_resize_mode(integer mode)
```

Choose how the window redraws while the user drags a resize border.

Parameters:
- `mode`: `RESIZE_REALTIME` (`1`, default — smooth continuous redraw via
  `SDL_AddEventWatch`) or `RESIZE_DEFERRED` (`0` — redraw only after release).

#### `lvgl_get_resize_mode`

```euphoria
public function lvgl_get_resize_mode()
```

Return the active window resize redraw mode.

Returns:
`RESIZE_REALTIME` (`1`) or `RESIZE_DEFERRED` (`0`).

#### `lvgl_set_theme`

```euphoria
public procedure lvgl_set_theme(integer dark_mode = 1, atom primary_rgb = 0, atom secondary_rgb = 0)
```

Switch between dark and light themes at runtime with optional RGB accent colors.

Parameters:
- `dark_mode`: `1` for dark theme (default), `0` for light theme.
- `primary_rgb`: primary accent color `0xRRGGBB` (`0` uses default blue).
- `secondary_rgb`: secondary accent color `0xRRGGBB` (`0` uses default teal).

#### `lvgl_shutdown`

```euphoria
public procedure lvgl_shutdown()
```

Tear down LVGL, destroy SDL window/renderer/textures, and call `SDL_Quit()`.
Safe to call multiple times (idempotent).

#### `lvgl_screen_active`

```euphoria
public function lvgl_screen_active()
```

Return the handle of the currently active screen object.

Returns:
Screen handle, or `0` if LVGL is not initialized.

#### `lvgl_screen_create`

```euphoria
public function lvgl_screen_create()
```

Create a new detached screen object for multi-screen applications.

Returns:
New screen handle, or `0` on failure.

#### `lvgl_screen_load`

```euphoria
public procedure lvgl_screen_load(atom scr)
```

Switch the active displayed screen to `scr`.

Parameters:
- `scr`: screen handle returned by `lvgl_screen_create()` or `lvgl_screen_active()`.

#### `lvgl_obj_create`

```euphoria
public function lvgl_obj_create(atom parent = 0)
```

Create a base styled LVGL object (visible background & border from active theme).

Parameters:
- `parent`: parent container handle (`0` = active screen).

Returns:
New object handle, or `0` on failure.

#### `lvgl_panel_create`

```euphoria
public function lvgl_panel_create(atom parent = 0)
```

Create a transparent, borderless, zero-padding container panel (ideal for
Flexbox or Grid layout grouping).

Parameters:
- `parent`: parent container handle (`0` = active screen).

Returns:
New panel handle, or `0` on failure.

#### `lvgl_obj_delete`

```euphoria
public procedure lvgl_obj_delete(atom obj)
```

Delete a widget and all of its children recursively.

Parameters:
- `obj`: widget handle to delete.

#### `lvgl_obj_clean`

```euphoria
public procedure lvgl_obj_clean(atom obj)
```

Delete all children inside a container while keeping the container itself.

Parameters:
- `obj`: container widget handle.

#### `lvgl_obj_set_enabled`

```euphoria
public procedure lvgl_obj_set_enabled(atom obj, integer enabled)
```

Enable or disable user interaction on a widget.

Parameters:
- `obj`: widget handle.
- `enabled`: `1` to enable interaction, `0` to disable (`LV_STATE_DISABLED`).

#### `lvgl_obj_is_enabled`

```euphoria
public function lvgl_obj_is_enabled(atom obj)
```

Query whether a widget is enabled.

Parameters:
- `obj`: widget handle.

Returns:
`1` if enabled, `0` if disabled or invalid.

#### `lvgl_obj_set_visible`

```euphoria
public procedure lvgl_obj_set_visible(atom obj, integer visible)
```

Show or hide a widget without destroying it.

Parameters:
- `obj`: widget handle.
- `visible`: `1` to show, `0` to hide.

#### `lvgl_obj_is_visible`

```euphoria
public function lvgl_obj_is_visible(atom obj)
```

Query whether a widget is visible.

Parameters:
- `obj`: widget handle.

Returns:
`1` if visible, `0` if hidden or invalid.

#### `lvgl_obj_set_checked`

```euphoria
public procedure lvgl_obj_set_checked(atom obj, integer checked)
```

Set the `LV_STATE_CHECKED` state on a widget (checkbox, switch, toggle button).

Parameters:
- `obj`: widget handle.
- `checked`: `1` for checked, `0` for unchecked.

#### `lvgl_obj_is_checked`

```euphoria
public function lvgl_obj_is_checked(atom obj)
```

Query whether a widget has the `LV_STATE_CHECKED` state.

Parameters:
- `obj`: widget handle.

Returns:
`1` if checked, `0` otherwise.

#### `lvgl_obj_set_clickable`

```euphoria
public procedure lvgl_obj_set_clickable(atom obj, integer clickable)
```

Enable or disable pointer clicking on a widget.

Parameters:
- `obj`: widget handle.
- `clickable`: `1` to accept clicks, `0` to ignore pointer clicks.

#### `lvgl_obj_set_scrollable`

```euphoria
public procedure lvgl_obj_set_scrollable(atom obj, integer scrollable)
```

Enable or disable scrolling on a container widget.

Parameters:
- `obj`: container widget handle.
- `scrollable`: `1` to allow scrolling, `0` to disable scrollbars/scrolling.

#### `lvgl_obj_child_count`

```euphoria
public function lvgl_obj_child_count(atom obj)
```

Return the number of direct children attached to a container.

Parameters:
- `obj`: container widget handle.

Returns:
Direct child count (`>= 0`).

#### `lvgl_obj_child`

```euphoria
public function lvgl_obj_child(atom obj, integer index)
```

Return a direct child handle by 0-based index.

Parameters:
- `obj`: container widget handle.
- `index`: 0-based child index (negative indices count from the end in LVGL).

Returns:
Child widget handle, or `0` if out of bounds.

#### `lvgl_group_add`

```euphoria
public procedure lvgl_group_add(atom obj)
```

Add a widget to the default keyboard focus group (`Tab` / `Shift+Tab` navigation).

Parameters:
- `obj`: interactive widget handle.

#### `lvgl_focus_next`

```euphoria
public procedure lvgl_focus_next()
```

Move keyboard focus to the next widget in the default focus group.

#### `lvgl_focus_prev`

```euphoria
public procedure lvgl_focus_prev()
```

Move keyboard focus to the previous widget in the default focus group.

#### `lvgl_label_create`

```euphoria
public function lvgl_label_create(atom parent = 0, sequence text = "")
```

Create a UTF-8 text label widget.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `text`: initial UTF-8 text (default `""`).

Returns:
Label handle, or `0` on failure.

#### `lvgl_label_set_text`

```euphoria
public procedure lvgl_label_set_text(atom lbl, sequence text)
```

Replace a label's UTF-8 text.

Parameters:
- `lbl`: label handle.
- `text`: new UTF-8 text.

#### `lvgl_label_get_text`

```euphoria
public function lvgl_label_get_text(atom lbl)
```

Read a label's current UTF-8 text.

Parameters:
- `lbl`: label handle.

Returns:
UTF-8 text string (`""` if invalid).

#### `lvgl_label_set_long_mode`

```euphoria
public procedure lvgl_label_set_long_mode(atom lbl, integer mode)
```

Configure how a label handles text wider than its container.

Parameters:
- `lbl`: label handle.
- `mode`: one of `LABEL_LONG_WRAP`, `LABEL_LONG_DOTS`, `LABEL_LONG_SCROLL`, `LABEL_LONG_SCROLL_CIRC`, or `LABEL_LONG_CLIP`.

#### `lvgl_button_create`

```euphoria
public function lvgl_button_create(atom parent = 0, sequence text = "")
```

Create a clickable button with an optional centered label child.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `text`: optional caption string (default `""`).

Returns:
Button handle, or `0` on failure.

#### `lvgl_button_set_text`

```euphoria
public procedure lvgl_button_set_text(atom btn, sequence text)
```

Set or create the caption label inside a button.

Parameters:
- `btn`: button handle.
- `text`: new UTF-8 caption text.

#### `lvgl_button_get_text`

```euphoria
public function lvgl_button_get_text(atom btn)
```

Read the caption text of a button's inner label.

Parameters:
- `btn`: button handle.

Returns:
UTF-8 caption string, or `""` if the button has no label child.

#### `lvgl_textarea_create`

```euphoria
public function lvgl_textarea_create(atom parent = 0, sequence placeholder = "", integer one_line = 1)
```

Create a single-line or multi-line text input widget.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `placeholder`: hint text displayed when empty (default `""`).
- `one_line`: `1` for single-line input (default), `0` for multi-line editor.

Returns:
TextArea handle, or `0` on failure.

#### `lvgl_textarea_set_text`

```euphoria
public procedure lvgl_textarea_set_text(atom ta, sequence text)
```

Replace the text inside a TextArea.

Parameters:
- `ta`: TextArea handle.
- `text`: new UTF-8 text.

#### `lvgl_textarea_get_text`

```euphoria
public function lvgl_textarea_get_text(atom ta)
```

Read the current text inside a TextArea.

Parameters:
- `ta`: TextArea handle.

Returns:
UTF-8 text string (`""` if invalid).

#### `lvgl_textarea_set_placeholder`

```euphoria
public procedure lvgl_textarea_set_placeholder(atom ta, sequence placeholder)
```

Set placeholder hint text displayed when a TextArea is empty.

Parameters:
- `ta`: TextArea handle.
- `placeholder`: UTF-8 placeholder string.

#### `lvgl_textarea_set_password_mode`

```euphoria
public procedure lvgl_textarea_set_password_mode(atom ta, integer enabled)
```

Enable or disable masked password entry mode on a TextArea.

Parameters:
- `ta`: TextArea handle.
- `enabled`: `1` to mask characters, `0` to display plain text.

#### `lvgl_textarea_set_max_length`

```euphoria
public procedure lvgl_textarea_set_max_length(atom ta, integer max_len)
```

Limit the maximum number of characters accepted by a TextArea.

Parameters:
- `ta`: TextArea handle.
- `max_len`: max character count (`0` = unlimited).

#### `lvgl_textarea_set_accepted_chars`

```euphoria
public procedure lvgl_textarea_set_accepted_chars(atom ta, sequence chars)
```

Restrict accepted characters in a TextArea (e.g. `"0123456789.-"`).

Parameters:
- `ta`: TextArea handle.
- `chars`: string listing all allowed characters (`""` allows all).

#### `lvgl_code_editor_create`

```euphoria
public function lvgl_code_editor_create(atom parent = 0, sequence text = "")
```

Create a multi-line monospace code editor with a synchronized line-number
gutter. Uses a native OS monospace TrueType font when available (falling
back to `unscii-16` / UI font) and automatically follows dynamic themes.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `text`: initial UTF-8 code content (default `""`).

Returns:
Code editor handle, or `0` on failure.

Example:
```euphoria
atom ed = lvgl_code_editor_create(scr, "puts(1, \"Hello\\n\")")
lvgl_set_size(ed, lvgl_pct(100), 260)
```

#### `lvgl_code_editor_set_text`

```euphoria
public procedure lvgl_code_editor_set_text(atom ed, sequence text)
```

Replace the code editor's UTF-8 content and refresh its line-number gutter.

Parameters:
- `ed`: code editor handle.
- `text`: new UTF-8 text.

#### `lvgl_code_editor_get_text`

```euphoria
public function lvgl_code_editor_get_text(atom ed)
```

Read the current UTF-8 text inside a code editor.

Parameters:
- `ed`: code editor handle.

Returns:
UTF-8 text string (`""` if invalid).

#### `lvgl_code_editor_set_readonly`

```euphoria
public procedure lvgl_code_editor_set_readonly(atom ed, integer readonly)
```

Toggle read-only mode on a code editor (keeps mouse scrolling active while
blocking edits and hiding the cursor).

Parameters:
- `ed`: code editor handle.
- `readonly`: `1` for read-only viewing, `0` for editing.

#### `lvgl_code_editor_get_line_count`

```euphoria
public function lvgl_code_editor_get_line_count(atom ed)
```

Return the current number of lines in the code editor.

Parameters:
- `ed`: code editor handle.

Returns:
Line count (`>= 1` for a valid editor, `0` if invalid).

#### `lvgl_code_editor_set_font_size`

```euphoria
public procedure lvgl_code_editor_set_font_size(atom ed, integer px)
```

Change the monospace font size used in both the code editor and its
line-number gutter.

Parameters:
- `ed`: code editor handle.
- `px`: desired font size in pixels (mapped to `12`, `14`, `16`, `18`, `20`, or `24`).

#### `lvgl_code_editor_get_textarea`

```euphoria
public function lvgl_code_editor_get_textarea(atom ed)
```

Return the internal `lv_textarea` handle inside a code editor (useful for
binding `EVENT_VALUE_CHANGED` or adding to a custom focus group).

Parameters:
- `ed`: code editor handle.

Returns:
Internal TextArea handle, or `0` if invalid.

#### `lvgl_checkbox_create`

```euphoria
public function lvgl_checkbox_create(atom parent = 0, sequence text = "")
```

Create a checkbox with label text.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `text`: checkbox label text (default `""`).

Returns:
Checkbox handle, or `0` on failure.

#### `lvgl_checkbox_set_text`

```euphoria
public procedure lvgl_checkbox_set_text(atom cb, sequence text)
```

Update a checkbox's label text.

Parameters:
- `cb`: checkbox handle.
- `text`: new UTF-8 label text.

#### `lvgl_checkbox_is_checked`

```euphoria
public function lvgl_checkbox_is_checked(atom cb)
```

Query whether a checkbox is checked.

Parameters:
- `cb`: checkbox handle.

Returns:
`1` if checked, `0` otherwise.

#### `lvgl_checkbox_set_checked`

```euphoria
public procedure lvgl_checkbox_set_checked(atom cb, integer checked)
```

Set a checkbox's checked state.

Parameters:
- `cb`: checkbox handle.
- `checked`: `1` (checked) or `0` (unchecked).

#### `lvgl_switch_create`

```euphoria
public function lvgl_switch_create(atom parent = 0)
```

Create a toggle switch widget.

Parameters:
- `parent`: parent container handle (`0` = active screen).

Returns:
Switch handle, or `0` on failure.

#### `lvgl_switch_is_checked`

```euphoria
public function lvgl_switch_is_checked(atom sw)
```

Query whether a toggle switch is on.

Parameters:
- `sw`: switch handle.

Returns:
`1` if on, `0` otherwise.

#### `lvgl_switch_set_checked`

```euphoria
public procedure lvgl_switch_set_checked(atom sw, integer checked)
```

Set a toggle switch's state.

Parameters:
- `sw`: switch handle.
- `checked`: `1` (on) or `0` (off).

#### `lvgl_slider_create`

```euphoria
public function lvgl_slider_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
```

Create a numeric slider widget.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `min_val`: minimum range value (default `0`).
- `max_val`: maximum range value (default `100`).
- `val`: initial slider value (default `0`).

Returns:
Slider handle, or `0` on failure.

#### `lvgl_slider_set_value`

```euphoria
public procedure lvgl_slider_set_value(atom slider, integer val, integer anim = 0)
```

Set a slider's value.

Parameters:
- `slider`: slider handle.
- `val`: target integer value.
- `anim`: `1` to animate the transition, `0` to jump immediately (default `0`).

#### `lvgl_slider_get_value`

```euphoria
public function lvgl_slider_get_value(atom slider)
```

Read a slider's current value.

Parameters:
- `slider`: slider handle.

Returns:
Current integer value (`0` if invalid).

#### `lvgl_slider_set_range`

```euphoria
public procedure lvgl_slider_set_range(atom slider, integer min_val, integer max_val)
```

Update a slider's minimum and maximum bounds.

Parameters:
- `slider`: slider handle.
- `min_val`: new minimum integer value.
- `max_val`: new maximum integer value.

#### `lvgl_bar_create`

```euphoria
public function lvgl_bar_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
```

Create a progress bar widget.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `min_val`: minimum value (default `0`).
- `max_val`: maximum value (default `100`).
- `val`: initial value (default `0`).

Returns:
Bar handle, or `0` on failure.

#### `lvgl_bar_set_value`

```euphoria
public procedure lvgl_bar_set_value(atom bar, integer val, integer anim = 0)
```

Set a progress bar's value.

Parameters:
- `bar`: bar handle.
- `val`: target integer value.
- `anim`: `1` to animate, `0` to update immediately (default `0`).

#### `lvgl_bar_get_value`

```euphoria
public function lvgl_bar_get_value(atom bar)
```

Read a progress bar's current value.

Parameters:
- `bar`: bar handle.

Returns:
Current integer value (`0` if invalid).

#### `lvgl_bar_set_range`

```euphoria
public procedure lvgl_bar_set_range(atom bar, integer min_val, integer max_val)
```

Update a progress bar's minimum and maximum bounds.

Parameters:
- `bar`: bar handle.
- `min_val`: new minimum integer value.
- `max_val`: new maximum integer value.

#### `lvgl_dropdown_create`

```euphoria
public function lvgl_dropdown_create(atom parent = 0, object options = {})
```

Create a dropdown menu widget. Selection indices in Layer 2 are **0-based**.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `options`: sequence of option strings (`{"One", "Two"}`) or a newline-delimited string (`"One\nTwo"`).

Returns:
Dropdown handle, or `0` on failure.

#### `lvgl_dropdown_set_options`

```euphoria
public procedure lvgl_dropdown_set_options(atom dd, object options)
```

Replace all options in a dropdown menu.

Parameters:
- `dd`: dropdown handle.
- `options`: sequence of option strings or newline-delimited string.

#### `lvgl_dropdown_set_selected`

```euphoria
public procedure lvgl_dropdown_set_selected(atom dd, integer index)
```

Select a dropdown option by **0-based** index.

Parameters:
- `dd`: dropdown handle.
- `index`: 0-based option index.

#### `lvgl_dropdown_get_selected`

```euphoria
public function lvgl_dropdown_get_selected(atom dd)
```

Get the **0-based** index of the currently selected dropdown option.

Parameters:
- `dd`: dropdown handle.

Returns:
0-based option index (`0` if invalid).

#### `lvgl_dropdown_get_selected_text`

```euphoria
public function lvgl_dropdown_get_selected_text(atom dd)
```

Get the display text of the currently selected dropdown option.

Parameters:
- `dd`: dropdown handle.

Returns:
Selected option UTF-8 string (`""` if invalid).

#### `lvgl_list_create`

```euphoria
public function lvgl_list_create(atom parent = 0)
```

Create a scrollable vertical list container (built on a Flexbox column to
avoid LVGL 9.6's deprecated `lv_list`).

Parameters:
- `parent`: parent container handle (`0` = active screen).

Returns:
List container handle, or `0` on failure.

#### `lvgl_list_add_text`

```euphoria
public function lvgl_list_add_text(atom list, sequence text)
```

Append a non-clickable section header label to a list.

Parameters:
- `list`: list handle returned by `lvgl_list_create()`.
- `text`: section heading text.

Returns:
Header label handle, or `0` on failure.

#### `lvgl_list_add_button`

```euphoria
public function lvgl_list_add_button(atom list, sequence text)
```

Append a full-width clickable button item to a list.

Parameters:
- `list`: list handle returned by `lvgl_list_create()`.
- `text`: item caption text.

Returns:
List button item handle, or `0` on failure.

#### `lvgl_list_get_button_text`

```euphoria
public function lvgl_list_get_button_text(atom list, atom btn)
```

Read the caption text of a button item inside a list.

Parameters:
- `list`: list handle.
- `btn`: button item handle returned by `lvgl_list_add_button()`.

Returns:
Item caption UTF-8 string (`""` if invalid).

#### `lvgl_table_create`

```euphoria
public function lvgl_table_create(atom parent = 0, integer rows = 1, integer cols = 1)
```

Create a table widget with fixed initial row and column counts.
Row and column indices are **0-based**.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `rows`: number of rows (default `1`).
- `cols`: number of columns (default `1`).

Returns:
Table handle, or `0` on failure.

#### `lvgl_table_set_size`

```euphoria
public procedure lvgl_table_set_size(atom table, integer rows, integer cols)
```

Resize a table's row and column counts.

Parameters:
- `table`: table handle.
- `rows`: new row count.
- `cols`: new column count.

#### `lvgl_table_set_cell`

```euphoria
public procedure lvgl_table_set_cell(atom table, integer row, integer col, sequence text)
```

Set the UTF-8 text of table cell `(row, col)` (0-based).

Parameters:
- `table`: table handle.
- `row`: 0-based row index.
- `col`: 0-based column index.
- `text`: new cell text.

#### `lvgl_table_get_cell`

```euphoria
public function lvgl_table_get_cell(atom table, integer row, integer col)
```

Read the UTF-8 text of table cell `(row, col)` (0-based).

Parameters:
- `table`: table handle.
- `row`: 0-based row index.
- `col`: 0-based column index.

Returns:
Cell text string (`""` if invalid).

#### `lvgl_table_set_col_width`

```euphoria
public procedure lvgl_table_set_col_width(atom table, integer col, integer width)
```

Set the width of a table column in pixels.

Parameters:
- `table`: table handle.
- `col`: 0-based column index.
- `width`: column width in pixels.

#### `lvgl_chart_create`

```euphoria
public function lvgl_chart_create(atom parent = 0, integer chart_type = CHART_TYPE_LINE, integer point_count = 20)
```

Create a chart widget for plotting time-series or categorical data.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `chart_type`: `CHART_TYPE_LINE` (default), `CHART_TYPE_BAR`, `CHART_TYPE_SCATTER`, or `CHART_TYPE_NONE`.
- `point_count`: number of data points displayed per series (default `20`).

Returns:
Chart handle, or `0` on failure.

Example:
```euphoria
atom ch = lvgl_chart_create(scr, CHART_TYPE_LINE, 10)
lvgl_chart_set_range(ch, 0, 100)
atom s = lvgl_chart_add_series(ch, COLOR_PRIMARY)
lvgl_chart_set_next_value(ch, s, 42)
lvgl_chart_refresh(ch)
```

#### `lvgl_chart_set_range`

```euphoria
public procedure lvgl_chart_set_range(atom chart, integer min_val, integer max_val)
```

Set the primary Y-axis range of a chart.

Parameters:
- `chart`: chart handle.
- `min_val`: minimum Y value.
- `max_val`: maximum Y value.

#### `lvgl_chart_add_series`

```euphoria
public function lvgl_chart_add_series(atom chart, atom color_rgb)
```

Add a new colored data series to a chart.

Parameters:
- `chart`: chart handle.
- `color_rgb`: 24-bit `0xRRGGBB` color (e.g. `COLOR_PRIMARY`).

Returns:
Series handle for `lvgl_chart_set_next_value()`, or `0` on failure.

#### `lvgl_chart_set_next_value`

```euphoria
public procedure lvgl_chart_set_next_value(atom chart, atom series, integer val)
```

Append the next integer sample to a chart series (shifting older points left).

Parameters:
- `chart`: chart handle.
- `series`: series handle returned by `lvgl_chart_add_series()`.
- `val`: integer sample value.

#### `lvgl_chart_refresh`

```euphoria
public procedure lvgl_chart_refresh(atom chart)
```

Trigger chart redrawing after updating one or more series values.

Parameters:
- `chart`: chart handle.

#### `lvgl_tabview_create`

```euphoria
public function lvgl_tabview_create(atom parent = 0)
```

Create a tabbed view container.

Parameters:
- `parent`: parent container handle (`0` = active screen).

Returns:
TabView handle, or `0` on failure.

#### `lvgl_tabview_add_tab`

```euphoria
public function lvgl_tabview_add_tab(atom tv, sequence name)
```

Add a named tab page to a TabView.

Parameters:
- `tv`: TabView handle.
- `name`: tab button caption.

Returns:
Content container handle for the newly created tab page, or `0` on failure.

#### `lvgl_tabview_set_active`

```euphoria
public procedure lvgl_tabview_set_active(atom tv, integer index, integer anim = 0)
```

Switch the active tab by **0-based** index.

Parameters:
- `tv`: TabView handle.
- `index`: 0-based tab index.
- `anim`: `1` to animate slide transition, `0` to switch immediately (default `0`).

#### `lvgl_tabview_get_active`

```euphoria
public function lvgl_tabview_get_active(atom tv)
```

Read the **0-based** index of the active tab.

Parameters:
- `tv`: TabView handle.

Returns:
0-based tab index (`0` if invalid).

#### `lvgl_msgbox_create`

```euphoria
public function lvgl_msgbox_create(sequence title, sequence body, integer add_close_btn = 1)
```

Create a modal message box overlay dialog.

Parameters:
- `title`: header title text.
- `body`: body message text.
- `add_close_btn`: `1` to add a top-right close button (default), `0` to omit it.

Returns:
MsgBox handle, or `0` on failure.

#### `lvgl_msgbox_add_button`

```euphoria
public function lvgl_msgbox_add_button(atom mbox, sequence text)
```

Add a footer action button to a modal message box.

Parameters:
- `mbox`: MsgBox handle.
- `text`: button caption text.

Returns:
Footer button handle (can be bound with `lvgl_bind_event()`), or `0` on failure.

#### `lvgl_msgbox_close`

```euphoria
public procedure lvgl_msgbox_close(atom mbox)
```

Close and destroy a modal message box.

Parameters:
- `mbox`: MsgBox handle returned by `lvgl_msgbox_create()`.

#### `lvgl_spinner_create`

```euphoria
public function lvgl_spinner_create(atom parent = 0, integer spin_time_ms = 1000, integer arc_deg = 60)
```

Create an animated circular loading spinner.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `spin_time_ms`: full rotation duration in milliseconds (default `1000`).
- `arc_deg`: visible arc sweep angle in degrees (default `60`).

Returns:
Spinner handle, or `0` on failure.

#### `lvgl_arc_create`

```euphoria
public function lvgl_arc_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
```

Create a circular arc gauge or rotary control.

Parameters:
- `parent`: parent container handle (`0` = active screen).
- `min_val`: minimum integer value (default `0`).
- `max_val`: maximum integer value (default `100`).
- `val`: initial value (default `0`).

Returns:
Arc handle, or `0` on failure.

#### `lvgl_arc_set_value`

```euphoria
public procedure lvgl_arc_set_value(atom arc, integer val)
```

Set an arc widget's current value.

Parameters:
- `arc`: arc handle.
- `val`: new integer value within range.

#### `lvgl_arc_get_value`

```euphoria
public function lvgl_arc_get_value(atom arc)
```

Read an arc widget's current value.

Parameters:
- `arc`: arc handle.

Returns:
Current integer value (`0` if invalid).

## `loader.e`

**Internal / Low-Level FFI Layer** (`namespace eulvgl_loader`).

Handles zero-config native library discovery (`<eu_root>/lib/`, `$EUDIR/lib/`,
`./lib/`, then OS fallback — never calls `SetDllDirectoryW`), defines portable
cross-architecture C types (`EU_C_HANDLE`), and binds all 132 flat C shim
functions exported by `libeulvgl.so` / `eulvgl.dll`.

Application code should normally `include ext/lvgl/lvgl.e` instead of calling
symbols in this module directly.

### Variables

| Name | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `eulvgl_dll` | `atom` | `0` | Cached native shared-library handle (`libeulvgl.so` / `eulvgl.dll`), populated lazily by `get_eulvgl_dll()`. |

### Constants

| Name | Value | Description |
| :--- | :--- | :--- |
| `EU_C_HANDLE` | `C_POINTER / C_UINT` | (64-bit) Exact pointer-width opaque handle type (`uintptr_t` -> `C_POINTER`). (32-bit) Exact pointer-width opaque handle type (`uintptr_t` -> `C_UINT`). |
| `C_VERSION` | — | C binding: `const char *eulvgl_version(void)` — returns `eu-lvgl` version string. |
| `C_LVGL_VERSION` | — | C binding: `const char *eulvgl_lvgl_version(void)` — returns embedded LVGL version string. |
| `C_SDL_VERSION` | — | C binding: `int eulvgl_sdl_version(void)` — returns packed SDL3 version integer. |
| `C_LAST_ERROR` | — | C binding: `const char *eulvgl_last_error(void)` — returns thread-local error message. |
| `C_INIT` | — | C binding: `int eulvgl_init(const char *title, int w, int h, int dark)` — initializes SDL3, wake event, and LVGL. |
| `C_STEP` | — | C binding: `int eulvgl_step(int max_wait_ms)` — pumps LVGL timers/rendering and waits for SDL events. |
| `C_WAKE` | — | C binding: `int eulvgl_wake(void)` — thread-safe wake signal guarded by atomic `g_running`. |
| `C_REQUEST_QUIT` | — | C binding: `void eulvgl_request_quit(void)` — clears `g_running` to exit the main loop cleanly. |
| `C_IS_RUNNING` | — | C binding: `int eulvgl_is_running(void)` — returns `1` while running, `0` otherwise. |
| `C_WINDOW_WIDTH` | — | C binding: `int eulvgl_window_width(void)` — returns current framebuffer width in pixels. |
| `C_WINDOW_HEIGHT` | — | C binding: `int eulvgl_window_height(void)` — returns current framebuffer height in pixels. |
| `C_PIXEL` | — | C binding: `uint32_t eulvgl_pixel(int x, int y)` — reads raw `XRGB8888` pixel from framebuffer. |
| `C_SET_WINDOW_TITLE` | — | C binding: `void eulvgl_set_window_title(const char *title)` — updates window title bar text. |
| `C_SET_RESIZE_MODE` | — | C binding: `void eulvgl_set_resize_mode(int mode)` — selects deferred (`0`) or realtime (`1`) resize. |
| `C_GET_RESIZE_MODE` | — | C binding: `int eulvgl_get_resize_mode(void)` — returns active resize mode (`0` or `1`). |
| `C_SET_THEME` | — | C binding: `void eulvgl_set_theme(int dark, uint32_t primary, uint32_t secondary)` — switches theme mode/colors. |
| `C_THEME_SET_PRESET` | — | C binding: `void eulvgl_theme_set_preset(int preset_id, int dark)` — loads and applies a built-in preset theme. |
| `C_THEME_SET_TOKEN` | — | C binding: `void eulvgl_theme_set_token(int token_id, uint32_t value)` — overrides a single theme token. |
| `C_THEME_APPLY` | — | C binding: `void eulvgl_theme_apply(void)` — commits staged theme tokens and refreshes active widgets. |
| `C_SHUTDOWN` | — | C binding: `void eulvgl_shutdown(void)` — shuts down LVGL and SDL3 safely (idempotent). |
| `C_SCREEN_ACTIVE` | — | C binding: `uintptr_t eulvgl_screen_active(void)` — returns active screen handle. |
| `C_SCREEN_CREATE` | — | C binding: `uintptr_t eulvgl_screen_create(void)` — creates a new detached screen object. |
| `C_SCREEN_LOAD` | — | C binding: `void eulvgl_screen_load(uintptr_t scr)` — sets `scr` as the active screen. |
| `C_OBJ_CREATE` | — | C binding: `uintptr_t eulvgl_obj_create(uintptr_t parent)` — creates a base LVGL object. |
| `C_PANEL_CREATE` | — | C binding: `uintptr_t eulvgl_panel_create(uintptr_t parent)` — creates a transparent borderless panel. |
| `C_OBJ_DELETE` | — | C binding: `void eulvgl_obj_delete(uintptr_t obj)` — deletes object and its descendants. |
| `C_OBJ_CLEAN` | — | C binding: `void eulvgl_obj_clean(uintptr_t obj)` — deletes all children of `obj`. |
| `C_OBJ_SET_ENABLED` | — | C binding: `void eulvgl_obj_set_enabled(uintptr_t obj, int enabled)` — toggles `LV_STATE_DISABLED`. |
| `C_OBJ_IS_ENABLED` | — | C binding: `int eulvgl_obj_is_enabled(uintptr_t obj)` — queries enabled state. |
| `C_OBJ_SET_VISIBLE` | — | C binding: `void eulvgl_obj_set_visible(uintptr_t obj, int visible)` — toggles hidden state. |
| `C_OBJ_IS_VISIBLE` | — | C binding: `int eulvgl_obj_is_visible(uintptr_t obj)` — queries visible state. |
| `C_OBJ_SET_CHECKED` | — | C binding: `void eulvgl_obj_set_checked(uintptr_t obj, int checked)` — toggles `LV_STATE_CHECKED`. |
| `C_OBJ_IS_CHECKED` | — | C binding: `int eulvgl_obj_is_checked(uintptr_t obj)` — queries checked state. |
| `C_OBJ_SET_CLICKABLE` | — | C binding: `void eulvgl_obj_set_clickable(uintptr_t obj, int clickable)` — toggles clickable flag. |
| `C_OBJ_SET_SCROLLABLE` | — | C binding: `void eulvgl_obj_set_scrollable(uintptr_t obj, int scrollable)` — toggles scrollable flag. |
| `C_OBJ_GET_CHILD_COUNT` | — | C binding: `uint32_t eulvgl_obj_get_child_count(uintptr_t obj)` — returns direct child count. |
| `C_OBJ_GET_CHILD` | — | C binding: `uintptr_t eulvgl_obj_get_child(uintptr_t obj, int index)` — returns 0-based child handle. |
| `C_GROUP_ADD` | — | C binding: `void eulvgl_group_add(uintptr_t obj)` — adds object to default keyboard focus group. |
| `C_FOCUS_NEXT` | — | C binding: `void eulvgl_focus_next(void)` — focuses next widget in default group. |
| `C_FOCUS_PREV` | — | C binding: `void eulvgl_focus_prev(void)` — focuses previous widget in default group. |
| `C_LABEL_CREATE` | — | C binding: `uintptr_t eulvgl_label_create(uintptr_t parent, const char *text)` — creates a label widget. |
| `C_LABEL_SET_TEXT` | — | C binding: `void eulvgl_label_set_text(uintptr_t label, const char *text)` — sets label UTF-8 text. |
| `C_LABEL_GET_TEXT` | — | C binding: `const char *eulvgl_label_get_text(uintptr_t label)` — gets label UTF-8 text. |
| `C_LABEL_SET_LONG_MODE` | — | C binding: `void eulvgl_label_set_long_mode(uintptr_t label, int mode)` — sets wrap/scroll/dots/clip mode. |
| `C_BUTTON_CREATE` | — | C binding: `uintptr_t eulvgl_button_create(uintptr_t parent, const char *text)` — creates a button widget. |
| `C_BUTTON_SET_TEXT` | — | C binding: `void eulvgl_button_set_text(uintptr_t btn, const char *text)` — sets button caption text. |
| `C_BUTTON_GET_TEXT` | — | C binding: `const char *eulvgl_button_get_text(uintptr_t btn)` — gets button caption text. |
| `C_TEXTAREA_CREATE` | — | C binding: `uintptr_t eulvgl_textarea_create(uintptr_t parent, const char *ph, int one_line)` — creates text input. |
| `C_TEXTAREA_SET_TEXT` | — | C binding: `void eulvgl_textarea_set_text(uintptr_t ta, const char *text)` — sets text area content. |
| `C_TEXTAREA_GET_TEXT` | — | C binding: `const char *eulvgl_textarea_get_text(uintptr_t ta)` — gets text area content. |
| `C_TEXTAREA_SET_PLACEHOLDER` | — | C binding: `void eulvgl_textarea_set_placeholder(uintptr_t ta, const char *ph)` — sets placeholder text. |
| `C_TEXTAREA_SET_PASSWORD` | — | C binding: `void eulvgl_textarea_set_password_mode(uintptr_t ta, int on)` — toggles masked password mode. |
| `C_TEXTAREA_SET_MAX_LENGTH` | — | C binding: `void eulvgl_textarea_set_max_length(uintptr_t ta, uint32_t max_len)` — sets max character limit. |
| `C_TEXTAREA_SET_ACCEPTED` | — | C binding: `void eulvgl_textarea_set_accepted_chars(uintptr_t ta, const char *chars)` — filters allowed chars. |
| `C_CODE_ED_CREATE` | — | C binding: `uintptr_t eulvgl_code_editor_create(uintptr_t parent, const char *text)` — creates line-numbered code editor. |
| `C_CODE_ED_SET_TEXT` | — | C binding: `void eulvgl_code_editor_set_text(uintptr_t ed, const char *text)` — sets code editor text. |
| `C_CODE_ED_GET_TEXT` | — | C binding: `const char *eulvgl_code_editor_get_text(uintptr_t ed)` — gets code editor text. |
| `C_CODE_ED_SET_READONLY` | — | C binding: `void eulvgl_code_editor_set_readonly(uintptr_t ed, int ro)` — toggles read-only mode. |
| `C_CODE_ED_GET_LINES` | — | C binding: `int eulvgl_code_editor_get_line_count(uintptr_t ed)` — returns total line count. |
| `C_CODE_ED_SET_FONT_SIZE` | — | C binding: `void eulvgl_code_editor_set_font_size(uintptr_t ed, int px)` — sets monospace font size. |
| `C_CODE_ED_GET_TEXTAREA` | — | C binding: `uintptr_t eulvgl_code_editor_get_textarea(uintptr_t ed)` — returns internal textarea handle. |
| `C_CHECKBOX_CREATE` | — | C binding: `uintptr_t eulvgl_checkbox_create(uintptr_t parent, const char *text)` — creates a checkbox. |
| `C_CHECKBOX_SET_TEXT` | — | C binding: `void eulvgl_checkbox_set_text(uintptr_t cb, const char *text)` — sets checkbox label. |
| `C_CHECKBOX_IS_CHECKED` | — | C binding: `int eulvgl_checkbox_is_checked(uintptr_t cb)` — queries checkbox state. |
| `C_CHECKBOX_SET_CHECKED` | — | C binding: `void eulvgl_checkbox_set_checked(uintptr_t cb, int checked)` — sets checkbox state. |
| `C_SWITCH_CREATE` | — | C binding: `uintptr_t eulvgl_switch_create(uintptr_t parent)` — creates a toggle switch. |
| `C_SWITCH_IS_CHECKED` | — | C binding: `int eulvgl_switch_is_checked(uintptr_t sw)` — queries switch state. |
| `C_SWITCH_SET_CHECKED` | — | C binding: `void eulvgl_switch_set_checked(uintptr_t sw, int checked)` — sets switch state. |
| `C_SLIDER_CREATE` | — | C binding: `uintptr_t eulvgl_slider_create(uintptr_t parent, int min, int max, int val)` — creates a slider. |
| `C_SLIDER_SET_VALUE` | — | C binding: `void eulvgl_slider_set_value(uintptr_t sl, int val, int anim)` — sets slider value. |
| `C_SLIDER_GET_VALUE` | — | C binding: `int eulvgl_slider_get_value(uintptr_t sl)` — gets slider value. |
| `C_SLIDER_SET_RANGE` | — | C binding: `void eulvgl_slider_set_range(uintptr_t sl, int min, int max)` — sets slider range. |
| `C_BAR_CREATE` | — | C binding: `uintptr_t eulvgl_bar_create(uintptr_t parent, int min, int max, int val)` — creates progress bar. |
| `C_BAR_SET_VALUE` | — | C binding: `void eulvgl_bar_set_value(uintptr_t bar, int val, int anim)` — sets bar value. |
| `C_BAR_GET_VALUE` | — | C binding: `int eulvgl_bar_get_value(uintptr_t bar)` — gets bar value. |
| `C_BAR_SET_RANGE` | — | C binding: `void eulvgl_bar_set_range(uintptr_t bar, int min, int max)` — sets bar range. |
| `C_DROPDOWN_CREATE` | — | C binding: `uintptr_t eulvgl_dropdown_create(uintptr_t parent, const char *opts)` — creates dropdown menu. |
| `C_DROPDOWN_SET_OPTIONS` | — | C binding: `void eulvgl_dropdown_set_options(uintptr_t dd, const char *opts)` — replaces dropdown options. |
| `C_DROPDOWN_SET_SELECTED` | — | C binding: `void eulvgl_dropdown_set_selected(uintptr_t dd, uint32_t idx)` — selects 0-based option. |
| `C_DROPDOWN_GET_SELECTED` | — | C binding: `uint32_t eulvgl_dropdown_get_selected(uintptr_t dd)` — returns 0-based selected index. |
| `C_DROPDOWN_GET_SEL_TEXT` | — | C binding: `const char *eulvgl_dropdown_get_selected_text(uintptr_t dd)` — returns selected text (TLS). |
| `C_LIST_CREATE` | — | C binding: `uintptr_t eulvgl_list_create(uintptr_t parent)` — creates scrollable flex-column list. |
| `C_LIST_ADD_TEXT` | — | C binding: `uintptr_t eulvgl_list_add_text(uintptr_t list, const char *text)` — appends header label. |
| `C_LIST_ADD_BUTTON` | — | C binding: `uintptr_t eulvgl_list_add_button(uintptr_t list, const char *text)` — appends button item. |
| `C_LIST_GET_BUTTON_TEXT` | — | C binding: `const char *eulvgl_list_get_button_text(uintptr_t list, uintptr_t btn)` — gets item text. |
| `C_TABLE_CREATE` | — | C binding: `uintptr_t eulvgl_table_create(uintptr_t parent, uint32_t r, uint32_t c)` — creates table. |
| `C_TABLE_SET_SIZE` | — | C binding: `void eulvgl_table_set_size(uintptr_t tbl, uint32_t r, uint32_t c)` — resizes table dimensions. |
| `C_TABLE_SET_CELL` | — | C binding: `void eulvgl_table_set_cell(uintptr_t tbl, uint32_t r, uint32_t c, const char *txt)` — sets cell text. |
| `C_TABLE_GET_CELL` | — | C binding: `const char *eulvgl_table_get_cell(uintptr_t tbl, uint32_t r, uint32_t c)` — gets cell text. |
| `C_TABLE_SET_COL_WIDTH` | — | C binding: `void eulvgl_table_set_col_width(uintptr_t tbl, uint32_t col, int w)` — sets column width (px). |
| `C_CHART_CREATE` | — | C binding: `uintptr_t eulvgl_chart_create(uintptr_t parent, int type, uint32_t pts)` — creates chart widget. |
| `C_CHART_SET_RANGE` | — | C binding: `void eulvgl_chart_set_range(uintptr_t chart, int min, int max)` — sets Y-axis range. |
| `C_CHART_ADD_SERIES` | — | C binding: `uintptr_t eulvgl_chart_add_series(uintptr_t chart, uint32_t rgb)` — adds colored data series. |
| `C_CHART_SET_NEXT_VALUE` | — | C binding: `void eulvgl_chart_set_next_value(uintptr_t chart, uintptr_t ser, int v)` — pushes data point. |
| `C_CHART_REFRESH` | — | C binding: `void eulvgl_chart_refresh(uintptr_t chart)` — redraws chart after updates. |
| `C_TABVIEW_CREATE` | — | C binding: `uintptr_t eulvgl_tabview_create(uintptr_t parent)` — creates tabbed view container. |
| `C_TABVIEW_ADD_TAB` | — | C binding: `uintptr_t eulvgl_tabview_add_tab(uintptr_t tv, const char *name)` — adds named tab page. |
| `C_TABVIEW_SET_ACTIVE` | — | C binding: `void eulvgl_tabview_set_active(uintptr_t tv, uint32_t idx, int anim)` — selects 0-based tab. |
| `C_TABVIEW_GET_ACTIVE` | — | C binding: `uint32_t eulvgl_tabview_get_active(uintptr_t tv)` — returns 0-based active tab index. |
| `C_MSGBOX_CREATE` | — | C binding: `uintptr_t eulvgl_msgbox_create(const char *t, const char *b, int close)` — creates modal dialog. |
| `C_MSGBOX_ADD_BUTTON` | — | C binding: `uintptr_t eulvgl_msgbox_add_button(uintptr_t mb, const char *text)` — adds footer button. |
| `C_MSGBOX_CLOSE` | — | C binding: `void eulvgl_msgbox_close(uintptr_t mb)` — closes and frees modal dialog. |
| `C_SPINNER_CREATE` | — | C binding: `uintptr_t eulvgl_spinner_create(uintptr_t parent, uint32_t ms, uint32_t deg)` — creates spinner. |
| `C_ARC_CREATE` | — | C binding: `uintptr_t eulvgl_arc_create(uintptr_t parent, int min, int max, int val)` — creates arc widget. |
| `C_ARC_SET_VALUE` | — | C binding: `void eulvgl_arc_set_value(uintptr_t arc, int val)` — sets arc value. |
| `C_ARC_GET_VALUE` | — | C binding: `int eulvgl_arc_get_value(uintptr_t arc)` — gets arc value. |
| `C_SIZE_PERCENT` | — | C binding: `int eulvgl_size_percent(int pct)` — converts percentage to LVGL coord sentinel. |
| `C_SIZE_CONTENT` | — | C binding: `int eulvgl_size_content(void)` — returns `LV_SIZE_CONTENT` sentinel. |
| `C_GRID_FR` | — | C binding: `int eulvgl_grid_fr(int weight)` — converts flex ratio to `LV_GRID_FR(weight)`. |
| `C_GRID_CONTENT` | — | C binding: `int eulvgl_grid_content(void)` — returns `LV_GRID_CONTENT` sentinel. |
| `C_OBJ_SET_SIZE` | — | C binding: `void eulvgl_obj_set_size(uintptr_t obj, int w, int h)` — sets object width and height. |
| `C_OBJ_SET_WIDTH` | — | C binding: `void eulvgl_obj_set_width(uintptr_t obj, int w)` — sets object width. |
| `C_OBJ_SET_HEIGHT` | — | C binding: `void eulvgl_obj_set_height(uintptr_t obj, int h)` — sets object height. |
| `C_OBJ_GET_WIDTH` | — | C binding: `int eulvgl_obj_get_width(uintptr_t obj)` — returns computed width in pixels. |
| `C_OBJ_GET_HEIGHT` | — | C binding: `int eulvgl_obj_get_height(uintptr_t obj)` — returns computed height in pixels. |
| `C_OBJ_GET_X` | — | C binding: `int eulvgl_obj_get_x(uintptr_t obj)` — returns relative X offset in pixels. |
| `C_OBJ_GET_Y` | — | C binding: `int eulvgl_obj_get_y(uintptr_t obj)` — returns relative Y offset in pixels. |
| `C_OBJ_SET_POS` | — | C binding: `void eulvgl_obj_set_pos(uintptr_t obj, int x, int y)` — sets relative position (px). |
| `C_OBJ_CENTER` | — | C binding: `void eulvgl_obj_center(uintptr_t obj)` — centers object inside parent. |
| `C_OBJ_ALIGN` | — | C binding: `void eulvgl_obj_align(uintptr_t obj, int align, int xo, int yo)` — aligns object in parent. |
| `C_OBJ_SET_FLEX_FLOW` | — | C binding: `void eulvgl_obj_set_flex_flow(uintptr_t obj, int flow)` — sets Flexbox direction/wrap. |
| `C_OBJ_SET_FLEX_ALIGN` | — | C binding: `void eulvgl_obj_set_flex_align(uintptr_t obj, int m, int c, int t)` — sets Flexbox alignment. |
| `C_OBJ_SET_FLEX_GROW` | — | C binding: `void eulvgl_obj_set_flex_grow(uintptr_t obj, int grow)` — sets Flexbox grow factor. |
| `C_OBJ_SET_GRID` | — | C binding: `int eulvgl_obj_set_grid(uintptr_t obj, const int32_t *c, int nc, const int32_t *r, int nr)` — sets Grid tracks. |
| `C_OBJ_SET_GRID_CELL` | — | C binding: `void eulvgl_obj_set_grid_cell(...)` — places child inside a Grid cell. |
| `C_OBJ_SET_PAD_ALL` | — | C binding: `void eulvgl_obj_set_pad_all(uintptr_t obj, int pad)` — sets uniform inner padding. |
| `C_OBJ_SET_PAD` | — | C binding: `void eulvgl_obj_set_pad(uintptr_t obj, int t, int r, int b, int l)` — sets per-side padding. |
| `C_OBJ_SET_PAD_GAP` | — | C binding: `void eulvgl_obj_set_pad_gap(uintptr_t obj, int rg, int cg)` — sets Flexbox/Grid gaps. |
| `C_OBJ_SET_MARGIN_ALL` | — | C binding: `void eulvgl_obj_set_margin_all(uintptr_t obj, int m)` — sets uniform outer margin. |
| `C_OBJ_SET_MARGIN` | — | C binding: `void eulvgl_obj_set_margin(uintptr_t obj, int t, int r, int b, int l)` — sets per-side margin. |
| `C_OBJ_SET_BG_COLOR` | — | C binding: `void eulvgl_obj_set_bg_color(uintptr_t obj, uint32_t rgb, int opa)` — sets background color/opacity. |
| `C_OBJ_SET_TEXT_COLOR` | — | C binding: `void eulvgl_obj_set_text_color(uintptr_t obj, uint32_t rgb)` — sets text color. |
| `C_OBJ_SET_BORDER` | — | C binding: `void eulvgl_obj_set_border(uintptr_t obj, int w, uint32_t rgb, int opa)` — sets border style. |
| `C_OBJ_SET_RADIUS` | — | C binding: `void eulvgl_obj_set_radius(uintptr_t obj, int r)` — sets corner radius (px). |
| `C_OBJ_SET_OPA` | — | C binding: `void eulvgl_obj_set_opa(uintptr_t obj, int opa)` — sets overall widget opacity. |
| `C_OBJ_SET_FONT_SIZE` | — | C binding: `void eulvgl_obj_set_font_size(uintptr_t obj, int px)` — sets Montserrat font size (12–24 px). |
| `C_OBJ_SET_SHADOW` | — | C binding: `void eulvgl_obj_set_shadow(...)` — sets drop shadow parameters. |
| `C_ON_EVENT` | — | C binding: `int eulvgl_on_event(uintptr_t obj, int code, cb, uintptr_t ud)` — attaches raw C callback. |
| `C_OFF_EVENT` | — | C binding: `void eulvgl_off_event(int reg_id)` — removes event registration by ID. |
| `C_BIND_EVENT` | — | C binding: `int eulvgl_bind_event(uintptr_t obj, int code, uintptr_t tag)` — binds widget to event queue. |
| `C_POLL_EVENT` | — | C binding: `int eulvgl_poll_event(void)` — pops next queued event (`1` if available, `0` if empty). |
| `C_EVENT_OBJ` | — | C binding: `uintptr_t eulvgl_event_obj(void)` — returns widget handle of last polled event. |
| `C_EVENT_CODE` | — | C binding: `int eulvgl_event_code(void)` — returns event code of last polled event. |
| `C_EVENT_TAG` | — | C binding: `uintptr_t eulvgl_event_tag(void)` — returns user tag of last polled event. |

### Routines

#### `load_ext_library`

```euphoria
public function load_ext_library(sequence candidates, sequence display_name)
```

Locate and open a shared library using the canonical zero-config Bundle search
order (`<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
Never calls `SetDllDirectoryW` (thread-safe).

Parameters:
- `candidates`: sequence of library filenames to try (e.g. `{"libeulvgl.so", "libeulvgl.so.0"}`).
- `display_name`: human-readable package label (reserved for diagnostics).

Returns:
Non-zero `open_dll()` handle on success, or `0` if no candidate could be loaded.

#### `c_sym`

```euphoria
public function c_sym(sequence name)
```

Apply the `'+'` `cdecl` symbol prefix automatically on Windows 32-bit builds (`[EINS-002]`).

Parameters:
- `name`: bare exported C symbol name (without `'+'`).

Returns:
`"+" & name` on Windows 32-bit, or `name` unchanged on all other targets.

#### `make_c_callback`

```euphoria
public function make_c_callback(integer rid)
```

Create a portable C callback address from a Euphoria function routine ID.
Uses `{'+', rid}` (`cdecl`) automatically on Windows 32-bit (`[EINS-002]`).

Parameters:
- `rid`: Euphoria routine ID returned by `routine_id()` (must be a `function` or `type`, not a `procedure`).

Returns:
Callable C function pointer address suitable for `eulvgl_on_event()`.

#### `get_eulvgl_dll`

```euphoria
public function get_eulvgl_dll()
```

Lazily load and return the native `eu-lvgl` shared library handle, caching it
in `eulvgl_dll`. Aborts with a clear error message on `stderr` if not found.

Returns:
Non-zero `open_dll()` handle for `libeulvgl.so` or `eulvgl.dll`.

#### `lv_bind_func`

```euphoria
public function lv_bind_func(sequence name, sequence args, atom ret)
```

Bind a C function exported by `eulvgl` using portable `cdecl` naming (`c_sym()`).
Aborts with a diagnostic message if the symbol is missing.

Parameters:
- `name`: exported C function symbol name.
- `args`: sequence of `std/dll.e` parameter type constants.
- `ret`: `std/dll.e` return type constant.

Returns:
Integer C routine ID suitable for `c_func()`.

#### `lv_bind_proc`

```euphoria
public function lv_bind_proc(sequence name, sequence args)
```

Bind a C procedure (void return) exported by `eulvgl` using portable `cdecl` naming (`c_sym()`).
Aborts with a diagnostic message if the symbol is missing.

Parameters:
- `name`: exported C procedure symbol name.
- `args`: sequence of `std/dll.e` parameter type constants.

Returns:
Integer C routine ID suitable for `c_proc()`.

#### `lv_c_str`

```euphoria
public function lv_c_str(atom ptr)
```

Safely read a NUL-terminated C string from memory address `ptr`.

Parameters:
- `ptr`: C `const char*` address (`0` treated as empty string).

Returns:
Euphoria string sequence, or `""` when `ptr = 0`.
