--**
-- **Layer 2 — Widgets & Lifecycle API** (`namespace lvgl_widgets`).
--
-- Exposes detailed control over lifecycle, theme, screens, containers, and all
-- widgets while abstracting away raw C string allocations (`allocate_string`,
-- `free`, `peek_string`).
--
-- Indices in this layer (`lvgl_dropdown_*`, `lvgl_table_*`, `lvgl_tabview_*`,
-- `lvgl_obj_child`) are **0-based** to match LVGL documentation. For a simpler
-- declarative API with 1-based indices and integer widget IDs, use `ui.e`.

namespace lvgl_widgets

include std/machine.e
include ext/lvgl/loader.e

public constant
	-- Wrap long label text onto multiple lines.
	LABEL_LONG_WRAP        = 0,
	-- Replace overflowing label text with ellipsis (`...`).
	LABEL_LONG_DOTS        = 1,
	-- Scroll overflowing label text back and forth horizontally.
	LABEL_LONG_SCROLL      = 2,
	-- Scroll overflowing label text circularly in a continuous marquee.
	LABEL_LONG_SCROLL_CIRC = 3,
	-- Clip overflowing label text at the widget boundary.
	LABEL_LONG_CLIP        = 4,
	-- Empty chart (hide series drawing).
	CHART_TYPE_NONE        = 0,
	-- Connected line chart.
	CHART_TYPE_LINE        = 1,
	-- Vertical bar chart.
	CHART_TYPE_BAR         = 2,
	-- Scatter plot chart.
	CHART_TYPE_SCATTER     = 3,
	-- Update window contents only after mouse button release on resize.
	RESIZE_DEFERRED        = 0,
	-- Continuously re-render window contents while dragging borders (default).
	RESIZE_REALTIME        = 1

function normalize_options(object opts)
	if length(opts) = 0 then
		return ""
	end if
	if integer(opts[1]) then
		return opts
	end if
	sequence out = ""
	for i = 1 to length(opts) do
		if i > 1 then
			out &= "\n"
		end if
		out &= opts[i]
	end for
	return out
end function

-- ============================================================================
-- Version & Diagnostics
-- ============================================================================

--**
-- Return the `eu-lvgl` library version string.
--
-- Returns:
-- Version string (e.g. `"0.1.0-dev"`).
public function lvgl_version()
	return lv_c_str(c_func(C_VERSION, {}))
end function

--**
-- Return the embedded LVGL engine version string.
--
-- Returns:
-- Version string (e.g. `"9.6.1"`).
public function lvgl_engine_version()
	return lv_c_str(c_func(C_LVGL_VERSION, {}))
end function

--**
-- Return the embedded SDL3 version packed as an integer.
--
-- Returns:
-- Integer encoded as `MAJOR*1000000 + MINOR*1000 + PATCH` (e.g. `3004022` for `3.4.22`).
public function lvgl_sdl_version()
	return c_func(C_SDL_VERSION, {})
end function

--**
-- Return the last error message recorded on the calling thread (thread-local).
--
-- Returns:
-- UTF-8 error message string, or `""` if no error has been recorded.
public function lvgl_last_error()
	return lv_c_str(c_func(C_LAST_ERROR, {}))
end function

-- ============================================================================
-- Lifecycle & Window
-- ============================================================================

--**
-- Initialize SDL3 video, register the thread-safe custom wake event (before
-- spawning any worker threads), create the resizable window, and initialize
-- LVGL 9.x with the selected default theme.
--
-- Parameters:
-- - `title`: window title bar text (default `"eu-lvgl"`).
-- - `width`: initial window width in pixels (default `800`).
-- - `height`: initial window height in pixels (default `600`).
-- - `dark_mode`: `1` for dark theme (default), `0` for light theme.
--
-- Returns:
-- `0` on success, negative on failure (inspect `lvgl_last_error()`).
--
-- Example:
-- ```euphoria
-- if lvgl_init("My Window", 800, 600, 1) != 0 then
--     puts(2, lvgl_last_error() & "\n")
--     abort(1)
-- end if
-- ```
public function lvgl_init(sequence title = "eu-lvgl", integer width = 800, integer height = 600, integer dark_mode = 1)
	atom p = allocate_string(title)
	integer rc = c_func(C_INIT, {p, width, height, dark_mode})
	free(p)
	return rc
end function

--**
-- Process LVGL timers/rendering and wait up to `max_wait_ms` for SDL events.
-- Respects LVGL's next timer deadline to stay near 0% CPU when idle.
--
-- Parameters:
-- - `max_wait_ms`: max milliseconds to sleep in `SDL_WaitEventTimeout()` (default `16`; `-1` lets LVGL decide up to `500 ms`).
--
-- Returns:
-- `1` while the UI runtime is active, `0` after quit request or shutdown.
public function lvgl_step(integer max_wait_ms = 16)
	return c_func(C_STEP, {max_wait_ms})
end function

