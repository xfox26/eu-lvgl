--**
-- **Layer 1 — Simple Declarative UI API** (`namespace lvgl_ui`).
--
-- Designed for maximum simplicity and a minimal learning curve:
-- - **No raw C pointers** (widgets are small positive integer IDs: `1, 2, 3, ...`)
-- - **No `call_back()` trampolines** (handlers are plain `procedure handler(integer id)`)
-- - **1-based indices** for `ui_dropdown()` and `ui_tabs()` (Euphoria style)
-- - **Dark theme defaults** with clean padding, gaps, and rounded cards
-- - **Polymorphic helpers** (`ui_set_text`/`ui_get_text`, `ui_set_value`/`ui_get_value`,
--   `ui_set_checked`/`ui_is_checked`)
--
-- Example:
-- ```euphoria
-- include ext/lvgl/lvgl.e
--
-- integer status, count = 0
-- procedure on_click(integer id)
--     count += 1
--     ui_set_text(status, sprintf("Clicks: %d", {count}))
-- end procedure
--
-- integer win = ui_window("Demo", 420, 260)
-- integer card = ui_card(win)
-- ui_title(card, "Hello, Threaded Euphoria!")
-- status = ui_label(card, "Clicks: 0")
-- {} = ui_button(card, "Click me", routine_id("on_click"))
-- ui_run()
-- ```

namespace lvgl_ui

include std/text.e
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
	KIND_TAB      = 11,
	KIND_CODE_ED  = 12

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
-- `16 px` padding, `10 px` spacing, and vertical Flexbox flow.
--
-- Parameters:
-- - `title`: window title bar text (default `"Euphoria App"`).
-- - `width`: initial window width in pixels (default `800`).
-- - `height`: initial window height in pixels (default `600`).
-- - `dark`: `1` for dark theme (default), `0` for light theme.
--
-- Returns:
-- Window container ID (`>= 1`), or `0` if initialization failed (inspect `lvgl_last_error()`).
--
-- Example:
-- ```euphoria
-- integer win = ui_window("My App", 640, 480)
-- ```
public function ui_window(sequence title = "Euphoria App", integer width = 800,
                          integer height = 600, integer dark = 1)
	ui_reset_registry()
	g_dark_mode = (dark != 0)

	if lvgl_init(title, width, height, g_dark_mode) != 0 then
		return 0
	end if

	atom scr = lvgl_screen_active()
	lvgl_flex_flow(scr, FLEX_COLUMN)
	lvgl_flex_align(scr, FLEX_ALIGN_START, FLEX_ALIGN_START, FLEX_ALIGN_START)
	lvgl_pad_all(scr, 16)
	lvgl_pad_gap(scr, 10, 10)

	g_win_id = reg_widget(scr, KIND_WINDOW)
	return g_win_id
end function

--**
-- Switch the active theme dynamically using a preset name (or `THEME_*` constant)
-- and mode (`"dark"` / `"light"` or `1` / `0`).
--
-- Parameters:
-- - `preset`: `"auto"` (Fluent on Windows, Adwaita on Linux), `"default"`, `"fluent"`, `"adwaita"`, `"nord"`, `"dracula"`, or a `THEME_*` integer constant.
-- - `mode`: `"dark"` / `1` (default) or `"light"` / `0`.
--
-- Example:
-- ```euphoria
-- ui_set_theme("fluent", "dark")
-- ui_set_theme("adwaita", "light")
-- ```
public procedure ui_set_theme(object preset = "auto", object mode = "dark")
	integer pid = THEME_DEFAULT
	if integer(preset) then
		pid = preset
	else
		sequence p = lower(preset)
		if equal(p, "fluent") or equal(p, "win11") or equal(p, "windows") then
			pid = THEME_FLUENT
		elsif equal(p, "adwaita") or equal(p, "gtk") or equal(p, "linux") then
			pid = THEME_ADWAITA
		elsif equal(p, "nord") then
			pid = THEME_NORD
		elsif equal(p, "dracula") then
			pid = THEME_DRACULA
		elsif equal(p, "auto") then
			pid = THEME_AUTO
		else
			pid = THEME_DEFAULT
		end if
	end if

	integer dark = 1
	if integer(mode) then
		dark = (mode != 0)
	else
		sequence m = lower(mode)
		if equal(m, "light") or equal(m, "0") or equal(m, "false") then
			dark = 0
		end if
	end if

	g_dark_mode = dark
	lvgl_set_preset_theme(pid, dark)
end procedure

--**
-- Load and apply a custom external `.theme` file dynamically.
--
-- Parameters:
-- - `path`: path to a plain-text `.theme` file (`key = value`).
--
-- Returns:
-- `1` on success, `0` if the file could not be read.
--
-- Example:
-- ```euphoria
-- {} = ui_load_theme("demo/ext/lvgl/themes/cyber_amber.theme")
-- ```
public function ui_load_theme(sequence path)
	return lvgl_load_theme_file(path)
