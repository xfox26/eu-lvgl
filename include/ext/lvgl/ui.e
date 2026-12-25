--**
-- **Layer 1 — Simple Declarative UI API** (`namespace lvgl_ui`).
--
-- Designed for maximum simplicity and rapid prototyping with **zero** raw C
-- pointers, **zero** `call_back()` trampolines, and sensible dark-theme
-- defaults (padding, gaps, surface cards, typography).
--
-- Widgets are referenced by small positive integer IDs (`1, 2, 3, ...`) and
-- events invoke plain Euphoria procedures `procedure handler(integer id)`.
-- A complete interactive GUI app fits in ~20 lines.
--
-- Example:
-- ```euphoria
-- include ext/lvgl/lvgl.e
-- integer status, count = 0
-- procedure on_click(integer id)
--     count += 1
--     ui_set_text(status, sprintf("Clicks: %d", {count}))
-- end procedure
-- integer win = ui_window("Demo", 420, 260)
-- integer col = ui_vbox(win, 10)
-- ui_title(col, "Hello, Threaded Euphoria!")
-- status = ui_label(col, "Clicks: 0")
-- ui_button(col, "Click me", routine_id("on_click"))
-- ui_run()
-- ```

namespace lvgl_ui

include ext/lvgl/widgets.e
include ext/lvgl/layout.e
include ext/lvgl/style.e
include ext/lvgl/events.e

constant
	KIND_WINDOW   = 1,
	KIND_BOX      = 2,
	KIND_LABEL    = 3,
	KIND_BUTTON   = 4,
	KIND_INPUT    = 5,
	KIND_CHECKBOX = 6,
	KIND_SWITCH   = 7,
	KIND_SLIDER   = 8,
	KIND_PROGRESS = 9,
	KIND_DROPDOWN = 10,
	KIND_TAB      = 11

constant
	W_HANDLE   = 1,
	W_KIND     = 2,
	W_ON_CLICK = 3,
	W_ON_CHG   = 4

sequence g_widgets = {}
integer  g_win_id = 0
integer  g_dark_mode = 1

function reg_widget(atom handle, integer kind)
	g_widgets = append(g_widgets, {handle, kind, -1, -1})
	return length(g_widgets)
end function

function valid_id(integer id)
	return id >= 1 and id <= length(g_widgets)
end function

function parent_handle(integer parent_id)
	if valid_id(parent_id) then
		return g_widgets[parent_id][W_HANDLE]
	end if
	if valid_id(g_win_id) then
		return g_widgets[g_win_id][W_HANDLE]
	end if
	return lvgl_screen_active()
end function

procedure ui_reset_registry()
	g_widgets = {}
	g_win_id = 0
end procedure

procedure ui_dispatch_events()
	while 1 do
		sequence ev = lvgl_poll_event()
		if length(ev) = 0 then
			exit
		end if
		integer id = ev[3]
		integer code = ev[2]
		if valid_id(id) then
			if code = EVENT_CLICKED then
				integer rid = g_widgets[id][W_ON_CLICK]
				if rid >= 0 then
					call_proc(rid, {id})
				end if
			elsif code = EVENT_VALUE_CHANGED or code = EVENT_READY then
				integer rid = g_widgets[id][W_ON_CHG]
				if rid >= 0 then
					call_proc(rid, {id})
				end if
			end if
		end if
	end while
end procedure

-- ============================================================================
-- Window & Containers
-- ============================================================================

--**
-- Create and initialize the main application window with dark-theme defaults,
-- clean padding, and vertical flex flow.
--
-- Returns: window container ID (`>= 1`), or `0` on initialization error.
public function ui_window(sequence title = "Euphoria App", integer width = 800,
                          integer height = 600, integer dark = 1)
	ui_reset_registry()
	g_dark_mode = (dark != 0)

	if lvgl_init(title, width, height, g_dark_mode) != 0 then
		return 0
	end if

	atom scr = lvgl_screen_active()
	if g_dark_mode then
		lvgl_bg_color(scr, COLOR_BG_DARK, OPA_COVER)
	end if
	lvgl_flex_flow(scr, FLEX_COLUMN)
	lvgl_flex_align(scr, FLEX_ALIGN_START, FLEX_ALIGN_START, FLEX_ALIGN_START)
	lvgl_pad_all(scr, 16)
	lvgl_pad_gap(scr, 10, 10)

	g_win_id = reg_widget(scr, KIND_WINDOW)
	return g_win_id
end function