--**
-- Thread-safe wake signal to break `lvgl_step()` out of its wait immediately.
-- Guarded by an atomic running flag and lock, so calls before `lvgl_init()`,
-- concurrently during `lvgl_shutdown()`, or after shutdown are safe no-ops (`[RISK-061]`).
--
-- Returns:
-- `0` if posted (or safely skipped when not running), negative on SDL push error.
public function lvgl_wake()
	return c_func(C_WAKE, {})
end function

--**
-- Request the main event loop to stop cleanly on the next iteration.
public procedure lvgl_request_quit()
	c_proc(C_REQUEST_QUIT, {})
end procedure

--**
-- Check whether the UI runtime is currently initialized and running.
--
-- Returns:
-- `1` while active, `0` before init or after quit/shutdown.
public function lvgl_is_running()
	return c_func(C_IS_RUNNING, {})
end function

--**
-- Query the current window framebuffer dimensions.
--
-- Returns:
-- 2-element sequence `{width, height}` in pixels.
public function lvgl_window_size()
	return {c_func(C_WINDOW_WIDTH, {}), c_func(C_WINDOW_HEIGHT, {})}
end function

--**
-- Read a raw `XRGB8888` pixel value from the internal framebuffer. Useful for
-- headless visual regression checks and diagnostics.
--
-- Parameters:
-- - `x`: horizontal pixel coordinate (`0 .. width - 1`).
-- - `y`: vertical pixel coordinate (`0 .. height - 1`).
--
-- Returns:
-- Packed `0xXXRRGGBB` pixel value, or `0` if out of bounds or not initialized.
public function lvgl_pixel(integer x, integer y)
	return c_func(C_PIXEL, {x, y})
end function

--**
-- Update the window title bar text at runtime.
--
-- Parameters:
-- - `title`: new UTF-8 window title.
public procedure lvgl_set_window_title(sequence title)
	atom p = allocate_string(title)
	c_proc(C_SET_WINDOW_TITLE, {p})
	free(p)
end procedure

--**
-- Choose how the window redraws while the user drags a resize border.
--
-- Parameters:
-- - `mode`: `RESIZE_REALTIME` (`1`, default — smooth continuous redraw via
--   `SDL_AddEventWatch`) or `RESIZE_DEFERRED` (`0` — redraw only after release).
public procedure lvgl_set_resize_mode(integer mode)
	c_proc(C_SET_RESIZE_MODE, {mode})
end procedure

--**
-- Return the active window resize redraw mode.
--
-- Returns:
-- `RESIZE_REALTIME` (`1`) or `RESIZE_DEFERRED` (`0`).
public function lvgl_get_resize_mode()
	return c_func(C_GET_RESIZE_MODE, {})
end function

--**
-- Switch between dark and light themes at runtime with optional RGB accent colors.
--
-- Parameters:
-- - `dark_mode`: `1` for dark theme (default), `0` for light theme.
-- - `primary_rgb`: primary accent color `0xRRGGBB` (`0` uses default blue).
-- - `secondary_rgb`: secondary accent color `0xRRGGBB` (`0` uses default teal).
public procedure lvgl_set_theme(integer dark_mode = 1, atom primary_rgb = 0, atom secondary_rgb = 0)
	c_proc(C_SET_THEME, {dark_mode, primary_rgb, secondary_rgb})
end procedure

--**
-- Tear down LVGL, destroy SDL window/renderer/textures, and call `SDL_Quit()`.
-- Safe to call multiple times (idempotent).
public procedure lvgl_shutdown()
	c_proc(C_SHUTDOWN, {})
end procedure

-- ============================================================================
-- Screens, Containers & Generic Object Operations
-- ============================================================================

--**
-- Return the handle of the currently active screen object.
--
-- Returns:
-- Screen handle, or `0` if LVGL is not initialized.
public function lvgl_screen_active()
	return c_func(C_SCREEN_ACTIVE, {})
end function

--**
-- Create a new detached screen object for multi-screen applications.
--
-- Returns:
-- New screen handle, or `0` on failure.
public function lvgl_screen_create()
	return c_func(C_SCREEN_CREATE, {})
end function

--**
-- Switch the active displayed screen to `scr`.
--
-- Parameters:
-- - `scr`: screen handle returned by `lvgl_screen_create()` or `lvgl_screen_active()`.
public procedure lvgl_screen_load(atom scr)
	c_proc(C_SCREEN_LOAD, {scr})
end procedure

--**
-- Create a base styled LVGL object (visible background & border from active theme).
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
--
-- Returns:
-- New object handle, or `0` on failure.
public function lvgl_obj_create(atom parent = 0)
	return c_func(C_OBJ_CREATE, {parent})
end function

--**
-- Create a transparent, borderless, zero-padding container panel (ideal for
-- Flexbox or Grid layout grouping).
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
--
-- Returns:
-- New panel handle, or `0` on failure.
public function lvgl_panel_create(atom parent = 0)
	return c_func(C_PANEL_CREATE, {parent})
end function

