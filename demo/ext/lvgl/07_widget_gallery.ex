-- ============================================================================
-- Demo 07: Complete Widget & Layout Gallery (Copy-Paste Quick Reference)
-- ============================================================================
-- Every widget and layout primitive available in `eu-lvgl` organized into
-- 4 clean tabs with heavily commented code so you can copy-paste snippets
-- straight into your own Threaded Euphoria applications.
--
-- Run:         eui demo/ext/lvgl/07_widget_gallery.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=8 eui demo/ext/lvgl/07_widget_gallery.ex
-- ============================================================================

include std/get.e
include ext/lvgl/lvgl.e

-- Helper to allow bounded headless execution in CI (returns 0 = unlimited).
function demo_max_frames()
	object env = getenv("EULVGL_DEMO_FRAMES")
	if sequence(env) and length(env) > 0 then
		sequence v = value(env)
		if v[1] = GET_SUCCESS and v[2] > 0 then
			return floor(v[2])
		end if
	end if
	return 0
end function

-- Event tags (arbitrary integers passed to lvgl_bind_event)
constant
	TAG_BTN_CLICK    = 1,
	TAG_BTN_MSGBOX   = 2,
	TAG_SLIDER       = 3,
	TAG_DROPDOWN     = 4,
	TAG_CHECKBOX     = 5,
	TAG_SWITCH       = 6,
	TAG_ARC          = 7,
	TAG_THEME_TOGGLE = 8,
	TAG_CODE_ED      = 9,
	TAG_CODE_RO      = 10

-- Handles shared with our event handler
atom g_lbl_status = 0
atom g_slider = 0
atom g_bar = 0
atom g_arc = 0
atom g_dd = 0
atom g_cb = 0
atom g_sw = 0
atom g_code_ed = 0
atom g_cb_ro = 0
atom g_lbl_lines = 0
integer g_clicks = 0
integer g_dark = 1

-- Single centralized event handler using the built-in polled queue (no call_back!)
procedure on_gallery_event(atom obj, integer code, atom tag)
	if tag = TAG_BTN_CLICK and code = EVENT_CLICKED then
		g_clicks += 1
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Button clicked %d time(s)", {g_clicks}))

	elsif tag = TAG_BTN_MSGBOX and code = EVENT_CLICKED then
		-- Modal MsgBox: title, body, add_close_btn (1/0)
		atom mb = lvgl_msgbox_create("Hello from MsgBox", "Click X to close this dialog.", 1)
		{} = lvgl_msgbox_add_button(mb, "Got it")

	elsif tag = TAG_SLIDER and code = EVENT_VALUE_CHANGED then
		integer v = lvgl_slider_get_value(g_slider)
		lvgl_bar_set_value(g_bar, v, 0)
		lvgl_arc_set_value(g_arc, v)
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Slider = %d%%", {v}))

	elsif tag = TAG_ARC and code = EVENT_VALUE_CHANGED then
		integer v = lvgl_arc_get_value(g_arc)
		lvgl_slider_set_value(g_slider, v, 0)
		lvgl_bar_set_value(g_bar, v, 0)
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Arc = %d%%", {v}))

	elsif tag = TAG_DROPDOWN and code = EVENT_VALUE_CHANGED then
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Dropdown #%d = %s",
			{lvgl_dropdown_get_selected(g_dd), lvgl_dropdown_get_selected_text(g_dd)}))

	elsif tag = TAG_CHECKBOX and code = EVENT_VALUE_CHANGED then
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Checkbox = %d",
			{lvgl_checkbox_is_checked(g_cb)}))

	elsif tag = TAG_SWITCH and code = EVENT_VALUE_CHANGED then
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Switch = %d",
			{lvgl_switch_is_checked(g_sw)}))

	elsif tag = TAG_THEME_TOGGLE and code = EVENT_CLICKED then
		g_dark = not g_dark
		lvgl_set_preset_theme(THEME_AUTO, g_dark)

	elsif tag = TAG_CODE_ED and code = EVENT_VALUE_CHANGED then
		integer lines = lvgl_code_editor_get_line_count(g_code_ed)
		lvgl_label_set_text(g_lbl_lines, sprintf("Lines: %d", {lines}))

	elsif tag = TAG_CODE_RO and code = EVENT_VALUE_CHANGED then
		integer ro = lvgl_checkbox_is_checked(g_cb_ro)
		lvgl_code_editor_set_readonly(g_code_ed, ro)
		lvgl_label_set_text(g_lbl_status, sprintf("Status: Code Editor read-only = %d", {ro}))
	end if