end function

--**
-- Choose whether window borders redraw continuously while dragging (`"realtime"`,
-- default) or only after releasing the mouse (`"deferred"`).
--
-- Parameters:
-- - `mode`: `"realtime"` / `RESIZE_REALTIME` (`1`, default) or `"deferred"` / `RESIZE_DEFERRED` (`0`).
--
-- Example:
-- ```euphoria
-- ui_set_resize_mode("realtime")
-- ui_set_resize_mode("deferred")
-- ```
public procedure ui_set_resize_mode(object mode)
	if integer(mode) then
		lvgl_set_resize_mode(mode)
	else
		sequence m = lower(mode)
		if equal(m, "deferred") or equal(m, "release") or equal(m, "0") then
			lvgl_set_resize_mode(RESIZE_DEFERRED)
		else
			lvgl_set_resize_mode(RESIZE_REALTIME)
		end if
	end if
end procedure

--**
-- Query the active window resize redraw mode.
--
-- Returns:
-- `RESIZE_REALTIME` (`1`) or `RESIZE_DEFERRED` (`0`).
public function ui_get_resize_mode()
	return lvgl_get_resize_mode()
end function

--**
-- Create a transparent vertical layout box (stacks children top to bottom).
--
-- Parameters:
-- - `parent`: parent container ID (`0` places inside the main window).
-- - `gap`: vertical spacing between children in pixels (default `8`).
-- - `pad`: inner padding in pixels (default `0`).
--
-- Returns:
-- Container widget ID (`>= 1`).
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
-- Create a transparent horizontal layout box (places children left to right).
--
-- Parameters:
-- - `parent`: parent container ID (`0` places inside the main window).
-- - `gap`: horizontal spacing between children in pixels (default `8`).
-- - `pad`: inner padding in pixels (default `0`).
--
-- Returns:
-- Container widget ID (`>= 1`).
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
-- Create a rounded elevated card container with vertical layout, subtle border,
-- and padding — ideal for grouping related controls.
--
-- Parameters:
-- - `parent`: parent container ID (`0` places inside the main window).
-- - `pad`: inner padding in pixels (default `14`).
-- - `gap`: spacing between children in pixels (default `8`).
--
-- Returns:
-- Card container widget ID (`>= 1`).
public function ui_card(integer parent = 0, integer pad = 14, integer gap = 8)
	atom p = lvgl_obj_create(parent_handle(parent))
	lvgl_set_size(p, lvgl_pct(100), lvgl_content())
	lvgl_flex_flow(p, FLEX_COLUMN)
	lvgl_flex_align(p, FLEX_ALIGN_START, FLEX_ALIGN_START, FLEX_ALIGN_START)
	lvgl_pad_all(p, pad)
	lvgl_pad_gap(p, gap, gap)
	lvgl_radius(p, 10)
	lvgl_border(p, 1, COLOR_BORDER, 80)
	lvgl_obj_set_scrollable(p, 0)
	return reg_widget(p, KIND_BOX)
end function

-- ============================================================================
-- Widgets
-- ============================================================================

--**
-- Create a larger heading text label.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `text`: UTF-8 heading text.
-- - `size`: font size in pixels (`12..24`, default `20`).
--
-- Returns:
-- Label widget ID (`>= 1`).
public function ui_title(integer parent, sequence text, integer size = 20)
	atom lbl = lvgl_label_create(parent_handle(parent), text)
	lvgl_font_size(lbl, size)
	return reg_widget(lbl, KIND_LABEL)
end function

--**
-- Create a text label.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `text`: UTF-8 text to display.
-- - `size`: font size in pixels (`12..24`, default `14`).
-- - `color`: optional `0xRRGGBB` color (`-1` uses active theme default).
--
-- Returns:
-- Label widget ID (`>= 1`).
public function ui_label(integer parent, sequence text, integer size = 14, integer color = -1)
	atom lbl = lvgl_label_create(parent_handle(parent), text)
	lvgl_font_size(lbl, size)
	if color >= 0 then
		lvgl_text_color(lbl, color)
	end if
	return reg_widget(lbl, KIND_LABEL)
end function

--**
-- Attach or replace a click handler on a widget (no `call_back()` required).
--
-- Parameters:
-- - `id`: widget ID returned by `ui_button()` (or another clickable control).
-- - `rid`: `routine_id()` of `procedure handler(integer id)`.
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
-- Attach or replace a value-change handler on a widget (input, checkbox,
-- switch, slider, or dropdown).
--
-- Parameters:
-- - `id`: widget ID.
-- - `rid`: `routine_id()` of `procedure handler(integer id)`.
public procedure ui_on_change(integer id, integer rid)
	if not valid_id(id) or rid < 0 then
		return
	end if
	if g_widgets[id][W_ON_CHG] < 0 then
		atom target = g_widgets[id][W_HANDLE]
		if g_widgets[id][W_KIND] = KIND_CODE_ED then
			target = lvgl_code_editor_get_textarea(target)
		end if
		{} = lvgl_bind_event(target, EVENT_VALUE_CHANGED, id)
	end if
	g_widgets[id][W_ON_CHG] = rid
