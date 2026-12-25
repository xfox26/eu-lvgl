-- Demo 05: Dynamic Built-in Themes & External `.theme` Files
-- Shows how to switch between built-in OS-inspired presets (`auto`, `fluent`,
-- `adwaita`, `nord`, `dracula`, `default`), toggle light/dark mode, and load
-- customizable plain-text `.theme` files at runtime without recompiling!
--
-- Run: eui demo/ext/lvgl/05_themes_and_external_file.ex
-- Headless CI: SDL_VIDEODRIVER=dummy EULVGL_DEMO_FRAMES=8 eui demo/ext/lvgl/05_themes_and_external_file.ex

include std/get.e
include std/filesys.e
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

constant PRESETS = {"auto", "fluent", "adwaita", "nord", "dracula", "default"}
integer g_lbl_active = 0
integer g_dd_preset = 0
integer g_sw_dark = 0

procedure apply_selected_preset(integer id)
	sequence preset = PRESETS[ui_get_value(g_dd_preset)]
	sequence mode = "light"
	if ui_is_checked(g_sw_dark) then
		mode = "dark"
	end if
	ui_set_theme(preset, mode)
	ui_set_text(g_lbl_active, sprintf("Active theme: %s (%s)", {preset, mode}))
end procedure

procedure load_external_helper(sequence rel_path)
	integer ok = ui_load_theme(rel_path)
	if not ok then
		-- Fallback when launched from outside demo/ext/lvgl/ (e.g. repo root / CI).
		sequence cmds = command_line()
		if length(cmds) >= 2 then
			sequence script_dir = dirname(cmds[2])
			if length(script_dir) > 0 then
				ok = ui_load_theme(script_dir & SLASH & rel_path)
			end if
		end if
	end if
	if ok then
		ui_set_text(g_lbl_active, "Loaded external file: " & rel_path)
	else
		ui_set_text(g_lbl_active, "ERROR: could not open " & rel_path)
	end if
end procedure

procedure on_load_amber(integer id)
	load_external_helper("themes/cyber_amber.theme")
end procedure

procedure on_load_mint(integer id)
	load_external_helper("themes/forest_mint.theme")
end procedure

procedure on_load_fluent_light(integer id)
	load_external_helper("themes/fluent_light.theme")
end procedure

integer win = ui_window("eu-lvgl Theme Switcher", 720, 460)
-- Pick OS-matched theme automatically (Fluent on Windows, Adwaita on Linux).
ui_set_theme("auto", "dark")

integer card = ui_card(win)
ui_title(card, "Dynamic Themes & External .theme Files")
g_lbl_active = ui_label(card, "Active theme: auto (dark)")

-- Built-in presets selector
integer row_preset = ui_hbox(card, 10)
{} = ui_label(row_preset, "Built-in preset:")
g_dd_preset = ui_dropdown(row_preset, PRESETS, 1, routine_id("apply_selected_preset"))
{} = ui_label(row_preset, "Dark:")
g_sw_dark = ui_switch(row_preset, 1, routine_id("apply_selected_preset"))

-- External `.theme` file buttons (edit files in demo/ext/lvgl/themes/ and click to reload!)
integer card_ext = ui_card(win)
{} = ui_label(card_ext, "Load external .theme file from disk (hot-reloadable):")
integer row_ext = ui_hbox(card_ext, 8)
{} = ui_button(row_ext, "Cyber Amber", routine_id("on_load_amber"))
{} = ui_button(row_ext, "Forest Mint", routine_id("on_load_mint"))
{} = ui_button(row_ext, "Fluent Light", routine_id("on_load_fluent_light"))

-- Sample controls showing live theme updates (hover, pressed, focus, checked)
integer card_preview = ui_card(win)
{} = ui_label(card_preview, "Live Widget Preview:")
{} = ui_input(card_preview, "Focus me to inspect focus ring...")
{} = ui_checkbox(card_preview, "Sample checkbox", 1)
{} = ui_slider(card_preview, 0, 100, 62)
{} = ui_progress(card_preview, 75, 100)

-- When running headless in CI, also exercise external file loading once.
if demo_max_frames() > 0 then
	on_load_amber(0)
	on_load_mint(0)
	on_load_fluent_light(0)
end if

ui_run(0, -1, demo_max_frames())
