-- Demo 06: Selectable Live (Realtime) vs Deferred Window Resizing
-- Drag the window border to compare continuous realtime redraw (default)
-- against deferred redraw (updates after releasing the mouse button).
--
-- Run: eui demo/ext/lvgl/06_live_resize_modes.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=8 eui demo/ext/lvgl/06_live_resize_modes.ex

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

atom g_lbl_mode = 0
atom g_lbl_size = 0
atom g_last_w = 0
atom g_last_h = 0

procedure on_event(atom obj, integer code, atom tag)
	if code = EVENT_CLICKED then
		if tag = 1 then
			lvgl_set_resize_mode(RESIZE_REALTIME)
		elsif tag = 2 then
			lvgl_set_resize_mode(RESIZE_DEFERRED)
		end if
		if lvgl_get_resize_mode() = RESIZE_REALTIME then
			lvgl_label_set_text(g_lbl_mode, "Resize mode: REALTIME (updates continuously during drag)")
		else
			lvgl_label_set_text(g_lbl_mode, "Resize mode: DEFERRED (updates on mouse release)")
		end if
	end if
end procedure

if lvgl_init("eu-lvgl Live Resize Modes", 760, 480, 1) != 0 then
	puts(2, "Init error: " & lvgl_last_error() & "\n")
	abort(1)
end if
lvgl_set_preset_theme(THEME_AUTO, 1)

atom scr = lvgl_screen_active()
lvgl_flex_flow(scr, FLEX_COLUMN)
lvgl_pad_all(scr, 16)
lvgl_pad_gap(scr, 12, 12)

atom title = lvgl_label_create(scr, "Window Resize Mode Demo")
lvgl_font_size(title, 22)

g_lbl_mode = lvgl_label_create(scr, "Resize mode: REALTIME (updates continuously during drag)")
g_lbl_size = lvgl_label_create(scr, "Current size: 760 x 480")

atom btn_row = lvgl_panel_create(scr)
lvgl_set_size(btn_row, lvgl_pct(100), lvgl_content())
lvgl_flex_flow(btn_row, FLEX_ROW)
lvgl_pad_gap(btn_row, 10, 10)
lvgl_obj_set_scrollable(btn_row, 0)

atom b_rt = lvgl_button_create(btn_row, "Realtime (Default)")
{} = lvgl_bind_event(b_rt, EVENT_CLICKED, 1)
atom b_df = lvgl_button_create(btn_row, "Deferred (On Release)")
{} = lvgl_bind_event(b_df, EVENT_CLICKED, 2)

-- Responsive 2x2 CSS-style Grid stretches smoothly as you resize the window!
atom grid = lvgl_panel_create(scr)
lvgl_set_size(grid, lvgl_pct(100), lvgl_pct(70))
{} = lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(1)}, {lvgl_fr(1), lvgl_fr(1)})
lvgl_pad_gap(grid, 10, 10)
lvgl_obj_set_scrollable(grid, 0)

sequence colors = {COLOR_PRIMARY, COLOR_SUCCESS, COLOR_WARNING, COLOR_DANGER}
sequence names = {"Top-Left (1fr)", "Top-Right (1fr)", "Bottom-Left (1fr)", "Bottom-Right (1fr)"}
for i = 1 to 4 do
	atom box = lvgl_obj_create(grid)
	lvgl_bg_color(box, colors[i], 200)
	lvgl_radius(box, 10)
	lvgl_obj_set_scrollable(box, 0)
	atom lbl = lvgl_label_create(box, names[i])
	lvgl_text_color(lbl, #FFFFFF)
	lvgl_center(lbl)
	integer col = remainder(i - 1, 2)
	integer row = floor((i - 1) / 2)
	lvgl_grid_cell(box, col, row, 1, 1, GRID_ALIGN_STRETCH, GRID_ALIGN_STRETCH)
end for

integer max_f = demo_max_frames()
integer frames = 0
while lvgl_is_running() do
	sequence sz = lvgl_window_size()
	if sz[1] != g_last_w or sz[2] != g_last_h then
		g_last_w = sz[1]
		g_last_h = sz[2]
		lvgl_label_set_text(g_lbl_size, sprintf("Current size: %d x %d", sz))
	end if

	while 1 do
		sequence ev = lvgl_poll_event()
		if length(ev) = 0 then
			exit
		end if
		on_event(ev[1], ev[2], ev[3])
	end while

	if lvgl_step(16) = 0 then
		exit
	end if
	frames += 1
	if max_f > 0 and frames >= max_f then
		exit
	end if
end while

lvgl_shutdown()