end procedure

--**
-- Create a multi-line monospace code editor with synchronized line numbers.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `text`: initial UTF-8 code content (default `""`).
-- - `readonly`: `1` for read-only viewing, `0` for editing (default `0`).
-- - `height`: editor height in pixels (default `240`).
-- - `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Code editor widget ID (`>= 1`).
public function ui_code_editor(integer parent = 0, sequence text = "", integer readonly = 0, integer height = 240, integer on_change_rid = -1)
	atom ed = lvgl_code_editor_create(parent_handle(parent), text)
	lvgl_set_size(ed, lvgl_pct(100), height)
	if readonly then
		lvgl_code_editor_set_readonly(ed, 1)
	else
		lvgl_group_add(lvgl_code_editor_get_textarea(ed))
	end if
	integer id = reg_widget(ed, KIND_CODE_ED)
	if on_change_rid >= 0 then
		ui_on_change(id, on_change_rid)
	end if
	return id
end function

--**
-- Create a clickable button with an optional click handler.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `text`: button caption text.
-- - `on_click_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Button widget ID (`>= 1`).
--
-- Example:
-- ```euphoria
-- integer btn = ui_button(card, "Save", routine_id("on_save"))
-- ```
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
-- Create a single-line text input box (full parent width).
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `placeholder`: hint text shown when empty (default `""`).
-- - `password`: `1` to mask entered characters, `0` for plain text (default `0`).
-- - `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Input widget ID (`>= 1`).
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
-- Create a labeled checkbox.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `text`: label displayed beside the checkbox.
-- - `checked`: initial state (`1` = checked, `0` = unchecked, default `0`).
-- - `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Checkbox widget ID (`>= 1`).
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
-- Create an on/off toggle switch.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `checked`: initial state (`1` = on, `0` = off, default `0`).
-- - `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Switch widget ID (`>= 1`).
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
-- Create a horizontal numeric slider (full parent width).
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `min_val`: minimum integer value (default `0`).
-- - `max_val`: maximum integer value (default `100`).
-- - `value`: initial value (default `0`).
-- - `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Slider widget ID (`>= 1`).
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
-- Create a horizontal progress bar (`0..max_val`, full parent width).
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `value`: initial progress value (default `0`).
-- - `max_val`: maximum value (default `100`).
--
-- Returns:
-- Progress bar widget ID (`>= 1`).
public function ui_progress(integer parent, integer value = 0, integer max_val = 100)
	atom bar = lvgl_bar_create(parent_handle(parent), 0, max_val, value)
	lvgl_set_width(bar, lvgl_pct(100))
	return reg_widget(bar, KIND_PROGRESS)
end function

--**
-- Create a dropdown menu from a sequence of option strings.
-- Selection index is **1-based** (Euphoria style).
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `options`: sequence of UTF-8 strings (e.g. `{"Low", "Medium", "High"}`).
-- - `selected`: 1-based initial selected index (default `1`).
-- - `on_change_rid`: optional `routine_id()` of `procedure handler(integer id)` (default `-1`).
--
-- Returns:
-- Dropdown widget ID (`>= 1`).
--
-- Example:
-- ```euphoria
-- integer dd = ui_dropdown(card, {"Alpha", "Beta", "Gamma"}, 2)
-- -- ui_get_value(dd) -> 2, ui_get_text(dd) -> "Beta"
-- ```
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
-- Create a tabbed view container with named pages.
--
-- Parameters:
-- - `parent`: parent container ID (`0` = main window).
-- - `tab_names`: sequence of tab titles (e.g. `{"General", "Logs"}`).
--
-- Returns:
-- Sequence of tab page container IDs in the same order as `tab_names` (`tabs[1]`, `tabs[2]`, ...).
--
-- Example:
-- ```euphoria
-- sequence tabs = ui_tabs(win, {"Main", "Settings"})
-- {} = ui_label(tabs[1], "Home content")
-- {} = ui_label(tabs[2], "Options here")
-- ```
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
-- Display a simple modal alert dialog with an optional footer button and close icon.
--
-- Parameters:
-- - `title`: dialog header title.
-- - `body`: dialog message body text.
-- - `ok_text`: footer button label (default `"OK"`; `""` omits footer button).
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
-- Update text on a label, title, button, input, or checkbox.
--
-- Parameters:
-- - `id`: widget ID.
-- - `text`: new UTF-8 string.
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
	elsif k = KIND_CODE_ED then
		lvgl_code_editor_set_text(h, text)
	elsif k = KIND_CHECKBOX then
		lvgl_checkbox_set_text(h, text)
	end if