--**
-- Delete a widget and all of its children recursively.
--
-- Parameters:
-- - `obj`: widget handle to delete.
public procedure lvgl_obj_delete(atom obj)
	c_proc(C_OBJ_DELETE, {obj})
end procedure

--**
-- Delete all children inside a container while keeping the container itself.
--
-- Parameters:
-- - `obj`: container widget handle.
public procedure lvgl_obj_clean(atom obj)
	c_proc(C_OBJ_CLEAN, {obj})
end procedure

--**
-- Enable or disable user interaction on a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `enabled`: `1` to enable interaction, `0` to disable (`LV_STATE_DISABLED`).
public procedure lvgl_obj_set_enabled(atom obj, integer enabled)
	c_proc(C_OBJ_SET_ENABLED, {obj, enabled})
end procedure

--**
-- Query whether a widget is enabled.
--
-- Parameters:
-- - `obj`: widget handle.
--
-- Returns:
-- `1` if enabled, `0` if disabled or invalid.
public function lvgl_obj_is_enabled(atom obj)
	return c_func(C_OBJ_IS_ENABLED, {obj})
end function

--**
-- Show or hide a widget without destroying it.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `visible`: `1` to show, `0` to hide.
public procedure lvgl_obj_set_visible(atom obj, integer visible)
	c_proc(C_OBJ_SET_VISIBLE, {obj, visible})
end procedure

--**
-- Query whether a widget is visible.
--
-- Parameters:
-- - `obj`: widget handle.
--
-- Returns:
-- `1` if visible, `0` if hidden or invalid.
public function lvgl_obj_is_visible(atom obj)
	return c_func(C_OBJ_IS_VISIBLE, {obj})
end function

--**
-- Set the `LV_STATE_CHECKED` state on a widget (checkbox, switch, toggle button).
--
-- Parameters:
-- - `obj`: widget handle.
-- - `checked`: `1` for checked, `0` for unchecked.
public procedure lvgl_obj_set_checked(atom obj, integer checked)
	c_proc(C_OBJ_SET_CHECKED, {obj, checked})
end procedure

--**
-- Query whether a widget has the `LV_STATE_CHECKED` state.
--
-- Parameters:
-- - `obj`: widget handle.
--
-- Returns:
-- `1` if checked, `0` otherwise.
public function lvgl_obj_is_checked(atom obj)
	return c_func(C_OBJ_IS_CHECKED, {obj})
end function

--**
-- Enable or disable pointer clicking on a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `clickable`: `1` to accept clicks, `0` to ignore pointer clicks.
public procedure lvgl_obj_set_clickable(atom obj, integer clickable)
	c_proc(C_OBJ_SET_CLICKABLE, {obj, clickable})
end procedure

--**
-- Enable or disable scrolling on a container widget.
--
-- Parameters:
-- - `obj`: container widget handle.
-- - `scrollable`: `1` to allow scrolling, `0` to disable scrollbars/scrolling.
public procedure lvgl_obj_set_scrollable(atom obj, integer scrollable)
	c_proc(C_OBJ_SET_SCROLLABLE, {obj, scrollable})
end procedure

--**
-- Return the number of direct children attached to a container.
--
-- Parameters:
-- - `obj`: container widget handle.
--
-- Returns:
-- Direct child count (`>= 0`).
public function lvgl_obj_child_count(atom obj)
	return c_func(C_OBJ_GET_CHILD_COUNT, {obj})
end function

--**
-- Return a direct child handle by 0-based index.
--
-- Parameters:
-- - `obj`: container widget handle.
-- - `index`: 0-based child index (negative indices count from the end in LVGL).
--
-- Returns:
-- Child widget handle, or `0` if out of bounds.
public function lvgl_obj_child(atom obj, integer index)
	return c_func(C_OBJ_GET_CHILD, {obj, index})
end function

--**
-- Add a widget to the default keyboard focus group (`Tab` / `Shift+Tab` navigation).
--
-- Parameters:
-- - `obj`: interactive widget handle.
public procedure lvgl_group_add(atom obj)
	c_proc(C_GROUP_ADD, {obj})
end procedure

--**
-- Move keyboard focus to the next widget in the default focus group.
public procedure lvgl_focus_next()
	c_proc(C_FOCUS_NEXT, {})
end procedure

--**
-- Move keyboard focus to the previous widget in the default focus group.
public procedure lvgl_focus_prev()
	c_proc(C_FOCUS_PREV, {})
end procedure

-- ============================================================================
-- Widgets
-- ============================================================================

--**
-- Create a UTF-8 text label widget.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `text`: initial UTF-8 text (default `""`).
--
-- Returns:
-- Label handle, or `0` on failure.
public function lvgl_label_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_LABEL_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Replace a label's UTF-8 text.
--
-- Parameters:
-- - `lbl`: label handle.
-- - `text`: new UTF-8 text.
public procedure lvgl_label_set_text(atom lbl, sequence text)
	atom p = allocate_string(text)
	c_proc(C_LABEL_SET_TEXT, {lbl, p})
	free(p)
end procedure

