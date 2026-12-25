--**
-- **Layer 2 — Widgets & Lifecycle API** (`namespace lvgl_widgets`).
--
-- Exposes detailed control over lifecycle, theme, screens, containers, and all
-- widgets while abstracting away raw C string allocations (`allocate_string`,
-- `free`, `peek_string`).
--
-- Indices in this layer are **0-based** to match LVGL documentation. For a
-- declarative, minimal-boilerplate API, use `ui.e` instead.

namespace lvgl_widgets

include std/machine.e
include ext/lvgl/loader.e

public constant
	-- Wrap text onto multiple lines.
	LABEL_LONG_WRAP        = 0,
	-- Replace overflow text with ellipsis (`...`).
	LABEL_LONG_DOTS        = 1,
	-- Scroll text back and forth horizontally.
	LABEL_LONG_SCROLL      = 2,
	-- Scroll text circularly.
	LABEL_LONG_SCROLL_CIRC = 3,
	-- Clip text at widget boundary.
	LABEL_LONG_CLIP        = 4,
	-- Empty chart (no series rendered).
	CHART_TYPE_NONE        = 0,
	-- Line chart.
	CHART_TYPE_LINE        = 1,
	-- Bar chart.
	CHART_TYPE_BAR         = 2,
	-- Scatter plot chart.
	CHART_TYPE_SCATTER     = 3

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
-- Return the `eu-lvgl` version string.
public function lvgl_version()
	return lv_c_str(c_func(C_VERSION, {}))
end function

--**
-- Return the embedded LVGL version string (e.g. `"9.6.1"`).
public function lvgl_engine_version()
	return lv_c_str(c_func(C_LVGL_VERSION, {}))
end function

--**
-- Return the embedded SDL3 version integer (`MAJOR*1000000 + MINOR*1000 + PATCH`).
public function lvgl_sdl_version()
	return c_func(C_SDL_VERSION, {})
end function

--**
-- Return the last error message recorded on the calling thread.
public function lvgl_last_error()
	return lv_c_str(c_func(C_LAST_ERROR, {}))
end function

-- ============================================================================
-- Lifecycle & Window
-- ============================================================================

--**
-- Initialize SDL3 video, register the thread-safe wake event, create the window,
-- and initialize LVGL 9.x with dark or light theme.
--
-- Returns: `0` on success, negative on failure (check `lvgl_last_error()`).
public function lvgl_init(sequence title = "eu-lvgl", integer width = 800, integer height = 600, integer dark_mode = 1)
	atom p = allocate_string(title)
	integer rc = c_func(C_INIT, {p, width, height, dark_mode})
	free(p)
	return rc
end function

--**
-- Process LVGL timers/rendering and wait up to `max_wait_ms` for SDL events.
-- Returns `1` while running, `0` after quit request or shutdown.
public function lvgl_step(integer max_wait_ms = 16)
	return c_func(C_STEP, {max_wait_ms})
end function

--**
-- Thread-safe wake signal to break `lvgl_step()` out of its wait immediately.
-- Safe to call before init, concurrently from workers, and after shutdown.
public function lvgl_wake()
	return c_func(C_WAKE, {})
end function

--**
-- Request the event loop to stop cleanly on the next iteration.
public procedure lvgl_request_quit()
	c_proc(C_REQUEST_QUIT, {})
end procedure

--**
-- Return `1` while the UI runtime is active, `0` otherwise.
public function lvgl_is_running()
	return c_func(C_IS_RUNNING, {})
end function

--**
-- Return the current window size as `{width, height}`.
public function lvgl_window_size()
	return {c_func(C_WINDOW_WIDTH, {}), c_func(C_WINDOW_HEIGHT, {})}
end function

--**
-- Update the window title bar text.
public procedure lvgl_set_window_title(sequence title)
	atom p = allocate_string(title)
	c_proc(C_SET_WINDOW_TITLE, {p})
	free(p)
end procedure

--**
-- Switch between dark (`1`) and light (`0`) theme with optional RGB accent colors (`0` = default).
public procedure lvgl_set_theme(integer dark_mode = 1, atom primary_rgb = 0, atom secondary_rgb = 0)
	c_proc(C_SET_THEME, {dark_mode, primary_rgb, secondary_rgb})
end procedure

--**
-- Tear down LVGL, destroy SDL resources, and quit video cleanly. Safe to call multiple times.
public procedure lvgl_shutdown()
	c_proc(C_SHUTDOWN, {})
