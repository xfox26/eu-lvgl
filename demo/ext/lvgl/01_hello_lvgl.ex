-- Demo 01: Minimal declarative GUI app using Layer 1 (ui_*) API.
-- Run: eui demo/ext/lvgl/01_hello_lvgl.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=5 eui demo/ext/lvgl/01_hello_lvgl.ex

include std/get.e
include ext/lvgl/lvgl.e

integer lbl_status
integer clicks = 0

procedure on_btn_click(integer id)
	clicks += 1
	ui_set_text(lbl_status, sprintf("Button clicked %d time(s)!", {clicks}))
end procedure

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

integer win = ui_window("Hello eu-lvgl", 480, 280)
integer card = ui_card(win)
ui_title(card, "Threaded Euphoria GUI")
lbl_status = ui_label(card, "Ready. Built on LVGL 9.x + slim SDL3.")
{} = ui_button(card, "Click me", routine_id("on_btn_click"))
ui_run(0, -1, demo_max_frames())