--**
-- Read a label's current UTF-8 text.
--
-- Parameters:
-- - `lbl`: label handle.
--
-- Returns:
-- UTF-8 text string (`""` if invalid).
public function lvgl_label_get_text(atom lbl)
	return lv_c_str(c_func(C_LABEL_GET_TEXT, {lbl}))
end function

--**
-- Configure how a label handles text wider than its container.
--
-- Parameters:
-- - `lbl`: label handle.
-- - `mode`: one of `LABEL_LONG_WRAP`, `LABEL_LONG_DOTS`, `LABEL_LONG_SCROLL`, `LABEL_LONG_SCROLL_CIRC`, or `LABEL_LONG_CLIP`.
public procedure lvgl_label_set_long_mode(atom lbl, integer mode)
	c_proc(C_LABEL_SET_LONG_MODE, {lbl, mode})
end procedure

--**
-- Create a clickable button with an optional centered label child.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `text`: optional caption string (default `""`).
--
-- Returns:
-- Button handle, or `0` on failure.
public function lvgl_button_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_BUTTON_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Set or create the caption label inside a button.
--
-- Parameters:
-- - `btn`: button handle.
-- - `text`: new UTF-8 caption text.
public procedure lvgl_button_set_text(atom btn, sequence text)
	atom p = allocate_string(text)
	c_proc(C_BUTTON_SET_TEXT, {btn, p})
	free(p)
end procedure

--**
-- Read the caption text of a button's inner label.
--
-- Parameters:
-- - `btn`: button handle.
--
-- Returns:
-- UTF-8 caption string, or `""` if the button has no label child.
public function lvgl_button_get_text(atom btn)
	return lv_c_str(c_func(C_BUTTON_GET_TEXT, {btn}))
end function

--**
-- Create a single-line or multi-line text input widget.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `placeholder`: hint text displayed when empty (default `""`).
-- - `one_line`: `1` for single-line input (default), `0` for multi-line editor.
--
-- Returns:
-- TextArea handle, or `0` on failure.
public function lvgl_textarea_create(atom parent = 0, sequence placeholder = "", integer one_line = 1)
	atom p = allocate_string(placeholder)
	atom h = c_func(C_TEXTAREA_CREATE, {parent, p, one_line})
	free(p)
	return h
end function

--**
-- Replace the text inside a TextArea.
--
-- Parameters:
-- - `ta`: TextArea handle.
-- - `text`: new UTF-8 text.
public procedure lvgl_textarea_set_text(atom ta, sequence text)
	atom p = allocate_string(text)
	c_proc(C_TEXTAREA_SET_TEXT, {ta, p})
	free(p)
end procedure

--**
-- Read the current text inside a TextArea.
--
-- Parameters:
-- - `ta`: TextArea handle.
--
-- Returns:
-- UTF-8 text string (`""` if invalid).
public function lvgl_textarea_get_text(atom ta)
	return lv_c_str(c_func(C_TEXTAREA_GET_TEXT, {ta}))
end function

--**
-- Set placeholder hint text displayed when a TextArea is empty.
--
-- Parameters:
-- - `ta`: TextArea handle.
-- - `placeholder`: UTF-8 placeholder string.
public procedure lvgl_textarea_set_placeholder(atom ta, sequence placeholder)
	atom p = allocate_string(placeholder)
	c_proc(C_TEXTAREA_SET_PLACEHOLDER, {ta, p})
	free(p)
end procedure

--**
-- Enable or disable masked password entry mode on a TextArea.
--
-- Parameters:
-- - `ta`: TextArea handle.
-- - `enabled`: `1` to mask characters, `0` to display plain text.
public procedure lvgl_textarea_set_password_mode(atom ta, integer enabled)
	c_proc(C_TEXTAREA_SET_PASSWORD, {ta, enabled})
end procedure

--**
-- Limit the maximum number of characters accepted by a TextArea.
--
-- Parameters:
-- - `ta`: TextArea handle.
-- - `max_len`: max character count (`0` = unlimited).
public procedure lvgl_textarea_set_max_length(atom ta, integer max_len)
	c_proc(C_TEXTAREA_SET_MAX_LENGTH, {ta, max_len})
end procedure

--**
-- Restrict accepted characters in a TextArea (e.g. `"0123456789.-"`).
--
-- Parameters:
-- - `ta`: TextArea handle.
-- - `chars`: string listing all allowed characters (`""` allows all).
public procedure lvgl_textarea_set_accepted_chars(atom ta, sequence chars)
	atom p = allocate_string(chars)
	c_proc(C_TEXTAREA_SET_ACCEPTED, {ta, p})
	free(p)
end procedure