end procedure

-- ============================================================================
-- Screens, Containers & Generic Object Operations
-- ============================================================================

--**
-- Return the currently active screen object.
public function lvgl_screen_active()
	return c_func(C_SCREEN_ACTIVE, {})
end function

--**
-- Create a new detached screen object.
public function lvgl_screen_create()
	return c_func(C_SCREEN_CREATE, {})
end function

--**
-- Load `scr` as the active screen.
public procedure lvgl_screen_load(atom scr)
	c_proc(C_SCREEN_LOAD, {scr})
end procedure

--**
-- Create a base LVGL object inside `parent` (`0` = active screen).
public function lvgl_obj_create(atom parent = 0)
	return c_func(C_OBJ_CREATE, {parent})
end function

--**
-- Create a transparent, borderless container panel inside `parent` (`0` = active screen).
public function lvgl_panel_create(atom parent = 0)
	return c_func(C_PANEL_CREATE, {parent})
end function

--**
-- Delete an object and all its descendants.
public procedure lvgl_obj_delete(atom obj)
	c_proc(C_OBJ_DELETE, {obj})
end procedure

--**
-- Remove all children from `obj` while keeping `obj` itself.
public procedure lvgl_obj_clean(atom obj)
	c_proc(C_OBJ_CLEAN, {obj})
end procedure

--**
-- Enable (`1`) or disable (`0`) interaction on `obj`.
public procedure lvgl_obj_set_enabled(atom obj, integer enabled)
	c_proc(C_OBJ_SET_ENABLED, {obj, enabled})
end procedure

--**
-- Return `1` if `obj` is enabled, `0` otherwise.
public function lvgl_obj_is_enabled(atom obj)
	return c_func(C_OBJ_IS_ENABLED, {obj})
end function

--**
-- Show (`1`) or hide (`0`) `obj`.
public procedure lvgl_obj_set_visible(atom obj, integer visible)
	c_proc(C_OBJ_SET_VISIBLE, {obj, visible})
end procedure

--**
-- Return `1` if `obj` is visible, `0` otherwise.
public function lvgl_obj_is_visible(atom obj)
	return c_func(C_OBJ_IS_VISIBLE, {obj})
end function

--**
-- Set checked state (`1`/`0`) on `obj`.
public procedure lvgl_obj_set_checked(atom obj, integer checked)
	c_proc(C_OBJ_SET_CHECKED, {obj, checked})
end procedure

--**
-- Return `1` if `obj` is checked, `0` otherwise.
public function lvgl_obj_is_checked(atom obj)
	return c_func(C_OBJ_IS_CHECKED, {obj})
end function

--**
-- Enable or disable clicking on `obj`.
public procedure lvgl_obj_set_clickable(atom obj, integer clickable)
	c_proc(C_OBJ_SET_CLICKABLE, {obj, clickable})
end procedure

--**
-- Enable or disable scrolling on `obj`.
public procedure lvgl_obj_set_scrollable(atom obj, integer scrollable)
	c_proc(C_OBJ_SET_SCROLLABLE, {obj, scrollable})
end procedure

--**
-- Return the number of direct children of `obj`.
public function lvgl_obj_child_count(atom obj)
	return c_func(C_OBJ_GET_CHILD_COUNT, {obj})
end function

--**
-- Return the 0-based child at `index` inside `obj`.
public function lvgl_obj_child(atom obj, integer index)
	return c_func(C_OBJ_GET_CHILD, {obj, index})
end function

--**
-- Add `obj` to the default keyboard focus group (`Tab` / `Shift+Tab`).
public procedure lvgl_group_add(atom obj)
	c_proc(C_GROUP_ADD, {obj})
end procedure

--**
-- Move keyboard focus to the next object in the default group.
public procedure lvgl_focus_next()
	c_proc(C_FOCUS_NEXT, {})
end procedure

--**
-- Move keyboard focus to the previous object in the default group.
public procedure lvgl_focus_prev()
	c_proc(C_FOCUS_PREV, {})
end procedure

-- ============================================================================
-- Widgets
-- ============================================================================

--**
-- Create a text label inside `parent` (`0` = active screen).
public function lvgl_label_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_LABEL_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Set the UTF-8 text of a label.
public procedure lvgl_label_set_text(atom lbl, sequence text)
	atom p = allocate_string(text)
	c_proc(C_LABEL_SET_TEXT, {lbl, p})
	free(p)
end procedure