end procedure

--**
-- Read text from a label, title, button, input, or the selected dropdown option.
--
-- Parameters:
-- - `id`: widget ID.
--
-- Returns:
-- UTF-8 string, or `""` for invalid/unsupported widget IDs.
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
	elsif k = KIND_CODE_ED then
		return lvgl_code_editor_get_text(h)
	elsif k = KIND_DROPDOWN then
		return lvgl_dropdown_get_selected_text(h)
	end if
	return ""
end function

--**
-- Set the numeric value on a slider, progress bar, or dropdown (1-based index).
--
-- Parameters:
-- - `id`: widget ID.
-- - `value`: new integer value (1-based for dropdowns).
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
-- Read the numeric value from a slider, progress bar, or dropdown (1-based index).
--
-- Parameters:
-- - `id`: widget ID.
--
-- Returns:
-- Current integer value (1-based for dropdowns), or `0` for invalid/unsupported IDs.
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
-- Set checked state on a checkbox or switch.
--
-- Parameters:
-- - `id`: widget ID.
-- - `checked`: `1` (checked/on) or `0` (unchecked/off).
public procedure ui_set_checked(integer id, integer checked)
	if not valid_id(id) then
		return
	end if
	lvgl_obj_set_checked(g_widgets[id][W_HANDLE], checked)
end procedure

--**
-- Read checked state from a checkbox or switch.
--
-- Parameters:
-- - `id`: widget ID.
--
-- Returns:
-- `1` if checked/on, `0` otherwise.
public function ui_is_checked(integer id)
	if not valid_id(id) then
		return 0
	end if
	return lvgl_obj_is_checked(g_widgets[id][W_HANDLE])
end function

--**
-- Enable or disable user interaction on a widget.
--
-- Parameters:
-- - `id`: widget ID.
-- - `enabled`: `1` to enable, `0` to disable (greyed out).
public procedure ui_set_enabled(integer id, integer enabled)
	if valid_id(id) then
		lvgl_obj_set_enabled(g_widgets[id][W_HANDLE], enabled)
	end if
end procedure

--**
-- Show or hide a widget without deleting it.
--
-- Parameters:
-- - `id`: widget ID.
-- - `visible`: `1` to show, `0` to hide.
public procedure ui_set_visible(integer id, integer visible)
	if valid_id(id) then
		lvgl_obj_set_visible(g_widgets[id][W_HANDLE], visible)
	end if
end procedure

-- ============================================================================
-- Loop & Thread Bridge
-- ============================================================================

--**
-- Thread-safe: send `payload` from any worker thread to `chan_ui` and
-- immediately wake the UI event loop.
--
-- Parameters:
-- - `chan_ui`: `std/thread.e` channel handle.
-- - `payload`: any Euphoria object.
--
-- Returns:
-- `CHAN_OK` (`1`) on success, or `CHAN_CLOSED` (`-1`) if closed.
public function ui_post(atom chan_ui, object payload)
	return lvgl_post(chan_ui, payload)
end function

--**
-- Request the `ui_run()` loop to exit cleanly on the next iteration.
public procedure ui_quit()
	lvgl_request_quit()
end procedure

--**
-- Execute a single UI iteration (drain channel messages, dispatch click/change
-- handlers, process LVGL/SDL tick). Useful for custom loops or headless tests.
--
-- Parameters:
-- - `chan_ui`: optional `std/thread.e` channel handle (default `0`).
-- - `on_msg_rid`: optional `routine_id()` of `procedure handler(object msg)` (default `-1`).
-- - `wait_ms`: max milliseconds to wait for SDL events (default `16`).
--
-- Returns:
-- `1` while running, `0` when quit was requested or window was closed.
public function ui_step(atom chan_ui = 0, integer on_msg_rid = -1, integer wait_ms = 16)
	lvgl_drain_channel(chan_ui, on_msg_rid)
	ui_dispatch_events()
	return lvgl_step(wait_ms)
end function

--**
-- Run the main UI event loop until window close, `ui_quit()`, or `max_frames`.
-- Automatically shuts down LVGL/SDL3 and resets the Layer 1 widget registry on exit.
--
-- Parameters:
-- - `chan_ui`: optional `std/thread.e` channel handle for worker -> UI messages (default `0`).
-- - `on_msg_rid`: optional `routine_id()` of `procedure handler(object msg)` (default `-1`).
-- - `max_frames`: stop after N frames when `> 0` (default `0` = unlimited).
--
-- Example:
-- ```euphoria
-- ui_run(ch_ui, routine_id("on_worker_msg"))
-- ```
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