--**
-- Create a vertical layout box (`parent = 0` places inside the main window).
public function ui_vbox(integer parent = 0, integer gap = 8, integer pad = 0)
	atom p = lvgl_panel_create(parent_handle(parent))
	lvgl_set_size(p, lvgl_pct(100), lvgl_content())
	lvgl_flex_flow(p, FLEX_COLUMN)
	lvgl_flex_align(p, FLEX_ALIGN_START, FLEX_ALIGN_START, FLEX_ALIGN_START)
	lvgl_pad_all(p, pad)
	lvgl_pad_gap(p, gap, gap)
	lvgl_obj_set_scrollable(p, 0)
	return reg_widget(p, KIND_BOX)
end function

--**
-- Create a horizontal layout box (`parent = 0` places inside the main window).
public function ui_hbox(integer parent = 0, integer gap = 8, integer pad = 0)
	atom p = lvgl_panel_create(parent_handle(parent))
	lvgl_set_size(p, lvgl_pct(100), lvgl_content())
	lvgl_flex_flow(p, FLEX_ROW)
	lvgl_flex_align(p, FLEX_ALIGN_START, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
	lvgl_pad_all(p, pad)
	lvgl_pad_gap(p, gap, gap)
	lvgl_obj_set_scrollable(p, 0)
	return reg_widget(p, KIND_BOX)
end function

--**
-- Create a rounded surface card container with padding and vertical layout.
public function ui_card(integer parent = 0, integer pad = 14, integer gap = 8)
	atom p = lvgl_obj_create(parent_handle(parent))
	lvgl_set_size(p, lvgl_pct(100), lvgl_content())
	lvgl_flex_flow(p, FLEX_COLUMN)
	lvgl_flex_align(p, FLEX_ALIGN_START, FLEX_ALIGN_START, FLEX_ALIGN_START)
	lvgl_pad_all(p, pad)
	lvgl_pad_gap(p, gap, gap)
	lvgl_radius(p, 10)
	if g_dark_mode then
		lvgl_bg_color(p, COLOR_SURFACE, OPA_COVER)
		lvgl_border(p, 1, COLOR_BORDER, OPA_COVER)
	end if
	lvgl_obj_set_scrollable(p, 0)
	return reg_widget(p, KIND_BOX)
end function

-- ============================================================================
-- Widgets
-- ============================================================================

--**
-- Create a larger heading label (default 20 px).
public function ui_title(integer parent, sequence text, integer size = 20)
	atom lbl = lvgl_label_create(parent_handle(parent), text)
	lvgl_font_size(lbl, size)
	if g_dark_mode then
		lvgl_text_color(lbl, COLOR_TEXT)
	end if
	return reg_widget(lbl, KIND_LABEL)
end function

--**
-- Create a text label (`color = -1` uses the active theme text color).
public function ui_label(integer parent, sequence text, integer size = 14, integer color = -1)
	atom lbl = lvgl_label_create(parent_handle(parent), text)
	lvgl_font_size(lbl, size)
	if color >= 0 then
		lvgl_text_color(lbl, color)
	elsif g_dark_mode then
		lvgl_text_color(lbl, COLOR_TEXT)
	end if
	return reg_widget(lbl, KIND_LABEL)
end function

--**
-- Attach a click handler `procedure handler(integer id)` to a widget.
public procedure ui_on_click(integer id, integer rid)
	if not valid_id(id) or rid < 0 then
		return
	end if
	if g_widgets[id][W_ON_CLICK] < 0 then
		{} = lvgl_bind_event(g_widgets[id][W_HANDLE], EVENT_CLICKED, id)
	end if
	g_widgets[id][W_ON_CLICK] = rid
end procedure

--**
-- Attach a change handler `procedure handler(integer id)` to a widget.
public procedure ui_on_change(integer id, integer rid)
	if not valid_id(id) or rid < 0 then
		return
	end if
	if g_widgets[id][W_ON_CHG] < 0 then
		{} = lvgl_bind_event(g_widgets[id][W_HANDLE], EVENT_VALUE_CHANGED, id)
	end if
	g_widgets[id][W_ON_CHG] = rid
end procedure

--**
-- Create a clickable button with optional click handler `routine_id`.
public function ui_button(integer parent, sequence text, integer on_click_rid = -1)
	atom btn = lvgl_button_create(parent_handle(parent), text)
	lvgl_group_add(btn)
	integer id = reg_widget(btn, KIND_BUTTON)
	if on_click_rid >= 0 then
		ui_on_click(id, on_click_rid)
	end if
	return id
end function

--**
-- Create a single-line text input box with placeholder and optional password masking.
public function ui_input(integer parent, sequence placeholder = "", integer password = 0,
                         integer on_change_rid = -1)
	atom ta = lvgl_textarea_create(parent_handle(parent), placeholder, 1)
	lvgl_set_width(ta, lvgl_pct(100))
	if password then
		lvgl_textarea_set_password_mode(ta, 1)
	end if
	lvgl_group_add(ta)
	integer id = reg_widget(ta, KIND_INPUT)
	if on_change_rid >= 0 then
		ui_on_change(id, on_change_rid)
	end if
	return id
end function

--**
-- Create a checkbox with label text and initial checked state.
public function ui_checkbox(integer parent, sequence text, integer checked = 0,
                            integer on_change_rid = -1)
	atom cb = lvgl_checkbox_create(parent_handle(parent), text)
	lvgl_checkbox_set_checked(cb, checked)
	lvgl_group_add(cb)
	integer id = reg_widget(cb, KIND_CHECKBOX)
	if on_change_rid >= 0 then
		ui_on_change(id, on_change_rid)
	end if
	return id
end function

--**
-- Create a toggle switch with initial checked state.
public function ui_switch(integer parent, integer checked = 0, integer on_change_rid = -1)
	atom sw = lvgl_switch_create(parent_handle(parent))
	lvgl_switch_set_checked(sw, checked)
	lvgl_group_add(sw)
	integer id = reg_widget(sw, KIND_SWITCH)
	if on_change_rid >= 0 then
		ui_on_change(id, on_change_rid)
	end if
	return id
end function

--**
-- Create a slider spanning `[min_val, max_val]`.
public function ui_slider(integer parent, integer min_val = 0, integer max_val = 100,
                          integer value = 0, integer on_change_rid = -1)
	atom sl = lvgl_slider_create(parent_handle(parent), min_val, max_val, value)
	lvgl_set_width(sl, lvgl_pct(100))
	lvgl_group_add(sl)
	integer id = reg_widget(sl, KIND_SLIDER)
	if on_change_rid >= 0 then
		ui_on_change(id, on_change_rid)
	end if
	return id
end function

--**
-- Create a progress bar with value in `[0, max_val]`.
public function ui_progress(integer parent, integer value = 0, integer max_val = 100)
	atom bar = lvgl_bar_create(parent_handle(parent), 0, max_val, value)
	lvgl_set_width(bar, lvgl_pct(100))
	return reg_widget(bar, KIND_PROGRESS)
end function

--**
-- Create a dropdown menu from a sequence of option strings.
-- `selected` is **1-based** (Euphoria style).
public function ui_dropdown(integer parent, sequence options, integer selected = 1,
                            integer on_change_rid = -1)
	atom dd = lvgl_dropdown_create(parent_handle(parent), options)
	if selected >= 1 and selected <= length(options) then
		lvgl_dropdown_set_selected(dd, selected - 1)
	end if
	lvgl_group_add(dd)
	integer id = reg_widget(dd, KIND_DROPDOWN)
	if on_change_rid >= 0 then
		ui_on_change(id, on_change_rid)
	end if
	return id
end function

--**
-- Create a tabbed view from `tab_names` (e.g. `{"Overview", "Logs"}`).
-- Returns a sequence of tab container IDs matching `tab_names`.
public function ui_tabs(integer parent, sequence tab_names)
	atom tv = lvgl_tabview_create(parent_handle(parent))
	lvgl_set_size(tv, lvgl_pct(100), lvgl_pct(100))
	sequence ids = repeat(0, length(tab_names))
	for i = 1 to length(tab_names) do
		atom page = lvgl_tabview_add_tab(tv, tab_names[i])
		lvgl_flex_flow(page, FLEX_COLUMN)
		lvgl_flex_align(page, FLEX_ALIGN_START, FLEX_ALIGN_START, FLEX_ALIGN_START)
		lvgl_pad_all(page, 10)
		lvgl_pad_gap(page, 8, 8)
		ids[i] = reg_widget(page, KIND_TAB)
	end for
	return ids
end function

--**
-- Show a simple modal alert dialog with an optional OK button.
public procedure ui_alert(sequence title, sequence body, sequence ok_text = "OK")
	atom mb = lvgl_msgbox_create(title, body, 1)
	if length(ok_text) > 0 then
		{} = lvgl_msgbox_add_button(mb, ok_text)
	end if
end procedure

-- ============================================================================
-- Polymorphic Property Helpers
-- ============================================================================

--**
-- Update text on a label, button, input, or checkbox.
public procedure ui_set_text(integer id, sequence text)
	if not valid_id(id) then
		return
	end if
	atom h = g_widgets[id][W_HANDLE]
	integer k = g_widgets[id][W_KIND]
	if k = KIND_LABEL then
		lvgl_label_set_text(h, text)
	elsif k = KIND_BUTTON then
		lvgl_button_set_text(h, text)
	elsif k = KIND_INPUT then
		lvgl_textarea_set_text(h, text)
	elsif k = KIND_CHECKBOX then
		lvgl_checkbox_set_text(h, text)
	end if
end procedure

--**
-- Read text from a label, button, input, or selected dropdown item.
public function ui_get_text(integer id)
	if not valid_id(id) then
		return ""
	end if
	atom h = g_widgets[id][W_HANDLE]
	integer k = g_widgets[id][W_KIND]
	if k = KIND_LABEL then
		return lvgl_label_get_text(h)
	elsif k = KIND_BUTTON then
		return lvgl_button_get_text(h)
	elsif k = KIND_INPUT then
		return lvgl_textarea_get_text(h)
	elsif k = KIND_DROPDOWN then
		return lvgl_dropdown_get_selected_text(h)
	end if
	return ""
end function

--**
-- Set numeric value on a slider, progress bar, or dropdown (1-based index).
public procedure ui_set_value(integer id, integer value)
	if not valid_id(id) then
		return
	end if
	atom h = g_widgets[id][W_HANDLE]
	integer k = g_widgets[id][W_KIND]
	if k = KIND_SLIDER then
		lvgl_slider_set_value(h, value, 0)
	elsif k = KIND_PROGRESS then
		lvgl_bar_set_value(h, value, 0)
	elsif k = KIND_DROPDOWN then
		if value >= 1 then
			lvgl_dropdown_set_selected(h, value - 1)
		end if
	end if
end procedure

--**
-- Get numeric value from a slider, progress bar, or dropdown (1-based index).
public function ui_get_value(integer id)
	if not valid_id(id) then
		return 0
	end if
	atom h = g_widgets[id][W_HANDLE]
	integer k = g_widgets[id][W_KIND]
	if k = KIND_SLIDER then
		return lvgl_slider_get_value(h)
	elsif k = KIND_PROGRESS then
		return lvgl_bar_get_value(h)
	elsif k = KIND_DROPDOWN then
		return lvgl_dropdown_get_selected(h) + 1
	end if
	return 0
end function

--**
-- Set checked state (`1`/`0`) on a checkbox or switch.
public procedure ui_set_checked(integer id, integer checked)
	if not valid_id(id) then
		return
	end if
	lvgl_obj_set_checked(g_widgets[id][W_HANDLE], checked)
end procedure

--**
-- Return `1` if a checkbox or switch is checked, `0` otherwise.
public function ui_is_checked(integer id)
	if not valid_id(id) then
		return 0
	end if
	return lvgl_obj_is_checked(g_widgets[id][W_HANDLE])
end function

--**
-- Enable (`1`) or disable (`0`) a widget.
public procedure ui_set_enabled(integer id, integer enabled)
	if valid_id(id) then
		lvgl_obj_set_enabled(g_widgets[id][W_HANDLE], enabled)
	end if
end procedure

--**
-- Show (`1`) or hide (`0`) a widget.
public procedure ui_set_visible(integer id, integer visible)
	if valid_id(id) then
		lvgl_obj_set_visible(g_widgets[id][W_HANDLE], visible)
	end if
end procedure

-- ============================================================================
-- Loop & Thread Bridge
-- ============================================================================

--**
-- Thread-safe: send a message from any worker thread to the UI loop and wake it.
public function ui_post(atom chan_ui, object payload)
	return lvgl_post(chan_ui, payload)
end function

--**
-- Request the UI loop to exit cleanly.
public procedure ui_quit()
	lvgl_request_quit()
end procedure

--**
-- Process one UI iteration (channel messages, widget events, SDL/LVGL tick).
-- Returns `1` while running, `0` when closing.
public function ui_step(atom chan_ui = 0, integer on_msg_rid = -1, integer wait_ms = 16)
	lvgl_drain_channel(chan_ui, on_msg_rid)
	ui_dispatch_events()
	return lvgl_step(wait_ms)
end function

--**
-- Run the main UI event loop until window close, `ui_quit()`, or `max_frames`
-- (`0` = unlimited). Automatically shuts down LVGL/SDL3 on exit.
public procedure ui_run(atom chan_ui = 0, integer on_msg_rid = -1, integer max_frames = 0)
	integer frames = 0
	while lvgl_is_running() do
		if ui_step(chan_ui, on_msg_rid, 16) = 0 then
			exit
		end if
		frames += 1
		if max_frames > 0 and frames >= max_frames then
			exit
		end if
	end while
	lvgl_shutdown()
	ui_reset_registry()
end procedure