--**
-- Create a multi-line monospace code editor with a synchronized line-number
-- gutter. Uses a native OS monospace TrueType font when available (falling
-- back to `unscii-16` / UI font) and automatically follows dynamic themes.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `text`: initial UTF-8 code content (default `""`).
--
-- Returns:
-- Code editor handle, or `0` on failure.
--
-- Example:
-- ```euphoria
-- atom ed = lvgl_code_editor_create(scr, "puts(1, \"Hello\\n\")")
-- lvgl_set_size(ed, lvgl_pct(100), 260)
-- ```
public function lvgl_code_editor_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_CODE_ED_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Replace the code editor's UTF-8 content and refresh its line-number gutter.
--
-- Parameters:
-- - `ed`: code editor handle.
-- - `text`: new UTF-8 text.
public procedure lvgl_code_editor_set_text(atom ed, sequence text)
	atom p = allocate_string(text)
	c_proc(C_CODE_ED_SET_TEXT, {ed, p})
	free(p)
end procedure

--**
-- Read the current UTF-8 text inside a code editor.
--
-- Parameters:
-- - `ed`: code editor handle.
--
-- Returns:
-- UTF-8 text string (`""` if invalid).
public function lvgl_code_editor_get_text(atom ed)
	return lv_c_str(c_func(C_CODE_ED_GET_TEXT, {ed}))
end function

--**
-- Toggle read-only mode on a code editor (keeps mouse scrolling active while
-- blocking edits and hiding the cursor).
--
-- Parameters:
-- - `ed`: code editor handle.
-- - `readonly`: `1` for read-only viewing, `0` for editing.
public procedure lvgl_code_editor_set_readonly(atom ed, integer readonly)
	c_proc(C_CODE_ED_SET_READONLY, {ed, readonly})
end procedure

--**
-- Return the current number of lines in the code editor.
--
-- Parameters:
-- - `ed`: code editor handle.
--
-- Returns:
-- Line count (`>= 1` for a valid editor, `0` if invalid).
public function lvgl_code_editor_get_line_count(atom ed)
	return c_func(C_CODE_ED_GET_LINES, {ed})
end function

--**
-- Change the monospace font size used in both the code editor and its
-- line-number gutter.
--
-- Parameters:
-- - `ed`: code editor handle.
-- - `px`: desired font size in pixels (mapped to `12`, `14`, `16`, `18`, `20`, or `24`).
public procedure lvgl_code_editor_set_font_size(atom ed, integer px)
	c_proc(C_CODE_ED_SET_FONT_SIZE, {ed, px})
end procedure

--**
-- Return the internal `lv_textarea` handle inside a code editor (useful for
-- binding `EVENT_VALUE_CHANGED` or adding to a custom focus group).
--
-- Parameters:
-- - `ed`: code editor handle.
--
-- Returns:
-- Internal TextArea handle, or `0` if invalid.
public function lvgl_code_editor_get_textarea(atom ed)
	return c_func(C_CODE_ED_GET_TEXTAREA, {ed})
end function

--**
-- Create a checkbox with label text.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `text`: checkbox label text (default `""`).
--
-- Returns:
-- Checkbox handle, or `0` on failure.
public function lvgl_checkbox_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_CHECKBOX_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Update a checkbox's label text.
--
-- Parameters:
-- - `cb`: checkbox handle.
-- - `text`: new UTF-8 label text.
public procedure lvgl_checkbox_set_text(atom cb, sequence text)
	atom p = allocate_string(text)
	c_proc(C_CHECKBOX_SET_TEXT, {cb, p})
	free(p)
end procedure

--**
-- Query whether a checkbox is checked.
--
-- Parameters:
-- - `cb`: checkbox handle.
--
-- Returns:
-- `1` if checked, `0` otherwise.
public function lvgl_checkbox_is_checked(atom cb)
	return c_func(C_CHECKBOX_IS_CHECKED, {cb})
end function

--**
-- Set a checkbox's checked state.
--
-- Parameters:
-- - `cb`: checkbox handle.
-- - `checked`: `1` (checked) or `0` (unchecked).
public procedure lvgl_checkbox_set_checked(atom cb, integer checked)
	c_proc(C_CHECKBOX_SET_CHECKED, {cb, checked})
end procedure

--**
-- Create a toggle switch widget.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
--
-- Returns:
-- Switch handle, or `0` on failure.
public function lvgl_switch_create(atom parent = 0)
	return c_func(C_SWITCH_CREATE, {parent})
end function

--**
-- Query whether a toggle switch is on.
--
-- Parameters:
-- - `sw`: switch handle.
--
-- Returns:
-- `1` if on, `0` otherwise.
public function lvgl_switch_is_checked(atom sw)
	return c_func(C_SWITCH_IS_CHECKED, {sw})
end function

--**
-- Set a toggle switch's state.
--
-- Parameters:
-- - `sw`: switch handle.
-- - `checked`: `1` (on) or `0` (off).
public procedure lvgl_switch_set_checked(atom sw, integer checked)
	c_proc(C_SWITCH_SET_CHECKED, {sw, checked})
end procedure

--**
-- Create a numeric slider widget.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `min_val`: minimum range value (default `0`).
-- - `max_val`: maximum range value (default `100`).
-- - `val`: initial slider value (default `0`).
--
-- Returns:
-- Slider handle, or `0` on failure.
public function lvgl_slider_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
	return c_func(C_SLIDER_CREATE, {parent, min_val, max_val, val})
