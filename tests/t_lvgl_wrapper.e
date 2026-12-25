-- Phase 3 headless verification test for both Layer 1 (ui_*) and Layer 2 (lvgl_*).
-- Run with: SDL_VIDEODRIVER=dummy eui tests/t_lvgl_wrapper.e

include std/thread.e
include std/text.e
include ext/lvgl/lvgl.e

integer checks = 0
integer failures = 0

procedure assert_true(integer cond, sequence msg)
	checks += 1
	if not cond then
		printf(2, "FAIL: %s\n", {msg})
		failures += 1
	end if
end procedure

procedure assert_eq(object actual, object expected, sequence msg)
	checks += 1
	if not equal(actual, expected) then
		printf(2, "FAIL: %s (expected=%s actual=%s)\n", {msg, sprint(expected), sprint(actual)})
		failures += 1
	end if
end procedure

-- ============================================================================
-- Test Layer 1 (Simple / Declarative UI + std/thread.e channel bridge)
-- ============================================================================

integer g_msg_count = 0
integer g_lbl_status = 0
integer g_bar_prog = 0
integer g_last_prog = 0

procedure on_ui_msg(object msg)
	g_msg_count += 1
	if sequence(msg) and length(msg) = 2 then
		ui_set_text(g_lbl_status, sprintf("Worker: %s (%d%%)", {msg[1], msg[2]}))
		ui_set_value(g_bar_prog, msg[2])
		g_last_prog = ui_get_value(g_bar_prog)
	end if
end procedure

procedure ui_worker(atom ch)
	for i = 1 to 3 do
		{} = ui_post(ch, {"tick", i * 30})
	end for
end procedure

procedure test_layer1()
	integer win = ui_window("Layer 1 Test", 640, 480, 1)
	assert_true(win > 0, "ui_window returns valid id")

	integer card = ui_card(win)
	integer row = ui_hbox(card, 8)
	integer title = ui_title(card, "eu-lvgl Layer 1")
	g_lbl_status = ui_label(card, "Waiting...")
	integer inp = ui_input(card, "Name")
	integer chk = ui_checkbox(card, "Enabled", 1)
	integer sw = ui_switch(row, 1)
	integer sl = ui_slider(card, 0, 100, 35)
	g_bar_prog = ui_progress(card, 0, 100)
	integer dd = ui_dropdown(card, {"Alpha", "Beta", "Gamma"}, 2)
	integer ced = ui_code_editor(card, "a = 1\nb = 2\nc = 3", 0, 120)
	assert_eq(ui_get_text(ced), "a = 1\nb = 2\nc = 3", "ui_code_editor initial text")
	ui_set_text(ced, "x = 10\ny = 20")
	assert_eq(ui_get_text(ced), "x = 10\ny = 20", "ui_code_editor updated text")
	sequence tabs = ui_tabs(win, {"Main", "Logs"})
	assert_eq(length(tabs), 2, "ui_tabs returns 2 tab ids")
	{} = ui_label(tabs[1], "Inside tab 1")
	{} = ui_label(tabs[2], "Inside tab 2")

	ui_set_text(inp, "Euphoria")
	assert_eq(ui_get_text(inp), "Euphoria", "ui_input text roundtrip")
	assert_eq(ui_get_text(title), "eu-lvgl Layer 1", "ui_title text")
	assert_eq(ui_is_checked(chk), 1, "ui_checkbox checked")
	assert_eq(ui_is_checked(sw), 1, "ui_switch checked")
	ui_set_checked(sw, 0)
	assert_eq(ui_is_checked(sw), 0, "ui_switch unchecked")
	assert_eq(ui_get_value(sl), 35, "ui_slider initial")
	ui_set_value(sl, 80)
	assert_eq(ui_get_value(sl), 80, "ui_slider updated")
	assert_eq(ui_get_value(dd), 2, "ui_dropdown 1-based selected index")
	assert_eq(ui_get_text(dd), "Beta", "ui_dropdown selected text")

	ui_set_theme("auto", "dark")
	ui_set_theme("fluent", "light")
	ui_set_theme("nord", "dark")
	assert_eq(ui_load_theme("demo/ext/lvgl/themes/cyber_amber.theme"), 1, "ui_load_theme cyber_amber")
	assert_eq(ui_load_theme("demo/ext/lvgl/themes/does_not_exist.theme"), 0, "ui_load_theme missing file")
	assert_eq(ui_get_resize_mode(), RESIZE_REALTIME, "ui_get_resize_mode default realtime")
	ui_set_resize_mode("deferred")
	assert_eq(ui_get_resize_mode(), RESIZE_DEFERRED, "ui_set_resize_mode deferred")
	ui_set_resize_mode("realtime")
	assert_eq(ui_get_resize_mode(), RESIZE_REALTIME, "ui_set_resize_mode realtime")

	ui_set_enabled(inp, 0)
	ui_set_enabled(inp, 1)
	ui_set_visible(inp, 0)
	ui_set_visible(inp, 1)
	ui_alert("Notice", "Headless alert ok")

	atom ch = chan_create(16)
	atom t = thread_create(routine_id("ui_worker"), {ch}, 1)
	assert_true(t != 0, "thread_create ui_worker")
	{} = thread_join(t)

	ui_run(ch, routine_id("on_ui_msg"), 5)
	assert_eq(g_msg_count, 3, "received all 3 worker messages")
	assert_eq(g_last_prog, 90, "progress updated by worker message")
	chan_destroy(ch)
end procedure

-- ============================================================================
-- Test Layer 2 (Full widgets, Grid, Style, Events: queue + C callback)
-- ============================================================================

integer g_raw_cb_hits = 0
atom    g_raw_cb_tag = 0

