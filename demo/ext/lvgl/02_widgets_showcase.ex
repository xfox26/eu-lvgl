-- Demo 02: Widgets, Layout (Flexbox/Grid), Chart, Table, and Theme Showcase.
-- Uses Layer 2 APIs for granular control while keeping code readable.
-- Run: eui demo/ext/lvgl/02_widgets_showcase.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=5 eui demo/ext/lvgl/02_widgets_showcase.ex

include std/get.e
include ext/lvgl/lvgl.e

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

integer g_dark = 1
atom g_slider = 0
atom g_bar = 0
atom g_lbl_val = 0
atom g_theme_btn = 0

procedure on_ui_event(atom obj, integer code, atom tag)
	if tag = 1 and code = EVENT_VALUE_CHANGED then
		integer v = lvgl_slider_get_value(g_slider)
		lvgl_bar_set_value(g_bar, v, 0)
		lvgl_label_set_text(g_lbl_val, sprintf("Slider value: %d%%", {v}))
	elsif tag = 2 and code = EVENT_CLICKED then
		g_dark = not g_dark
		lvgl_set_theme(g_dark, COLOR_PRIMARY, COLOR_SUCCESS)
		if g_dark then
			lvgl_button_set_text(g_theme_btn, "Switch to Light")
		else
			lvgl_button_set_text(g_theme_btn, "Switch to Dark")
		end if
	end if
end procedure

if lvgl_init("eu-lvgl Widgets Showcase", 860, 580, 1) != 0 then
	puts(2, "Init error: " & lvgl_last_error() & "\n")
	abort(1)
end if

atom scr = lvgl_screen_active()
lvgl_bg_color(scr, COLOR_BG_DARK, OPA_COVER)
lvgl_flex_flow(scr, FLEX_COLUMN)
lvgl_pad_all(scr, 14)
lvgl_pad_gap(scr, 10, 10)

-- Header row
atom hdr = lvgl_panel_create(scr)
lvgl_set_size(hdr, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(hdr, FLEX_ROW)
lvgl_flex_align(hdr, FLEX_ALIGN_SPACE_BETWEEN, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_obj_set_scrollable(hdr, 0)

atom title = lvgl_label_create(hdr, "eu-lvgl Showcase")
lvgl_font_size(title, 22)
lvgl_text_color(title, COLOR_TEXT)

g_theme_btn = lvgl_button_create(hdr, "Switch to Light")
{} = lvgl_bind_event(g_theme_btn, EVENT_CLICKED, 2)

-- Tabs
atom tv = lvgl_tabview_create(scr)
lvgl_set_size(tv, lvgl_pct(100), lvgl_pct(86))

atom tab_controls = lvgl_tabview_add_tab(tv, "Controls")
atom tab_data = lvgl_tabview_add_tab(tv, "Table & Chart")
atom tab_list = lvgl_tabview_add_tab(tv, "List & Grid")

-- Tab 1: Controls
lvgl_flex_flow(tab_controls, FLEX_COLUMN)
lvgl_pad_all(tab_controls, 12)
lvgl_pad_gap(tab_controls, 10, 10)

atom inp = lvgl_textarea_create(tab_controls, "Enter your name...", 1)
lvgl_set_width(inp, lvgl_pct(60))
lvgl_group_add(inp)

atom dd = lvgl_dropdown_create(tab_controls, {"Dark Slate", "Nordic Blue", "Emerald", "Amber"})
lvgl_dropdown_set_selected(dd, 1)
lvgl_group_add(dd)

atom cb = lvgl_checkbox_create(tab_controls, "Enable hardware acceleration")
lvgl_checkbox_set_checked(cb, 1)

atom sw_row = lvgl_panel_create(tab_controls)
lvgl_set_size(sw_row, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(sw_row, FLEX_ROW)
lvgl_flex_align(sw_row, FLEX_ALIGN_START, FLEX_ALIGN_CENTER, FLEX_ALIGN_CENTER)
lvgl_pad_gap(sw_row, 8, 8)
{} = lvgl_label_create(sw_row, "Notifications:")
atom sw = lvgl_switch_create(sw_row)
lvgl_switch_set_checked(sw, 1)

g_lbl_val = lvgl_label_create(tab_controls, "Slider value: 60%")
g_slider = lvgl_slider_create(tab_controls, 0, 100, 60)
lvgl_set_width(g_slider, lvgl_pct(70))
{} = lvgl_bind_event(g_slider, EVENT_VALUE_CHANGED, 1)

g_bar = lvgl_bar_create(tab_controls, 0, 100, 60)
lvgl_set_width(g_bar, lvgl_pct(70))

-- Tab 2: Table & Chart
lvgl_flex_flow(tab_data, FLEX_ROW)
lvgl_pad_all(tab_data, 10)
lvgl_pad_gap(tab_data, 12, 12)

atom tbl = lvgl_table_create(tab_data, 4, 2)
lvgl_table_set_col_width(tbl, 0, 160)
lvgl_table_set_col_width(tbl, 1, 140)
lvgl_table_set_cell(tbl, 0, 0, "Metric")
lvgl_table_set_cell(tbl, 0, 1, "Value")
lvgl_table_set_cell(tbl, 1, 0, "LVGL")
lvgl_table_set_cell(tbl, 1, 1, lvgl_engine_version())
lvgl_table_set_cell(tbl, 2, 0, "Target FPS")
lvgl_table_set_cell(tbl, 2, 1, "60")
lvgl_table_set_cell(tbl, 3, 0, "Theme")
lvgl_table_set_cell(tbl, 3, 1, "Dark")

atom chart = lvgl_chart_create(tab_data, CHART_TYPE_LINE, 10)
lvgl_set_size(chart, 360, 220)
lvgl_chart_set_range(chart, 0, 100)
atom s1 = lvgl_chart_add_series(chart, COLOR_PRIMARY)
atom s2 = lvgl_chart_add_series(chart, COLOR_SUCCESS)
sequence pts1 = {15, 28, 35, 42, 60, 58, 72, 81, 76, 90}
sequence pts2 = {10, 18, 25, 30, 38, 45, 52, 60, 68, 74}
for i = 1 to length(pts1) do
	lvgl_chart_set_next_value(chart, s1, pts1[i])
	lvgl_chart_set_next_value(chart, s2, pts2[i])
end for
lvgl_chart_refresh(chart)

-- Tab 3: List & Grid
lvgl_flex_flow(tab_list, FLEX_ROW)
lvgl_pad_all(tab_list, 10)
lvgl_pad_gap(tab_list, 12, 12)

atom lst = lvgl_list_create(tab_list)
lvgl_set_size(lst, 240, 240)
{} = lvgl_list_add_text(lst, "Navigation")
{} = lvgl_list_add_button(lst, "Dashboard")
{} = lvgl_list_add_button(lst, "Workers")
{} = lvgl_list_add_button(lst, "Settings")

atom grid = lvgl_panel_create(tab_list)
lvgl_set_size(grid, 360, 240)
{} = lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(1)}, {lvgl_grid_content(), lvgl_fr(1)})
lvgl_pad_gap(grid, 8, 8)
atom sp = lvgl_spinner_create(grid, 1000, 60)
lvgl_set_size(sp, 64, 64)
lvgl_grid_cell(sp, 0, 0)
atom arc = lvgl_arc_create(grid, 0, 100, 72)
lvgl_set_size(arc, 96, 96)
lvgl_grid_cell(arc, 1, 0)

lvgl_run_loop(0, -1, 16, routine_id("on_ui_event"), demo_max_frames())
lvgl_shutdown()