end function

--**
-- Set a slider's value.
--
-- Parameters:
-- - `slider`: slider handle.
-- - `val`: target integer value.
-- - `anim`: `1` to animate the transition, `0` to jump immediately (default `0`).
public procedure lvgl_slider_set_value(atom slider, integer val, integer anim = 0)
	c_proc(C_SLIDER_SET_VALUE, {slider, val, anim})
end procedure

--**
-- Read a slider's current value.
--
-- Parameters:
-- - `slider`: slider handle.
--
-- Returns:
-- Current integer value (`0` if invalid).
public function lvgl_slider_get_value(atom slider)
	return c_func(C_SLIDER_GET_VALUE, {slider})
end function

--**
-- Update a slider's minimum and maximum bounds.
--
-- Parameters:
-- - `slider`: slider handle.
-- - `min_val`: new minimum integer value.
-- - `max_val`: new maximum integer value.
public procedure lvgl_slider_set_range(atom slider, integer min_val, integer max_val)
	c_proc(C_SLIDER_SET_RANGE, {slider, min_val, max_val})
end procedure

--**
-- Create a progress bar widget.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `min_val`: minimum value (default `0`).
-- - `max_val`: maximum value (default `100`).
-- - `val`: initial value (default `0`).
--
-- Returns:
-- Bar handle, or `0` on failure.
public function lvgl_bar_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
	return c_func(C_BAR_CREATE, {parent, min_val, max_val, val})
end function

--**
-- Set a progress bar's value.
--
-- Parameters:
-- - `bar`: bar handle.
-- - `val`: target integer value.
-- - `anim`: `1` to animate, `0` to update immediately (default `0`).
public procedure lvgl_bar_set_value(atom bar, integer val, integer anim = 0)
	c_proc(C_BAR_SET_VALUE, {bar, val, anim})
end procedure

--**
-- Read a progress bar's current value.
--
-- Parameters:
-- - `bar`: bar handle.
--
-- Returns:
-- Current integer value (`0` if invalid).
public function lvgl_bar_get_value(atom bar)
	return c_func(C_BAR_GET_VALUE, {bar})
end function

--**
-- Update a progress bar's minimum and maximum bounds.
--
-- Parameters:
-- - `bar`: bar handle.
-- - `min_val`: new minimum integer value.
-- - `max_val`: new maximum integer value.
public procedure lvgl_bar_set_range(atom bar, integer min_val, integer max_val)
	c_proc(C_BAR_SET_RANGE, {bar, min_val, max_val})
end procedure