end procedure

-- ----------------------------------------------------------------------------
-- 1. Initialize Window & Theme
-- ----------------------------------------------------------------------------
if lvgl_init("eu-lvgl Widget Gallery", 940, 620, 1) != 0 then
	puts(2, "Failed to initialize eu-lvgl: " & lvgl_last_error() & "\n")
	abort(1)
end if
-- Automatically match OS feel (Fluent on Windows, Adwaita on Linux)
lvgl_set_preset_theme(THEME_AUTO, 1)
-- Default resize mode is RESIZE_REALTIME (continuous redraw while dragging)
lvgl_set_resize_mode(RESIZE_REALTIME)

atom scr = lvgl_screen_active()
lvgl_flex_flow(scr, FLEX_COLUMN)
lvgl_pad_all(scr, 14)
lvgl_pad_gap(scr, 10, 10)

-- ----------------------------------------------------------------------------
-- Header Bar (Title + Status + Light/Dark Toggle)
-- ----------------------------------------------------------------------------
atom hdr = lvgl_panel_create(scr)
lvgl_set_size(hdr, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(hdr, FLEX_ROW)
lvgl_flex_align(hdr, FLEX_ALIGN_SPACE_BETWEEN, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_obj_set_scrollable(hdr, 0)

atom title = lvgl_label_create(hdr, "eu-lvgl Complete Widget Gallery")
lvgl_font_size(title, 20)

atom btn_theme = lvgl_button_create(hdr, "Toggle Light / Dark")
{} = lvgl_bind_event(btn_theme, EVENT_CLICKED, TAG_THEME_TOGGLE)

g_lbl_status = lvgl_label_create(scr, "Status: Interact with any widget below.")
lvgl_text_color(g_lbl_status, COLOR_PRIMARY)

-- ----------------------------------------------------------------------------
-- TabView organizing all widgets into 4 reference pages
-- ----------------------------------------------------------------------------
atom tv = lvgl_tabview_create(scr)
lvgl_set_size(tv, lvgl_pct(100), lvgl_pct(84))

atom tab_basic   = lvgl_tabview_add_tab(tv, "1. Basics & Text")
atom tab_numeric = lvgl_tabview_add_tab(tv, "2. Numeric & Choice")
atom tab_data    = lvgl_tabview_add_tab(tv, "3. Data & Dialogs")
atom tab_layout  = lvgl_tabview_add_tab(tv, "4. Layouts")
atom tab_code    = lvgl_tabview_add_tab(tv, "5. Code Editor")

-- ============================================================================
-- TAB 1: Labels, Buttons, TextAreas, Checkboxes, Switches
-- ============================================================================
lvgl_flex_flow(tab_basic, FLEX_COLUMN)
lvgl_pad_all(tab_basic, 12)
lvgl_pad_gap(tab_basic, 10, 10)

-- LABEL: sizes (Montserrat 12/14/16/18/20/24) + long text modes
atom l1 = lvgl_label_create(tab_basic, "Label (24 px): Heading Example")
lvgl_font_size(l1, 24)
atom l2 = lvgl_label_create(tab_basic, "Label (14 px, UTF-8): ação, é, 漢字 — supports WRAP, DOTS, SCROLL, CLIP.")
lvgl_set_width(l2, lvgl_pct(90))
lvgl_label_set_long_mode(l2, LABEL_LONG_WRAP)

-- BUTTONS: enabled, disabled, and event binding
atom btn_row = lvgl_panel_create(tab_basic)
lvgl_set_size(btn_row, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(btn_row, FLEX_ROW)
lvgl_pad_gap(btn_row, 10, 10)
lvgl_obj_set_scrollable(btn_row, 0)

atom btn_ok = lvgl_button_create(btn_row, "Click Counter")
lvgl_group_add(btn_ok) -- add to Tab focus ring
{} = lvgl_bind_event(btn_ok, EVENT_CLICKED, TAG_BTN_CLICK)

atom btn_dis = lvgl_button_create(btn_row, "Disabled Button")
lvgl_obj_set_enabled(btn_dis, 0)

-- TEXTAREA: single-line, password, numeric filter, and multi-line
atom ta_row = lvgl_panel_create(tab_basic)
lvgl_set_size(ta_row, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(ta_row, FLEX_ROW)
lvgl_pad_gap(ta_row, 10, 10)
lvgl_obj_set_scrollable(ta_row, 0)

atom ta_single = lvgl_textarea_create(ta_row, "Single-line input...", 1)
lvgl_set_width(ta_single, lvgl_pct(32))
lvgl_group_add(ta_single)

atom ta_pass = lvgl_textarea_create(ta_row, "Password...", 1)
lvgl_set_width(ta_pass, lvgl_pct(32))
lvgl_textarea_set_password_mode(ta_pass, 1)
lvgl_group_add(ta_pass)

atom ta_num = lvgl_textarea_create(ta_row, "Digits only (max 8)...", 1)
lvgl_set_width(ta_num, lvgl_pct(32))
lvgl_textarea_set_accepted_chars(ta_num, "0123456789.-")
lvgl_textarea_set_max_length(ta_num, 8)
lvgl_group_add(ta_num)

atom ta_multi = lvgl_textarea_create(tab_basic, "Multi-line TextArea:\nType notes here...", 0)
lvgl_set_size(ta_multi, lvgl_pct(98), 80)
lvgl_group_add(ta_multi)

-- CHECKBOX & SWITCH
atom tog_row = lvgl_panel_create(tab_basic)
lvgl_set_size(tog_row, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(tog_row, FLEX_ROW)
lvgl_flex_align(tog_row, FLEX_ALIGN_START, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_pad_gap(tog_row, 16, 16)
lvgl_obj_set_scrollable(tog_row, 0)

g_cb = lvgl_checkbox_create(tog_row, "Checkbox option")
lvgl_checkbox_set_checked(g_cb, 1)
{} = lvgl_bind_event(g_cb, EVENT_VALUE_CHANGED, TAG_CHECKBOX)

{} = lvgl_label_create(tog_row, "Toggle Switch:")
g_sw = lvgl_switch_create(tog_row)
lvgl_switch_set_checked(g_sw, 1)
{} = lvgl_bind_event(g_sw, EVENT_VALUE_CHANGED, TAG_SWITCH)

-- ============================================================================
-- TAB 2: Slider, Progress Bar, Dropdown, Arc, Spinner
-- ============================================================================
lvgl_flex_flow(tab_numeric, FLEX_COLUMN)
lvgl_pad_all(tab_numeric, 12)
lvgl_pad_gap(tab_numeric, 12, 12)

-- SLIDER & BAR (synced together in on_gallery_event!)
{} = lvgl_label_create(tab_numeric, "Slider (0..100) synced with Progress Bar and Arc:")
g_slider = lvgl_slider_create(tab_numeric, 0, 100, 60)
lvgl_set_width(g_slider, lvgl_pct(75))
{} = lvgl_bind_event(g_slider, EVENT_VALUE_CHANGED, TAG_SLIDER)

g_bar = lvgl_bar_create(tab_numeric, 0, 100, 60)
lvgl_set_width(g_bar, lvgl_pct(75))

-- DROPDOWN (0-based in Layer 2; use ui_dropdown() in Layer 1 for 1-based!)
{} = lvgl_label_create(tab_numeric, "Dropdown menu (accepts sequence or newline string):")
g_dd = lvgl_dropdown_create(tab_numeric, {"Option A", "Option B", "Option C", "Option D"})
lvgl_dropdown_set_selected(g_dd, 1)
{} = lvgl_bind_event(g_dd, EVENT_VALUE_CHANGED, TAG_DROPDOWN)

-- ARC & SPINNER side by side
atom gauge_row = lvgl_panel_create(tab_numeric)
lvgl_set_size(gauge_row, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(gauge_row, FLEX_ROW)
lvgl_flex_align(gauge_row, FLEX_ALIGN_START, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_pad_gap(gauge_row, 28, 28)
lvgl_obj_set_scrollable(gauge_row, 0)

g_arc = lvgl_arc_create(gauge_row, 0, 100, 60)
lvgl_set_size(g_arc, 110, 110)
{} = lvgl_bind_event(g_arc, EVENT_VALUE_CHANGED, TAG_ARC)

{} = lvgl_label_create(gauge_row, "Spinner:")
atom sp = lvgl_spinner_create(gauge_row, 1000, 60)
lvgl_set_size(sp, 64, 64)

-- ============================================================================
-- TAB 3: List, Table, Chart (Line & Bar), MsgBox
-- ============================================================================
lvgl_flex_flow(tab_data, FLEX_ROW_WRAP)
lvgl_pad_all(tab_data, 10)
lvgl_pad_gap(tab_data, 12, 12)

-- LIST (scrollable flex column with headers and clickable buttons)
atom lst = lvgl_list_create(tab_data)
lvgl_set_size(lst, 180, 210)
{} = lvgl_list_add_text(lst, "Sections")
{} = lvgl_list_add_button(lst, "Overview")
{} = lvgl_list_add_button(lst, "Metrics")
{} = lvgl_list_add_button(lst, "Settings")

-- TABLE (0-based row, col)
atom tbl = lvgl_table_create(tab_data, 4, 2)
lvgl_table_set_col_width(tbl, 0, 130)
lvgl_table_set_col_width(tbl, 1, 100)
lvgl_table_set_cell(tbl, 0, 0, "Widget")
lvgl_table_set_cell(tbl, 0, 1, "Layer")
lvgl_table_set_cell(tbl, 1, 0, "Button")
lvgl_table_set_cell(tbl, 1, 1, "1 & 2")
lvgl_table_set_cell(tbl, 2, 0, "Chart")
lvgl_table_set_cell(tbl, 2, 1, "2")
lvgl_table_set_cell(tbl, 3, 0, "Table")
lvgl_table_set_cell(tbl, 3, 1, "2")

-- LINE CHART (2 colored series)
atom chart_line = lvgl_chart_create(tab_data, CHART_TYPE_LINE, 8)
lvgl_set_size(chart_line, 210, 160)
lvgl_chart_set_range(chart_line, 0, 100)
atom ser_a = lvgl_chart_add_series(chart_line, COLOR_PRIMARY)
atom ser_b = lvgl_chart_add_series(chart_line, COLOR_SUCCESS)
sequence data_a = {20, 35, 30, 55, 60, 72, 68, 90}
sequence data_b = {10, 20, 40, 45, 50, 52, 65, 78}
for i = 1 to length(data_a) do
	lvgl_chart_set_next_value(chart_line, ser_a, data_a[i])
	lvgl_chart_set_next_value(chart_line, ser_b, data_b[i])
end for
lvgl_chart_refresh(chart_line)

-- BAR CHART
atom chart_bar = lvgl_chart_create(tab_data, CHART_TYPE_BAR, 6)
lvgl_set_size(chart_bar, 190, 160)
lvgl_chart_set_range(chart_bar, 0, 100)
atom ser_bar = lvgl_chart_add_series(chart_bar, COLOR_WARNING)
sequence data_bar = {30, 55, 45, 80, 65, 92}
for i = 1 to length(data_bar) do
	lvgl_chart_set_next_value(chart_bar, ser_bar, data_bar[i])
end for
lvgl_chart_refresh(chart_bar)

-- MSGBOX launcher button
atom btn_mb = lvgl_button_create(tab_data, "Open Modal MsgBox")
{} = lvgl_bind_event(btn_mb, EVENT_CLICKED, TAG_BTN_MSGBOX)

-- ============================================================================
-- TAB 4: Flexbox & CSS-Style Grid Layout Examples
-- ============================================================================
lvgl_flex_flow(tab_layout, FLEX_COLUMN)
lvgl_pad_all(tab_layout, 10)
lvgl_pad_gap(tab_layout, 10, 10)

{} = lvgl_label_create(tab_layout, "Flexbox Row (FLEX_ALIGN_SPACE_BETWEEN):")
atom flex_demo = lvgl_obj_create(tab_layout)
lvgl_set_size(flex_demo, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(flex_demo, FLEX_ROW)
lvgl_flex_align(flex_demo, FLEX_ALIGN_SPACE_BETWEEN, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_pad_all(flex_demo, 10)
lvgl_obj_set_scrollable(flex_demo, 0)
{} = lvgl_button_create(flex_demo, "Left")
{} = lvgl_button_create(flex_demo, "Center")
{} = lvgl_button_create(flex_demo, "Right")

{} = lvgl_label_create(tab_layout, "CSS-Style Grid ({1fr, 2fr, 1fr} x {content, 1fr}):")
atom grid = lvgl_panel_create(tab_layout)
lvgl_set_size(grid, lvgl_pct(100), 170)
{} = lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(2), lvgl_fr(1)}, {lvgl_grid_content(), lvgl_fr(1)})
lvgl_pad_gap(grid, 8, 8)
lvgl_obj_set_scrollable(grid, 0)

-- Spanning header cell (col 0, row 0, col_span=3)
atom g_hdr = lvgl_obj_create(grid)
lvgl_bg_color(g_hdr, COLOR_PRIMARY, 220)
lvgl_radius(g_hdr, 6)
lvgl_pad_all(g_hdr, 8)
lvgl_obj_set_scrollable(g_hdr, 0)
atom g_hdr_lbl = lvgl_label_create(g_hdr, "Header (spans 3 columns)")
lvgl_text_color(g_hdr_lbl, #FFFFFF)
lvgl_center(g_hdr_lbl)
lvgl_grid_cell(g_hdr, 0, 0, 3, 1, GRID_ALIGN_STRETCH, GRID_ALIGN_CENTER)

-- Three bottom columns
sequence g_cols = {"Sidebar (1fr)", "Main Content (2fr)", "Aside (1fr)"}
sequence g_clrs = {COLOR_SURFACE, COLOR_SUCCESS, COLOR_WARNING}
for c = 1 to 3 do
	atom cell = lvgl_obj_create(grid)
	lvgl_bg_color(cell, g_clrs[c], 180)
	lvgl_radius(cell, 6)
	lvgl_obj_set_scrollable(cell, 0)
	atom lbl = lvgl_label_create(cell, g_cols[c])
	lvgl_center(lbl)
	lvgl_grid_cell(cell, c - 1, 1, 1, 1, GRID_ALIGN_STRETCH, GRID_ALIGN_STRETCH)
end for

-- ============================================================================
-- TAB 5: Line-Numbered Code Editor (view or edit code with monospace font)
-- ============================================================================
lvgl_flex_flow(tab_code, FLEX_COLUMN)
lvgl_pad_all(tab_code, 10)
lvgl_pad_gap(tab_code, 8, 8)

atom code_hdr = lvgl_panel_create(tab_code)
lvgl_set_size(code_hdr, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(code_hdr, FLEX_ROW)
lvgl_flex_align(code_hdr, FLEX_ALIGN_SPACE_BETWEEN, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_obj_set_scrollable(code_hdr, 0)

g_cb_ro = lvgl_checkbox_create(code_hdr, "Read-only")
{} = lvgl_bind_event(g_cb_ro, EVENT_VALUE_CHANGED, TAG_CODE_RO)

constant SAMPLE_CODE =
	"-- Threaded Euphoria sample (UTF-8: ação, é, 漢字)\n" &
	"include ext/lvgl/lvgl.e\n" &
	"\n" &
	"integer count = 0\n" &
	"integer lbl_status = 0\n" &
	"\n" &
	"procedure on_click(integer id)\n" &
	"    count += 1\n" &
	"    ui_set_text(lbl_status, sprintf(\"Clicks: %d\", {count}))\n" &
	"end procedure\n" &
	"\n" &
	"integer win = ui_window(\"Hello\", 420, 240)\n" &
	"lbl_status = ui_label(win, \"Ready!\")\n" &
	"{} = ui_button(win, \"Click me\", routine_id(\"on_click\"))\n" &
	"ui_run()\n"

g_code_ed = lvgl_code_editor_create(tab_code, SAMPLE_CODE)
lvgl_set_size(g_code_ed, lvgl_pct(100), lvgl_pct(84))
lvgl_group_add(lvgl_code_editor_get_textarea(g_code_ed))
{} = lvgl_bind_event(lvgl_code_editor_get_textarea(g_code_ed), EVENT_VALUE_CHANGED, TAG_CODE_ED)

g_lbl_lines = lvgl_label_create(code_hdr, sprintf("Lines: %d", {lvgl_code_editor_get_line_count(g_code_ed)}))

-- Run main event loop & clean up
lvgl_run_loop(0, -1, 16, routine_id("on_gallery_event"), demo_max_frames())
lvgl_shutdown()