function on_raw_delete(atom obj, integer code, atom user_data)
	if code = EVENT_DELETE then
		g_raw_cb_hits += 1
		g_raw_cb_tag = user_data
	end if
	return 0
end function

procedure test_layer2()
	assert_true(length(lvgl_version()) > 0, "lvgl_version non-empty")
	assert_eq(lvgl_engine_version(), "9.6.1", "lvgl_engine_version")
	assert_true(lvgl_sdl_version() >= 3004000, "lvgl_sdl_version >= 3.4")

	assert_eq(lvgl_init("Layer 2 Test", 800, 600, 1), 0, "lvgl_init")
	assert_eq(lvgl_window_size(), {800, 600}, "lvgl_window_size")

	atom scr = lvgl_screen_active()
	atom grid = lvgl_panel_create(scr)
	lvgl_set_size(grid, lvgl_pct(100), lvgl_pct(100))
	lvgl_pad_all(grid, 12)
	lvgl_pad_gap(grid, 8, 8)
	assert_eq(lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(1)}, {lvgl_grid_content(), lvgl_fr(1)}), 0, "lvgl_grid_set")

	atom lbl = lvgl_label_create(grid, "Grid Cell")
	lvgl_grid_cell(lbl, 0, 0)
	lvgl_text_color(lbl, lvgl_rgb(230, 234, 242))
	lvgl_font_size(lbl, 16)

	atom btn = lvgl_button_create(grid, "Action")
	lvgl_grid_cell(btn, 1, 0)
	atom code_ed = lvgl_code_editor_create(grid, "l1\nl2\nl3\nl4")
	assert_eq(lvgl_code_editor_get_line_count(code_ed), 4, "lvgl_code_editor line count")
	lvgl_code_editor_set_text(code_ed, "one\ntwo")
	assert_eq(lvgl_code_editor_get_text(code_ed), "one\ntwo", "lvgl_code_editor get_text")
	assert_eq(lvgl_code_editor_get_line_count(code_ed), 2, "lvgl_code_editor updated line count")
	lvgl_code_editor_set_readonly(code_ed, 1)
	lvgl_code_editor_set_readonly(code_ed, 0)
	lvgl_code_editor_set_font_size(code_ed, 16)
	assert_true(lvgl_code_editor_get_textarea(code_ed) != 0, "lvgl_code_editor textarea handle")
	integer r1 = lvgl_on_event(btn, EVENT_DELETE, routine_id("on_raw_delete"), #CAFE)
	integer r2 = lvgl_bind_event(btn, EVENT_DELETE, 99)
	assert_true(r1 > 0 and r2 > 0, "event registrations")

	atom lst = lvgl_list_create(grid)
	{} = lvgl_list_add_text(lst, "Items")
	atom lbtn = lvgl_list_add_button(lst, "First")
	assert_eq(lvgl_list_get_button_text(lst, lbtn), "First", "list button text")

	atom tbl = lvgl_table_create(grid, 2, 2)
	lvgl_table_set_cell(tbl, 0, 0, "A")
	lvgl_table_set_cell(tbl, 1, 1, "42")
	assert_eq(lvgl_table_get_cell(tbl, 1, 1), "42", "table cell")

	atom ch = lvgl_chart_create(grid, CHART_TYPE_LINE, 8)
	lvgl_chart_set_range(ch, 0, 100)
	atom s = lvgl_chart_add_series(ch, COLOR_PRIMARY)
	lvgl_chart_set_next_value(ch, s, 50)
	lvgl_chart_refresh(ch)

	assert_eq(lvgl_get_resize_mode(), RESIZE_REALTIME, "lvgl_get_resize_mode default realtime")
	lvgl_set_resize_mode(RESIZE_DEFERRED)
	assert_eq(lvgl_get_resize_mode(), RESIZE_DEFERRED, "lvgl_set_resize_mode deferred")
	lvgl_set_resize_mode(RESIZE_REALTIME)
	assert_eq(lvgl_get_resize_mode(), RESIZE_REALTIME, "lvgl_set_resize_mode realtime")

	lvgl_set_preset_theme(THEME_DRACULA, 1)
	lvgl_theme_set_token(THEME_TOK_PRIMARY, #12AB34)
	lvgl_theme_apply()
	assert_eq(lvgl_load_theme_file("demo/ext/lvgl/themes/forest_mint.theme"), 1, "lvgl_load_theme_file forest_mint")
	assert_eq(lvgl_load_theme_file("demo/ext/lvgl/themes/fluent_light.theme"), 1, "lvgl_load_theme_file fluent_light")
	assert_eq(lvgl_load_theme_file("demo/ext/lvgl/themes/missing.theme"), 0, "lvgl_load_theme_file missing")

	lvgl_set_theme(0, COLOR_PRIMARY, COLOR_SUCCESS)
	lvgl_set_theme(1, COLOR_PRIMARY, COLOR_SUCCESS)

	lvgl_run_loop(0, -1, 10, -1, 3)

	lvgl_obj_delete(btn)
	assert_eq(g_raw_cb_hits, 1, "raw delete callback fired")
	assert_eq(g_raw_cb_tag, #CAFE, "raw delete callback user_data")

	sequence ev = lvgl_poll_event()
	assert_true(length(ev) = 3 and ev[2] = EVENT_DELETE and ev[3] = 99, "polled delete event")

	lvgl_shutdown()
end procedure

test_layer1()
test_layer2()

if failures = 0 then
	printf(1, "PASS: t_lvgl_wrapper (%d checks)\n", {checks})
else
	printf(2, "FAIL: t_lvgl_wrapper (%d/%d failed)\n", {failures, checks})
	abort(1)
end if