--**
-- Get the UTF-8 text of a label.
public function lvgl_label_get_text(atom lbl)
	return lv_c_str(c_func(C_LABEL_GET_TEXT, {lbl}))
end function

--**
-- Set long-text wrapping/scrolling mode (`LABEL_LONG_*`).
public procedure lvgl_label_set_long_mode(atom lbl, integer mode)
	c_proc(C_LABEL_SET_LONG_MODE, {lbl, mode})
end procedure

--**
-- Create a clickable button with an optional centered caption.
public function lvgl_button_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_BUTTON_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Set a button's caption text.
public procedure lvgl_button_set_text(atom btn, sequence text)
	atom p = allocate_string(text)
	c_proc(C_BUTTON_SET_TEXT, {btn, p})
	free(p)
end procedure

--**
-- Get a button's caption text.
public function lvgl_button_get_text(atom btn)
	return lv_c_str(c_func(C_BUTTON_GET_TEXT, {btn}))
end function

--**
-- Create a single-line or multi-line text input widget.
public function lvgl_textarea_create(atom parent = 0, sequence placeholder = "", integer one_line = 1)
	atom p = allocate_string(placeholder)
	atom h = c_func(C_TEXTAREA_CREATE, {parent, p, one_line})
	free(p)
	return h
end function

--**
-- Set the text content of a text area.
public procedure lvgl_textarea_set_text(atom ta, sequence text)
	atom p = allocate_string(text)
	c_proc(C_TEXTAREA_SET_TEXT, {ta, p})
	free(p)
end procedure

--**
-- Get the text content of a text area.
public function lvgl_textarea_get_text(atom ta)
	return lv_c_str(c_func(C_TEXTAREA_GET_TEXT, {ta}))
end function

--**
-- Set placeholder hint text for a text area.
public procedure lvgl_textarea_set_placeholder(atom ta, sequence placeholder)
	atom p = allocate_string(placeholder)
	c_proc(C_TEXTAREA_SET_PLACEHOLDER, {ta, p})
	free(p)
end procedure

--**
-- Enable (`1`) or disable (`0`) masked password entry.
public procedure lvgl_textarea_set_password_mode(atom ta, integer enabled)
	c_proc(C_TEXTAREA_SET_PASSWORD, {ta, enabled})
end procedure

--**
-- Limit maximum character count in a text area (`0` = unlimited).
public procedure lvgl_textarea_set_max_length(atom ta, integer max_len)
	c_proc(C_TEXTAREA_SET_MAX_LENGTH, {ta, max_len})
end procedure

--**
-- Restrict accepted characters in a text area (e.g. `"0123456789.-"`).
public procedure lvgl_textarea_set_accepted_chars(atom ta, sequence chars)
	atom p = allocate_string(chars)
	c_proc(C_TEXTAREA_SET_ACCEPTED, {ta, p})
	free(p)
end procedure