--**
-- Create a dropdown menu widget. Selection indices in Layer 2 are **0-based**.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `options`: sequence of option strings (`{"One", "Two"}`) or a newline-delimited string (`"One\nTwo"`).
--
-- Returns:
-- Dropdown handle, or `0` on failure.
public function lvgl_dropdown_create(atom parent = 0, object options = {})
	atom p = allocate_string(normalize_options(options))
	atom h = c_func(C_DROPDOWN_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Replace all options in a dropdown menu.
--
-- Parameters:
-- - `dd`: dropdown handle.
-- - `options`: sequence of option strings or newline-delimited string.
public procedure lvgl_dropdown_set_options(atom dd, object options)
	atom p = allocate_string(normalize_options(options))
	c_proc(C_DROPDOWN_SET_OPTIONS, {dd, p})
	free(p)
end procedure

--**
-- Select a dropdown option by **0-based** index.
--
-- Parameters:
-- - `dd`: dropdown handle.
-- - `index`: 0-based option index.
public procedure lvgl_dropdown_set_selected(atom dd, integer index)
	c_proc(C_DROPDOWN_SET_SELECTED, {dd, index})
end procedure

--**
-- Get the **0-based** index of the currently selected dropdown option.
--
-- Parameters:
-- - `dd`: dropdown handle.
--
-- Returns:
-- 0-based option index (`0` if invalid).
public function lvgl_dropdown_get_selected(atom dd)
	return c_func(C_DROPDOWN_GET_SELECTED, {dd})
end function

--**
-- Get the display text of the currently selected dropdown option.
--
-- Parameters:
-- - `dd`: dropdown handle.
--
-- Returns:
-- Selected option UTF-8 string (`""` if invalid).
public function lvgl_dropdown_get_selected_text(atom dd)
	return lv_c_str(c_func(C_DROPDOWN_GET_SEL_TEXT, {dd}))
end function

--**
-- Create a scrollable vertical list container (built on a Flexbox column to
-- avoid LVGL 9.6's deprecated `lv_list`).
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
--
-- Returns:
-- List container handle, or `0` on failure.
public function lvgl_list_create(atom parent = 0)
	return c_func(C_LIST_CREATE, {parent})
end function

--**
-- Append a non-clickable section header label to a list.
--
-- Parameters:
-- - `list`: list handle returned by `lvgl_list_create()`.
-- - `text`: section heading text.
--
-- Returns:
-- Header label handle, or `0` on failure.
public function lvgl_list_add_text(atom list, sequence text)
	atom p = allocate_string(text)
	atom h = c_func(C_LIST_ADD_TEXT, {list, p})
	free(p)
	return h
end function

--**
-- Append a full-width clickable button item to a list.
--
-- Parameters:
-- - `list`: list handle returned by `lvgl_list_create()`.
-- - `text`: item caption text.
--
-- Returns:
-- List button item handle, or `0` on failure.
public function lvgl_list_add_button(atom list, sequence text)
	atom p = allocate_string(text)
	atom h = c_func(C_LIST_ADD_BUTTON, {list, p})
	free(p)
	return h
end function

--**
-- Read the caption text of a button item inside a list.
--
-- Parameters:
-- - `list`: list handle.
-- - `btn`: button item handle returned by `lvgl_list_add_button()`.
--
-- Returns:
-- Item caption UTF-8 string (`""` if invalid).
public function lvgl_list_get_button_text(atom list, atom btn)
	return lv_c_str(c_func(C_LIST_GET_BUTTON_TEXT, {list, btn}))
end function

--**
-- Create a table widget with fixed initial row and column counts.
-- Row and column indices are **0-based**.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `rows`: number of rows (default `1`).
-- - `cols`: number of columns (default `1`).
--
-- Returns:
-- Table handle, or `0` on failure.
public function lvgl_table_create(atom parent = 0, integer rows = 1, integer cols = 1)
	return c_func(C_TABLE_CREATE, {parent, rows, cols})
end function

--**
-- Resize a table's row and column counts.
--
-- Parameters:
-- - `table`: table handle.
-- - `rows`: new row count.
-- - `cols`: new column count.
public procedure lvgl_table_set_size(atom table, integer rows, integer cols)
	c_proc(C_TABLE_SET_SIZE, {table, rows, cols})
end procedure

--**
-- Set the UTF-8 text of table cell `(row, col)` (0-based).
--
-- Parameters:
-- - `table`: table handle.
-- - `row`: 0-based row index.
-- - `col`: 0-based column index.
-- - `text`: new cell text.
public procedure lvgl_table_set_cell(atom table, integer row, integer col, sequence text)
	atom p = allocate_string(text)
	c_proc(C_TABLE_SET_CELL, {table, row, col, p})
	free(p)
end procedure

--**
-- Read the UTF-8 text of table cell `(row, col)` (0-based).
--
-- Parameters:
-- - `table`: table handle.
-- - `row`: 0-based row index.
-- - `col`: 0-based column index.
--
-- Returns:
-- Cell text string (`""` if invalid).
public function lvgl_table_get_cell(atom table, integer row, integer col)
	return lv_c_str(c_func(C_TABLE_GET_CELL, {table, row, col}))
end function

--**
-- Set the width of a table column in pixels.
--
-- Parameters:
-- - `table`: table handle.
-- - `col`: 0-based column index.
-- - `width`: column width in pixels.
public procedure lvgl_table_set_col_width(atom table, integer col, integer width)
	c_proc(C_TABLE_SET_COL_WIDTH, {table, col, width})
end procedure

--**
-- Create a chart widget for plotting time-series or categorical data.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `chart_type`: `CHART_TYPE_LINE` (default), `CHART_TYPE_BAR`, `CHART_TYPE_SCATTER`, or `CHART_TYPE_NONE`.
-- - `point_count`: number of data points displayed per series (default `20`).
--
-- Returns:
-- Chart handle, or `0` on failure.
--
-- Example:
-- ```euphoria
-- atom ch = lvgl_chart_create(scr, CHART_TYPE_LINE, 10)
-- lvgl_chart_set_range(ch, 0, 100)
-- atom s = lvgl_chart_add_series(ch, COLOR_PRIMARY)
-- lvgl_chart_set_next_value(ch, s, 42)
-- lvgl_chart_refresh(ch)
-- ```
public function lvgl_chart_create(atom parent = 0, integer chart_type = CHART_TYPE_LINE, integer point_count = 20)
	return c_func(C_CHART_CREATE, {parent, chart_type, point_count})
end function

--**
-- Set the primary Y-axis range of a chart.
--
-- Parameters:
-- - `chart`: chart handle.
-- - `min_val`: minimum Y value.
-- - `max_val`: maximum Y value.
public procedure lvgl_chart_set_range(atom chart, integer min_val, integer max_val)
	c_proc(C_CHART_SET_RANGE, {chart, min_val, max_val})
end procedure

--**
-- Add a new colored data series to a chart.
--
-- Parameters:
-- - `chart`: chart handle.
-- - `color_rgb`: 24-bit `0xRRGGBB` color (e.g. `COLOR_PRIMARY`).
--
-- Returns:
-- Series handle for `lvgl_chart_set_next_value()`, or `0` on failure.
public function lvgl_chart_add_series(atom chart, atom color_rgb)
	return c_func(C_CHART_ADD_SERIES, {chart, color_rgb})
end function

--**
-- Append the next integer sample to a chart series (shifting older points left).
--
-- Parameters:
-- - `chart`: chart handle.
-- - `series`: series handle returned by `lvgl_chart_add_series()`.
-- - `val`: integer sample value.
public procedure lvgl_chart_set_next_value(atom chart, atom series, integer val)
	c_proc(C_CHART_SET_NEXT_VALUE, {chart, series, val})
end procedure

--**
-- Trigger chart redrawing after updating one or more series values.
--
-- Parameters:
-- - `chart`: chart handle.
public procedure lvgl_chart_refresh(atom chart)
	c_proc(C_CHART_REFRESH, {chart})
end procedure

--**
-- Create a tabbed view container.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
--
-- Returns:
-- TabView handle, or `0` on failure.
public function lvgl_tabview_create(atom parent = 0)
	return c_func(C_TABVIEW_CREATE, {parent})
end function

--**
-- Add a named tab page to a TabView.
--
-- Parameters:
-- - `tv`: TabView handle.
-- - `name`: tab button caption.
--
-- Returns:
-- Content container handle for the newly created tab page, or `0` on failure.
public function lvgl_tabview_add_tab(atom tv, sequence name)
	atom p = allocate_string(name)
	atom h = c_func(C_TABVIEW_ADD_TAB, {tv, p})
	free(p)
	return h
end function

--**
-- Switch the active tab by **0-based** index.
--
-- Parameters:
-- - `tv`: TabView handle.
-- - `index`: 0-based tab index.
-- - `anim`: `1` to animate slide transition, `0` to switch immediately (default `0`).
public procedure lvgl_tabview_set_active(atom tv, integer index, integer anim = 0)
	c_proc(C_TABVIEW_SET_ACTIVE, {tv, index, anim})
end procedure

--**
-- Read the **0-based** index of the active tab.
--
-- Parameters:
-- - `tv`: TabView handle.
--
-- Returns:
-- 0-based tab index (`0` if invalid).
public function lvgl_tabview_get_active(atom tv)
	return c_func(C_TABVIEW_GET_ACTIVE, {tv})
end function

--**
-- Create a modal message box overlay dialog.
--
-- Parameters:
-- - `title`: header title text.
-- - `body`: body message text.
-- - `add_close_btn`: `1` to add a top-right close button (default), `0` to omit it.
--
-- Returns:
-- MsgBox handle, or `0` on failure.
public function lvgl_msgbox_create(sequence title, sequence body, integer add_close_btn = 1)
	atom pt = allocate_string(title)
	atom pb = allocate_string(body)
	atom h = c_func(C_MSGBOX_CREATE, {pt, pb, add_close_btn})
	free(pt)
	free(pb)
	return h
end function

--**
-- Add a footer action button to a modal message box.
--
-- Parameters:
-- - `mbox`: MsgBox handle.
-- - `text`: button caption text.
--
-- Returns:
-- Footer button handle (can be bound with `lvgl_bind_event()`), or `0` on failure.
public function lvgl_msgbox_add_button(atom mbox, sequence text)
	atom p = allocate_string(text)
	atom h = c_func(C_MSGBOX_ADD_BUTTON, {mbox, p})
	free(p)
	return h
end function

--**
-- Close and destroy a modal message box.
--
-- Parameters:
-- - `mbox`: MsgBox handle returned by `lvgl_msgbox_create()`.
public procedure lvgl_msgbox_close(atom mbox)
	c_proc(C_MSGBOX_CLOSE, {mbox})
end procedure

--**
-- Create an animated circular loading spinner.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `spin_time_ms`: full rotation duration in milliseconds (default `1000`).
-- - `arc_deg`: visible arc sweep angle in degrees (default `60`).
--
-- Returns:
-- Spinner handle, or `0` on failure.
public function lvgl_spinner_create(atom parent = 0, integer spin_time_ms = 1000, integer arc_deg = 60)
	return c_func(C_SPINNER_CREATE, {parent, spin_time_ms, arc_deg})
end function

--**
-- Create a circular arc gauge or rotary control.
--
-- Parameters:
-- - `parent`: parent container handle (`0` = active screen).
-- - `min_val`: minimum integer value (default `0`).
-- - `max_val`: maximum integer value (default `100`).
-- - `val`: initial value (default `0`).
--
-- Returns:
-- Arc handle, or `0` on failure.
public function lvgl_arc_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
	return c_func(C_ARC_CREATE, {parent, min_val, max_val, val})
end function

--**
-- Set an arc widget's current value.
--
-- Parameters:
-- - `arc`: arc handle.
-- - `val`: new integer value within range.
public procedure lvgl_arc_set_value(atom arc, integer val)
	c_proc(C_ARC_SET_VALUE, {arc, val})
end procedure

--**
-- Read an arc widget's current value.
--
-- Parameters:
-- - `arc`: arc handle.
--
-- Returns:
-- Current integer value (`0` if invalid).
public function lvgl_arc_get_value(atom arc)
	return c_func(C_ARC_GET_VALUE, {arc})
end function