--**
-- Create a checkbox with label text.
public function lvgl_checkbox_create(atom parent = 0, sequence text = "")
	atom p = allocate_string(text)
	atom h = c_func(C_CHECKBOX_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Update a checkbox's label text.
public procedure lvgl_checkbox_set_text(atom cb, sequence text)
	atom p = allocate_string(text)
	c_proc(C_CHECKBOX_SET_TEXT, {cb, p})
	free(p)
end procedure

--**
-- Return `1` if the checkbox is checked, `0` otherwise.
public function lvgl_checkbox_is_checked(atom cb)
	return c_func(C_CHECKBOX_IS_CHECKED, {cb})
end function

--**
-- Set checkbox checked state (`1`/`0`).
public procedure lvgl_checkbox_set_checked(atom cb, integer checked)
	c_proc(C_CHECKBOX_SET_CHECKED, {cb, checked})
end procedure

--**
-- Create a toggle switch widget.
public function lvgl_switch_create(atom parent = 0)
	return c_func(C_SWITCH_CREATE, {parent})
end function

--**
-- Return `1` if the switch is on, `0` otherwise.
public function lvgl_switch_is_checked(atom sw)
	return c_func(C_SWITCH_IS_CHECKED, {sw})
end function

--**
-- Set switch state (`1`/`0`).
public procedure lvgl_switch_set_checked(atom sw, integer checked)
	c_proc(C_SWITCH_SET_CHECKED, {sw, checked})
end procedure

--**
-- Create a slider widget with range `[min_val, max_val]` and initial `val`.
public function lvgl_slider_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
	return c_func(C_SLIDER_CREATE, {parent, min_val, max_val, val})
end function

--**
-- Set a slider's value (optionally animated).
public procedure lvgl_slider_set_value(atom slider, integer val, integer anim = 0)
	c_proc(C_SLIDER_SET_VALUE, {slider, val, anim})
end procedure

--**
-- Get a slider's current integer value.
public function lvgl_slider_get_value(atom slider)
	return c_func(C_SLIDER_GET_VALUE, {slider})
end function

--**
-- Change a slider's min/max range.
public procedure lvgl_slider_set_range(atom slider, integer min_val, integer max_val)
	c_proc(C_SLIDER_SET_RANGE, {slider, min_val, max_val})
end procedure

--**
-- Create a progress bar with range `[min_val, max_val]` and initial `val`.
public function lvgl_bar_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
	return c_func(C_BAR_CREATE, {parent, min_val, max_val, val})
end function

--**
-- Set a progress bar's value (optionally animated).
public procedure lvgl_bar_set_value(atom bar, integer val, integer anim = 0)
	c_proc(C_BAR_SET_VALUE, {bar, val, anim})
end procedure

--**
-- Get a progress bar's current value.
public function lvgl_bar_get_value(atom bar)
	return c_func(C_BAR_GET_VALUE, {bar})
end function

--**
-- Change a progress bar's min/max range.
public procedure lvgl_bar_set_range(atom bar, integer min_val, integer max_val)
	c_proc(C_BAR_SET_RANGE, {bar, min_val, max_val})
end procedure

--**
-- Create a dropdown menu. `options` accepts either a sequence of strings
-- (`{"One", "Two"}`) or a newline-delimited string (`"One\nTwo"`).
public function lvgl_dropdown_create(atom parent = 0, object options = {})
	atom p = allocate_string(normalize_options(options))
	atom h = c_func(C_DROPDOWN_CREATE, {parent, p})
	free(p)
	return h
end function

--**
-- Replace dropdown options (sequence of strings or newline-delimited string).
public procedure lvgl_dropdown_set_options(atom dd, object options)
	atom p = allocate_string(normalize_options(options))
	c_proc(C_DROPDOWN_SET_OPTIONS, {dd, p})
	free(p)
end procedure

--**
-- Select dropdown option by 0-based `index`.
public procedure lvgl_dropdown_set_selected(atom dd, integer index)
	c_proc(C_DROPDOWN_SET_SELECTED, {dd, index})
end procedure

--**
-- Return the 0-based index of the selected dropdown option.
public function lvgl_dropdown_get_selected(atom dd)
	return c_func(C_DROPDOWN_GET_SELECTED, {dd})
end function

--**
-- Return the text label of the selected dropdown option.
public function lvgl_dropdown_get_selected_text(atom dd)
	return lv_c_str(c_func(C_DROPDOWN_GET_SEL_TEXT, {dd}))
end function

--**
-- Create a scrollable vertical list container.
public function lvgl_list_create(atom parent = 0)
	return c_func(C_LIST_CREATE, {parent})
end function

--**
-- Append a section header label to `list`.
public function lvgl_list_add_text(atom list, sequence text)
	atom p = allocate_string(text)
	atom h = c_func(C_LIST_ADD_TEXT, {list, p})
	free(p)
	return h
end function

--**
-- Append a clickable button item to `list`.
public function lvgl_list_add_button(atom list, sequence text)
	atom p = allocate_string(text)
	atom h = c_func(C_LIST_ADD_BUTTON, {list, p})
	free(p)
	return h
end function

--**
-- Return the caption text of a list button item.
public function lvgl_list_get_button_text(atom list, atom btn)
	return lv_c_str(c_func(C_LIST_GET_BUTTON_TEXT, {list, btn}))
end function

--**
-- Create a table with `rows` rows and `cols` columns.
public function lvgl_table_create(atom parent = 0, integer rows = 1, integer cols = 1)
	return c_func(C_TABLE_CREATE, {parent, rows, cols})
end function

--**
-- Resize a table's row and column counts.
public procedure lvgl_table_set_size(atom table, integer rows, integer cols)
	c_proc(C_TABLE_SET_SIZE, {table, rows, cols})
end procedure

--**
-- Set the UTF-8 text of cell `(row, col)` (0-based indices).
public procedure lvgl_table_set_cell(atom table, integer row, integer col, sequence text)
	atom p = allocate_string(text)
	c_proc(C_TABLE_SET_CELL, {table, row, col, p})
	free(p)
end procedure

--**
-- Get the UTF-8 text of cell `(row, col)` (0-based indices).
public function lvgl_table_get_cell(atom table, integer row, integer col)
	return lv_c_str(c_func(C_TABLE_GET_CELL, {table, row, col}))
end function

--**
-- Set width in pixels for column `col` (0-based).
public procedure lvgl_table_set_col_width(atom table, integer col, integer width)
	c_proc(C_TABLE_SET_COL_WIDTH, {table, col, width})
end procedure

--**
-- Create a chart widget (`CHART_TYPE_LINE`, `CHART_TYPE_BAR`, `CHART_TYPE_SCATTER`).
public function lvgl_chart_create(atom parent = 0, integer chart_type = CHART_TYPE_LINE, integer point_count = 20)
	return c_func(C_CHART_CREATE, {parent, chart_type, point_count})
end function

--**
-- Set the primary Y-axis range `[min_val, max_val]`.
public procedure lvgl_chart_set_range(atom chart, integer min_val, integer max_val)
	c_proc(C_CHART_SET_RANGE, {chart, min_val, max_val})
end procedure

--**
-- Add a colored data series (`0xRRGGBB`) to a chart.
public function lvgl_chart_add_series(atom chart, atom color_rgb)
	return c_func(C_CHART_ADD_SERIES, {chart, color_rgb})
end function

--**
-- Append the next integer sample to `series`.
public procedure lvgl_chart_set_next_value(atom chart, atom series, integer val)
	c_proc(C_CHART_SET_NEXT_VALUE, {chart, series, val})
end procedure

--**
-- Refresh chart rendering after updating series values.
public procedure lvgl_chart_refresh(atom chart)
	c_proc(C_CHART_REFRESH, {chart})
end procedure

--**
-- Create a tabbed view container.
public function lvgl_tabview_create(atom parent = 0)
	return c_func(C_TABVIEW_CREATE, {parent})
end function

--**
-- Add a named tab page to a tabview and return its content container.
public function lvgl_tabview_add_tab(atom tv, sequence name)
	atom p = allocate_string(name)
	atom h = c_func(C_TABVIEW_ADD_TAB, {tv, p})
	free(p)
	return h
end function

--**
-- Select the active tab by 0-based `index`.
public procedure lvgl_tabview_set_active(atom tv, integer index, integer anim = 0)
	c_proc(C_TABVIEW_SET_ACTIVE, {tv, index, anim})
end procedure

--**
-- Return the 0-based index of the active tab.
public function lvgl_tabview_get_active(atom tv)
	return c_func(C_TABVIEW_GET_ACTIVE, {tv})
end function

--**
-- Create a modal message box with optional close button.
public function lvgl_msgbox_create(sequence title, sequence body, integer add_close_btn = 1)
	atom pt = allocate_string(title)
	atom pb = allocate_string(body)
	atom h = c_func(C_MSGBOX_CREATE, {pt, pb, add_close_btn})
	free(pt)
	free(pb)
	return h
end function

--**
-- Add a footer action button to a message box.
public function lvgl_msgbox_add_button(atom mbox, sequence text)
	atom p = allocate_string(text)
	atom h = c_func(C_MSGBOX_ADD_BUTTON, {mbox, p})
	free(p)
	return h
end function

--**
-- Close and destroy a message box.
public procedure lvgl_msgbox_close(atom mbox)
	c_proc(C_MSGBOX_CLOSE, {mbox})
end procedure

--**
-- Create an animated loading spinner.
public function lvgl_spinner_create(atom parent = 0, integer spin_time_ms = 1000, integer arc_deg = 60)
	return c_func(C_SPINNER_CREATE, {parent, spin_time_ms, arc_deg})
end function

--**
-- Create a circular arc gauge/control with range `[min_val, max_val]`.
public function lvgl_arc_create(atom parent = 0, integer min_val = 0, integer max_val = 100, integer val = 0)
	return c_func(C_ARC_CREATE, {parent, min_val, max_val, val})
end function

--**
-- Set an arc's value.
public procedure lvgl_arc_set_value(atom arc, integer val)
	c_proc(C_ARC_SET_VALUE, {arc, val})
end procedure

--**
-- Get an arc's value.
public function lvgl_arc_get_value(atom arc)
	return c_func(C_ARC_GET_VALUE, {arc})
end function
