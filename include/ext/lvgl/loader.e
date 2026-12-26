--**
-- **Internal / Low-Level FFI Layer** (`namespace eulvgl_loader`).
--
-- Handles zero-config native library discovery (`<eu_root>/lib/`, `$EUDIR/lib/`,
-- `./lib/`, then OS fallback — never calls `SetDllDirectoryW`), defines portable
-- cross-architecture C types (`EU_C_HANDLE`), and binds all 132 flat C shim
-- functions exported by `libeulvgl.so` / `eulvgl.dll`.
--
-- Application code should normally `include ext/lvgl/lvgl.e` instead of calling
-- symbols in this module directly.

namespace eulvgl_loader

include std/dll.e
include std/filesys.e
include std/machine.e
include std/os.e

-- Portable exact-width opaque handle (`uintptr_t`) across all 6 target
-- architectures and Euphoria 4.1 / 4.2 `std/dll.e` versions ([EINS-011]).
ifdef BITS64 then
	public constant
		-- (64-bit) Exact pointer-width opaque handle type (`uintptr_t` -> `C_POINTER`).
		EU_C_HANDLE = C_POINTER
elsedef
	public constant
		-- (32-bit) Exact pointer-width opaque handle type (`uintptr_t` -> `C_UINT`).
		EU_C_HANDLE = C_UINT
end ifdef

function parent_dir(sequence path)
	integer n = length(path)
	while n > 0 and path[n] != '/' and path[n] != '\\' do
		n -= 1
	end while
	if n <= 1 then
		return ""
	end if
	return path[1 .. n - 1]
end function

function exe_eu_root()
	sequence cmd = command_line()
	if length(cmd) < 1 or length(cmd[1]) = 0 then
		return ""
	end if
	sequence bin_dir = parent_dir(cmd[1])
	if length(bin_dir) = 0 then
		return ""
	end if
	return parent_dir(bin_dir)
end function

function join_lib_path(sequence base, sequence lib_name)
	if length(base) = 0 then
		return lib_name
	end if
	if base[$] = '/' or base[$] = '\\' then
		return base & "lib" & SLASH & lib_name
	end if
	return base & SLASH & "lib" & SLASH & lib_name
end function

--**
-- Locate and open a shared library using the canonical zero-config Bundle search
-- order (`<eu_root>/lib/`, `$EUDIR/lib/`, `./lib/`, then OS loader fallback).
-- Never calls `SetDllDirectoryW` (thread-safe).
--
-- Parameters:
-- - `candidates`: sequence of library filenames to try (e.g. `{"libeulvgl.so", "libeulvgl.so.0"}`).
-- - `display_name`: human-readable package label (reserved for diagnostics).
--
-- Returns:
-- Non-zero `open_dll()` handle on success, or `0` if no candidate could be loaded.
sequence g_last_load_error = ""
integer  g_dlerr_inited = 0
integer  g_c_dlerror = -1

procedure init_dlerror()
	if g_dlerr_inited then
		return
	end if
	g_dlerr_inited = 1
	ifdef UNIX then
		atom dl_lib = open_dll("libc.so.6")
		if dl_lib != 0 then
			g_c_dlerror = define_c_func(dl_lib, "dlerror", {}, C_POINTER)
		end if
		if g_c_dlerror = -1 then
			dl_lib = open_dll("libdl.so.2")
			if dl_lib != 0 then
				g_c_dlerror = define_c_func(dl_lib, "dlerror", {}, C_POINTER)
			end if
		end if
	end ifdef
end procedure

function last_dl_error()
	ifdef UNIX then
		if g_c_dlerror != -1 then
			atom p = c_func(g_c_dlerror, {})
			if p != 0 then
				return peek_string(p)
			end if
		end if
	end ifdef
	return ""
end function

public function load_ext_library(sequence candidates, sequence display_name)
	sequence roots = {}
	sequence eu_root = exe_eu_root()
	object env_eudir = getenv("EUDIR")
	g_last_load_error = ""
	init_dlerror()

	if length(eu_root) > 0 then
		roots = append(roots, eu_root)
	end if
	if atom(env_eudir) = 0 and length(env_eudir) > 0 then
		roots = append(roots, env_eudir)
	end if
	roots = append(roots, ".")

	for r = 1 to length(roots) do
		for i = 1 to length(candidates) do
			sequence full_path = join_lib_path(roots[r], candidates[i])
			if file_exists(full_path) then
				atom lib = open_dll(full_path)
				if lib != 0 then
					return lib
				end if
				sequence err = last_dl_error()
				if length(err) > 0 then
					g_last_load_error = err
				else
					g_last_load_error = full_path & ": open_dll() failed"
				end if
			end if
		end for
	end for

	for i = 1 to length(candidates) do
		atom lib = open_dll(candidates[i])
		if lib != 0 then
			return lib
		end if
	end for

	return 0
end function

--**
-- Apply the `'+'` `cdecl` symbol prefix automatically on Windows 32-bit builds (`[EINS-002]`).
--
-- Parameters:
-- - `name`: bare exported C symbol name (without `'+'`).
--
-- Returns:
-- `"+" & name` on Windows 32-bit, or `name` unchanged on all other targets.
public function c_sym(sequence name)
	ifdef WINDOWS then
		ifdef BITS32 then
			return "+" & name
		end ifdef
	end ifdef
	return name
end function

--**
-- Create a portable C callback address from a Euphoria function routine ID.
-- Uses `{'+', rid}` (`cdecl`) automatically on Windows 32-bit (`[EINS-002]`).
--
-- Parameters:
-- - `rid`: Euphoria routine ID returned by `routine_id()` (must be a `function` or `type`, not a `procedure`).
--
-- Returns:
-- Callable C function pointer address suitable for `eulvgl_on_event()`.
public function make_c_callback(integer rid)
	ifdef WINDOWS then
		ifdef BITS32 then
			return call_back({'+', rid})
		end ifdef
	end ifdef
	return call_back(rid)
end function

--**
-- Cached native shared-library handle (`libeulvgl.so` / `eulvgl.dll`), populated lazily by `get_eulvgl_dll()`.
public atom eulvgl_dll = 0

--**
-- Lazily load and return the native `eu-lvgl` shared library handle, caching it
-- in `eulvgl_dll`. Aborts with a clear error message on `stderr` if not found.
--
-- Returns:
-- Non-zero `open_dll()` handle for `libeulvgl.so` or `eulvgl.dll`.
public function get_eulvgl_dll()
	if eulvgl_dll != 0 then
		return eulvgl_dll
	end if
	sequence candidates
	ifdef WINDOWS then
		candidates = {"eulvgl.dll"}
	elsedef
		candidates = {"libeulvgl.so", "libeulvgl.so.0"}
	end ifdef
	eulvgl_dll = load_ext_library(candidates, "eu-lvgl")
	if eulvgl_dll = 0 then
		puts(2, "ERROR [eu-lvgl]: could not load shared library (expected lib/libeulvgl.so or lib/eulvgl.dll).\n")
		if length(g_last_load_error) > 0 then
			puts(2, "  cause: " & g_last_load_error & "\n")
		end if
		abort(1)
	end if
	return eulvgl_dll
end function

--**
-- Bind a C function exported by `eulvgl` using portable `cdecl` naming (`c_sym()`).
-- Aborts with a diagnostic message if the symbol is missing.
--
-- Parameters:
-- - `name`: exported C function symbol name.
-- - `args`: sequence of `std/dll.e` parameter type constants.
-- - `ret`: `std/dll.e` return type constant.
--
-- Returns:
-- Integer C routine ID suitable for `c_func()`.
public function lv_bind_func(sequence name, sequence args, atom ret)
	atom lib = get_eulvgl_dll()
	integer rid = define_c_func(lib, c_sym(name), args, ret)
	if rid = -1 then
		puts(2, "ERROR [eu-lvgl]: missing exported C function '" & name & "'.\n")
		abort(1)
	end if
	return rid
end function

--**
-- Bind a C procedure (void return) exported by `eulvgl` using portable `cdecl` naming (`c_sym()`).
-- Aborts with a diagnostic message if the symbol is missing.
--
-- Parameters:
-- - `name`: exported C procedure symbol name.
-- - `args`: sequence of `std/dll.e` parameter type constants.
--
-- Returns:
-- Integer C routine ID suitable for `c_proc()`.
public function lv_bind_proc(sequence name, sequence args)
	atom lib = get_eulvgl_dll()
	integer rid = define_c_proc(lib, c_sym(name), args)
	if rid = -1 then
		puts(2, "ERROR [eu-lvgl]: missing exported C procedure '" & name & "'.\n")
		abort(1)
	end if
	return rid
end function

--**
-- Safely read a NUL-terminated C string from memory address `ptr`.
--
-- Parameters:
-- - `ptr`: C `const char*` address (`0` treated as empty string).
--
-- Returns:
-- Euphoria string sequence, or `""` when `ptr = 0`.
public function lv_c_str(atom ptr)
	if ptr = 0 then
		return ""
	end if
	return peek_string(ptr)
end function

-- ============================================================================
-- Bound C Shim Routines (matching c_src/eulvgl.h)
-- ============================================================================

public constant
	-- C binding: `const char *eulvgl_version(void)` — returns `eu-lvgl` version string.
	C_VERSION                 = lv_bind_func("eulvgl_version", {}, C_POINTER),
	-- C binding: `const char *eulvgl_lvgl_version(void)` — returns embedded LVGL version string.
	C_LVGL_VERSION            = lv_bind_func("eulvgl_lvgl_version", {}, C_POINTER),
	-- C binding: `int eulvgl_sdl_version(void)` — returns packed SDL3 version integer.
	C_SDL_VERSION             = lv_bind_func("eulvgl_sdl_version", {}, C_INT),
	-- C binding: `const char *eulvgl_last_error(void)` — returns thread-local error message.
	C_LAST_ERROR              = lv_bind_func("eulvgl_last_error", {}, C_POINTER),

	-- C binding: `int eulvgl_init(const char *title, int w, int h, int dark)` — initializes SDL3, wake event, and LVGL.
	C_INIT                    = lv_bind_func("eulvgl_init", {C_POINTER, C_INT, C_INT, C_INT}, C_INT),
	-- C binding: `int eulvgl_step(int max_wait_ms)` — pumps LVGL timers/rendering and waits for SDL events.
	C_STEP                    = lv_bind_func("eulvgl_step", {C_INT}, C_INT),
	-- C binding: `int eulvgl_wake(void)` — thread-safe wake signal guarded by atomic `g_running`.
	C_WAKE                    = lv_bind_func("eulvgl_wake", {}, C_INT),
	-- C binding: `void eulvgl_request_quit(void)` — clears `g_running` to exit the main loop cleanly.
	C_REQUEST_QUIT            = lv_bind_proc("eulvgl_request_quit", {}),
	-- C binding: `int eulvgl_is_running(void)` — returns `1` while running, `0` otherwise.
	C_IS_RUNNING              = lv_bind_func("eulvgl_is_running", {}, C_INT),
	-- C binding: `int eulvgl_window_width(void)` — returns current framebuffer width in pixels.
	C_WINDOW_WIDTH            = lv_bind_func("eulvgl_window_width", {}, C_INT),
	-- C binding: `int eulvgl_window_height(void)` — returns current framebuffer height in pixels.
	C_WINDOW_HEIGHT           = lv_bind_func("eulvgl_window_height", {}, C_INT),
	-- C binding: `uint32_t eulvgl_pixel(int x, int y)` — reads raw `XRGB8888` pixel from framebuffer.
	C_PIXEL                   = lv_bind_func("eulvgl_pixel", {C_INT, C_INT}, C_UINT),
	-- C binding: `void eulvgl_set_window_title(const char *title)` — updates window title bar text.
	C_SET_WINDOW_TITLE        = lv_bind_proc("eulvgl_set_window_title", {C_POINTER}),
	-- C binding: `void eulvgl_set_resize_mode(int mode)` — selects deferred (`0`) or realtime (`1`) resize.
	C_SET_RESIZE_MODE         = lv_bind_proc("eulvgl_set_resize_mode", {C_INT}),
	-- C binding: `int eulvgl_get_resize_mode(void)` — returns active resize mode (`0` or `1`).
	C_GET_RESIZE_MODE         = lv_bind_func("eulvgl_get_resize_mode", {}, C_INT),
	-- C binding: `void eulvgl_set_theme(int dark, uint32_t primary, uint32_t secondary)` — switches theme mode/colors.
	C_SET_THEME               = lv_bind_proc("eulvgl_set_theme", {C_INT, C_UINT, C_UINT}),
	-- C binding: `void eulvgl_theme_set_preset(int preset_id, int dark)` — loads and applies a built-in preset theme.
	C_THEME_SET_PRESET        = lv_bind_proc("eulvgl_theme_set_preset", {C_INT, C_INT}),
	-- C binding: `void eulvgl_theme_set_token(int token_id, uint32_t value)` — overrides a single theme token.
	C_THEME_SET_TOKEN         = lv_bind_proc("eulvgl_theme_set_token", {C_INT, C_UINT}),
	-- C binding: `void eulvgl_theme_apply(void)` — commits staged theme tokens and refreshes active widgets.
	C_THEME_APPLY             = lv_bind_proc("eulvgl_theme_apply", {}),
	-- C binding: `void eulvgl_shutdown(void)` — shuts down LVGL and SDL3 safely (idempotent).
	C_SHUTDOWN                = lv_bind_proc("eulvgl_shutdown", {}),

	-- C binding: `uintptr_t eulvgl_screen_active(void)` — returns active screen handle.
	C_SCREEN_ACTIVE           = lv_bind_func("eulvgl_screen_active", {}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_screen_create(void)` — creates a new detached screen object.
	C_SCREEN_CREATE           = lv_bind_func("eulvgl_screen_create", {}, EU_C_HANDLE),
	-- C binding: `void eulvgl_screen_load(uintptr_t scr)` — sets `scr` as the active screen.
	C_SCREEN_LOAD             = lv_bind_proc("eulvgl_screen_load", {EU_C_HANDLE}),
	-- C binding: `uintptr_t eulvgl_obj_create(uintptr_t parent)` — creates a base LVGL object.
	C_OBJ_CREATE              = lv_bind_func("eulvgl_obj_create", {EU_C_HANDLE}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_panel_create(uintptr_t parent)` — creates a transparent borderless panel.
	C_PANEL_CREATE            = lv_bind_func("eulvgl_panel_create", {EU_C_HANDLE}, EU_C_HANDLE),
	-- C binding: `void eulvgl_obj_delete(uintptr_t obj)` — deletes object and its descendants.
	C_OBJ_DELETE              = lv_bind_proc("eulvgl_obj_delete", {EU_C_HANDLE}),
	-- C binding: `void eulvgl_obj_clean(uintptr_t obj)` — deletes all children of `obj`.
	C_OBJ_CLEAN               = lv_bind_proc("eulvgl_obj_clean", {EU_C_HANDLE}),
	-- C binding: `void eulvgl_obj_set_enabled(uintptr_t obj, int enabled)` — toggles `LV_STATE_DISABLED`.
	C_OBJ_SET_ENABLED         = lv_bind_proc("eulvgl_obj_set_enabled", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_obj_is_enabled(uintptr_t obj)` — queries enabled state.
	C_OBJ_IS_ENABLED          = lv_bind_func("eulvgl_obj_is_enabled", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_obj_set_visible(uintptr_t obj, int visible)` — toggles hidden state.
	C_OBJ_SET_VISIBLE         = lv_bind_proc("eulvgl_obj_set_visible", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_obj_is_visible(uintptr_t obj)` — queries visible state.
	C_OBJ_IS_VISIBLE          = lv_bind_func("eulvgl_obj_is_visible", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_obj_set_checked(uintptr_t obj, int checked)` — toggles `LV_STATE_CHECKED`.
	C_OBJ_SET_CHECKED         = lv_bind_proc("eulvgl_obj_set_checked", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_obj_is_checked(uintptr_t obj)` — queries checked state.
	C_OBJ_IS_CHECKED          = lv_bind_func("eulvgl_obj_is_checked", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_obj_set_clickable(uintptr_t obj, int clickable)` — toggles clickable flag.
	C_OBJ_SET_CLICKABLE       = lv_bind_proc("eulvgl_obj_set_clickable", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_scrollable(uintptr_t obj, int scrollable)` — toggles scrollable flag.
	C_OBJ_SET_SCROLLABLE      = lv_bind_proc("eulvgl_obj_set_scrollable", {EU_C_HANDLE, C_INT}),
	-- C binding: `uint32_t eulvgl_obj_get_child_count(uintptr_t obj)` — returns direct child count.
	C_OBJ_GET_CHILD_COUNT     = lv_bind_func("eulvgl_obj_get_child_count", {EU_C_HANDLE}, C_UINT),
	-- C binding: `uintptr_t eulvgl_obj_get_child(uintptr_t obj, int index)` — returns 0-based child handle.
	C_OBJ_GET_CHILD           = lv_bind_func("eulvgl_obj_get_child", {EU_C_HANDLE, C_INT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_group_add(uintptr_t obj)` — adds object to default keyboard focus group.
	C_GROUP_ADD               = lv_bind_proc("eulvgl_group_add", {EU_C_HANDLE}),
	-- C binding: `void eulvgl_focus_next(void)` — focuses next widget in default group.
	C_FOCUS_NEXT              = lv_bind_proc("eulvgl_focus_next", {}),
	-- C binding: `void eulvgl_focus_prev(void)` — focuses previous widget in default group.
	C_FOCUS_PREV              = lv_bind_proc("eulvgl_focus_prev", {}),

	-- C binding: `uintptr_t eulvgl_label_create(uintptr_t parent, const char *text)` — creates a label widget.
	C_LABEL_CREATE            = lv_bind_func("eulvgl_label_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_label_set_text(uintptr_t label, const char *text)` — sets label UTF-8 text.
	C_LABEL_SET_TEXT          = lv_bind_proc("eulvgl_label_set_text", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `const char *eulvgl_label_get_text(uintptr_t label)` — gets label UTF-8 text.
	C_LABEL_GET_TEXT          = lv_bind_func("eulvgl_label_get_text", {EU_C_HANDLE}, C_POINTER),
	-- C binding: `void eulvgl_label_set_long_mode(uintptr_t label, int mode)` — sets wrap/scroll/dots/clip mode.
	C_LABEL_SET_LONG_MODE     = lv_bind_proc("eulvgl_label_set_long_mode", {EU_C_HANDLE, C_INT}),

	-- C binding: `uintptr_t eulvgl_button_create(uintptr_t parent, const char *text)` — creates a button widget.
	C_BUTTON_CREATE           = lv_bind_func("eulvgl_button_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_button_set_text(uintptr_t btn, const char *text)` — sets button caption text.
	C_BUTTON_SET_TEXT         = lv_bind_proc("eulvgl_button_set_text", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `const char *eulvgl_button_get_text(uintptr_t btn)` — gets button caption text.
	C_BUTTON_GET_TEXT         = lv_bind_func("eulvgl_button_get_text", {EU_C_HANDLE}, C_POINTER),

	-- C binding: `uintptr_t eulvgl_textarea_create(uintptr_t parent, const char *ph, int one_line)` — creates text input.
	C_TEXTAREA_CREATE         = lv_bind_func("eulvgl_textarea_create", {EU_C_HANDLE, C_POINTER, C_INT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_textarea_set_text(uintptr_t ta, const char *text)` — sets text area content.
	C_TEXTAREA_SET_TEXT       = lv_bind_proc("eulvgl_textarea_set_text", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `const char *eulvgl_textarea_get_text(uintptr_t ta)` — gets text area content.
	C_TEXTAREA_GET_TEXT       = lv_bind_func("eulvgl_textarea_get_text", {EU_C_HANDLE}, C_POINTER),
	-- C binding: `void eulvgl_textarea_set_placeholder(uintptr_t ta, const char *ph)` — sets placeholder text.
	C_TEXTAREA_SET_PLACEHOLDER= lv_bind_proc("eulvgl_textarea_set_placeholder", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `void eulvgl_textarea_set_password_mode(uintptr_t ta, int on)` — toggles masked password mode.
	C_TEXTAREA_SET_PASSWORD   = lv_bind_proc("eulvgl_textarea_set_password_mode", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_textarea_set_max_length(uintptr_t ta, uint32_t max_len)` — sets max character limit.
	C_TEXTAREA_SET_MAX_LENGTH = lv_bind_proc("eulvgl_textarea_set_max_length", {EU_C_HANDLE, C_UINT}),
	-- C binding: `void eulvgl_textarea_set_accepted_chars(uintptr_t ta, const char *chars)` — filters allowed chars.
	C_TEXTAREA_SET_ACCEPTED   = lv_bind_proc("eulvgl_textarea_set_accepted_chars", {EU_C_HANDLE, C_POINTER}),

	-- C binding: `uintptr_t eulvgl_code_editor_create(uintptr_t parent, const char *text)` — creates line-numbered code editor.
	C_CODE_ED_CREATE          = lv_bind_func("eulvgl_code_editor_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_code_editor_set_text(uintptr_t ed, const char *text)` — sets code editor text.
	C_CODE_ED_SET_TEXT        = lv_bind_proc("eulvgl_code_editor_set_text", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `const char *eulvgl_code_editor_get_text(uintptr_t ed)` — gets code editor text.
	C_CODE_ED_GET_TEXT        = lv_bind_func("eulvgl_code_editor_get_text", {EU_C_HANDLE}, C_POINTER),
	-- C binding: `void eulvgl_code_editor_set_readonly(uintptr_t ed, int ro)` — toggles read-only mode.
	C_CODE_ED_SET_READONLY    = lv_bind_proc("eulvgl_code_editor_set_readonly", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_code_editor_get_line_count(uintptr_t ed)` — returns total line count.
	C_CODE_ED_GET_LINES       = lv_bind_func("eulvgl_code_editor_get_line_count", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_code_editor_set_font_size(uintptr_t ed, int px)` — sets monospace font size.
	C_CODE_ED_SET_FONT_SIZE   = lv_bind_proc("eulvgl_code_editor_set_font_size", {EU_C_HANDLE, C_INT}),
	-- C binding: `uintptr_t eulvgl_code_editor_get_textarea(uintptr_t ed)` — returns internal textarea handle.
	C_CODE_ED_GET_TEXTAREA    = lv_bind_func("eulvgl_code_editor_get_textarea", {EU_C_HANDLE}, EU_C_HANDLE),

	-- C binding: `uintptr_t eulvgl_checkbox_create(uintptr_t parent, const char *text)` — creates a checkbox.
	C_CHECKBOX_CREATE         = lv_bind_func("eulvgl_checkbox_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_checkbox_set_text(uintptr_t cb, const char *text)` — sets checkbox label.
	C_CHECKBOX_SET_TEXT       = lv_bind_proc("eulvgl_checkbox_set_text", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `int eulvgl_checkbox_is_checked(uintptr_t cb)` — queries checkbox state.
	C_CHECKBOX_IS_CHECKED     = lv_bind_func("eulvgl_checkbox_is_checked", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_checkbox_set_checked(uintptr_t cb, int checked)` — sets checkbox state.
	C_CHECKBOX_SET_CHECKED    = lv_bind_proc("eulvgl_checkbox_set_checked", {EU_C_HANDLE, C_INT}),

	-- C binding: `uintptr_t eulvgl_switch_create(uintptr_t parent)` — creates a toggle switch.
	C_SWITCH_CREATE           = lv_bind_func("eulvgl_switch_create", {EU_C_HANDLE}, EU_C_HANDLE),
	-- C binding: `int eulvgl_switch_is_checked(uintptr_t sw)` — queries switch state.
	C_SWITCH_IS_CHECKED       = lv_bind_func("eulvgl_switch_is_checked", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_switch_set_checked(uintptr_t sw, int checked)` — sets switch state.
	C_SWITCH_SET_CHECKED      = lv_bind_proc("eulvgl_switch_set_checked", {EU_C_HANDLE, C_INT}),

	-- C binding: `uintptr_t eulvgl_slider_create(uintptr_t parent, int min, int max, int val)` — creates a slider.
	C_SLIDER_CREATE           = lv_bind_func("eulvgl_slider_create", {EU_C_HANDLE, C_INT, C_INT, C_INT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_slider_set_value(uintptr_t sl, int val, int anim)` — sets slider value.
	C_SLIDER_SET_VALUE        = lv_bind_proc("eulvgl_slider_set_value", {EU_C_HANDLE, C_INT, C_INT}),
	-- C binding: `int eulvgl_slider_get_value(uintptr_t sl)` — gets slider value.
	C_SLIDER_GET_VALUE        = lv_bind_func("eulvgl_slider_get_value", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_slider_set_range(uintptr_t sl, int min, int max)` — sets slider range.
	C_SLIDER_SET_RANGE        = lv_bind_proc("eulvgl_slider_set_range", {EU_C_HANDLE, C_INT, C_INT}),

	-- C binding: `uintptr_t eulvgl_bar_create(uintptr_t parent, int min, int max, int val)` — creates progress bar.
	C_BAR_CREATE              = lv_bind_func("eulvgl_bar_create", {EU_C_HANDLE, C_INT, C_INT, C_INT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_bar_set_value(uintptr_t bar, int val, int anim)` — sets bar value.
	C_BAR_SET_VALUE           = lv_bind_proc("eulvgl_bar_set_value", {EU_C_HANDLE, C_INT, C_INT}),
	-- C binding: `int eulvgl_bar_get_value(uintptr_t bar)` — gets bar value.
	C_BAR_GET_VALUE           = lv_bind_func("eulvgl_bar_get_value", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_bar_set_range(uintptr_t bar, int min, int max)` — sets bar range.
	C_BAR_SET_RANGE           = lv_bind_proc("eulvgl_bar_set_range", {EU_C_HANDLE, C_INT, C_INT}),

	-- C binding: `uintptr_t eulvgl_dropdown_create(uintptr_t parent, const char *opts)` — creates dropdown menu.
	C_DROPDOWN_CREATE         = lv_bind_func("eulvgl_dropdown_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_dropdown_set_options(uintptr_t dd, const char *opts)` — replaces dropdown options.
	C_DROPDOWN_SET_OPTIONS    = lv_bind_proc("eulvgl_dropdown_set_options", {EU_C_HANDLE, C_POINTER}),
	-- C binding: `void eulvgl_dropdown_set_selected(uintptr_t dd, uint32_t idx)` — selects 0-based option.
	C_DROPDOWN_SET_SELECTED   = lv_bind_proc("eulvgl_dropdown_set_selected", {EU_C_HANDLE, C_UINT}),
	-- C binding: `uint32_t eulvgl_dropdown_get_selected(uintptr_t dd)` — returns 0-based selected index.
	C_DROPDOWN_GET_SELECTED   = lv_bind_func("eulvgl_dropdown_get_selected", {EU_C_HANDLE}, C_UINT),
	-- C binding: `const char *eulvgl_dropdown_get_selected_text(uintptr_t dd)` — returns selected text (TLS).
	C_DROPDOWN_GET_SEL_TEXT   = lv_bind_func("eulvgl_dropdown_get_selected_text", {EU_C_HANDLE}, C_POINTER),

	-- C binding: `uintptr_t eulvgl_list_create(uintptr_t parent)` — creates scrollable flex-column list.
	C_LIST_CREATE             = lv_bind_func("eulvgl_list_create", {EU_C_HANDLE}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_list_add_text(uintptr_t list, const char *text)` — appends header label.
	C_LIST_ADD_TEXT           = lv_bind_func("eulvgl_list_add_text", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_list_add_button(uintptr_t list, const char *text)` — appends button item.
	C_LIST_ADD_BUTTON         = lv_bind_func("eulvgl_list_add_button", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `const char *eulvgl_list_get_button_text(uintptr_t list, uintptr_t btn)` — gets item text.
	C_LIST_GET_BUTTON_TEXT    = lv_bind_func("eulvgl_list_get_button_text", {EU_C_HANDLE, EU_C_HANDLE}, C_POINTER),

	-- C binding: `uintptr_t eulvgl_table_create(uintptr_t parent, uint32_t r, uint32_t c)` — creates table.
	C_TABLE_CREATE            = lv_bind_func("eulvgl_table_create", {EU_C_HANDLE, C_UINT, C_UINT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_table_set_size(uintptr_t tbl, uint32_t r, uint32_t c)` — resizes table dimensions.
	C_TABLE_SET_SIZE          = lv_bind_proc("eulvgl_table_set_size", {EU_C_HANDLE, C_UINT, C_UINT}),
	-- C binding: `void eulvgl_table_set_cell(uintptr_t tbl, uint32_t r, uint32_t c, const char *txt)` — sets cell text.
	C_TABLE_SET_CELL          = lv_bind_proc("eulvgl_table_set_cell", {EU_C_HANDLE, C_UINT, C_UINT, C_POINTER}),
	-- C binding: `const char *eulvgl_table_get_cell(uintptr_t tbl, uint32_t r, uint32_t c)` — gets cell text.
	C_TABLE_GET_CELL          = lv_bind_func("eulvgl_table_get_cell", {EU_C_HANDLE, C_UINT, C_UINT}, C_POINTER),
	-- C binding: `void eulvgl_table_set_col_width(uintptr_t tbl, uint32_t col, int w)` — sets column width (px).
	C_TABLE_SET_COL_WIDTH     = lv_bind_proc("eulvgl_table_set_col_width", {EU_C_HANDLE, C_UINT, C_INT}),

	-- C binding: `uintptr_t eulvgl_chart_create(uintptr_t parent, int type, uint32_t pts)` — creates chart widget.
	C_CHART_CREATE            = lv_bind_func("eulvgl_chart_create", {EU_C_HANDLE, C_INT, C_UINT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_chart_set_range(uintptr_t chart, int min, int max)` — sets Y-axis range.
	C_CHART_SET_RANGE         = lv_bind_proc("eulvgl_chart_set_range", {EU_C_HANDLE, C_INT, C_INT}),
	-- C binding: `uintptr_t eulvgl_chart_add_series(uintptr_t chart, uint32_t rgb)` — adds colored data series.
	C_CHART_ADD_SERIES        = lv_bind_func("eulvgl_chart_add_series", {EU_C_HANDLE, C_UINT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_chart_set_next_value(uintptr_t chart, uintptr_t ser, int v)` — pushes data point.
	C_CHART_SET_NEXT_VALUE    = lv_bind_proc("eulvgl_chart_set_next_value", {EU_C_HANDLE, EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_chart_refresh(uintptr_t chart)` — redraws chart after updates.
	C_CHART_REFRESH           = lv_bind_proc("eulvgl_chart_refresh", {EU_C_HANDLE}),

	-- C binding: `uintptr_t eulvgl_tabview_create(uintptr_t parent)` — creates tabbed view container.
	C_TABVIEW_CREATE          = lv_bind_func("eulvgl_tabview_create", {EU_C_HANDLE}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_tabview_add_tab(uintptr_t tv, const char *name)` — adds named tab page.
	C_TABVIEW_ADD_TAB         = lv_bind_func("eulvgl_tabview_add_tab", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_tabview_set_active(uintptr_t tv, uint32_t idx, int anim)` — selects 0-based tab.
	C_TABVIEW_SET_ACTIVE      = lv_bind_proc("eulvgl_tabview_set_active", {EU_C_HANDLE, C_UINT, C_INT}),
	-- C binding: `uint32_t eulvgl_tabview_get_active(uintptr_t tv)` — returns 0-based active tab index.
	C_TABVIEW_GET_ACTIVE      = lv_bind_func("eulvgl_tabview_get_active", {EU_C_HANDLE}, C_UINT),

	-- C binding: `uintptr_t eulvgl_msgbox_create(const char *t, const char *b, int close)` — creates modal dialog.
	C_MSGBOX_CREATE           = lv_bind_func("eulvgl_msgbox_create", {C_POINTER, C_POINTER, C_INT}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_msgbox_add_button(uintptr_t mb, const char *text)` — adds footer button.
	C_MSGBOX_ADD_BUTTON       = lv_bind_func("eulvgl_msgbox_add_button", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	-- C binding: `void eulvgl_msgbox_close(uintptr_t mb)` — closes and frees modal dialog.
	C_MSGBOX_CLOSE            = lv_bind_proc("eulvgl_msgbox_close", {EU_C_HANDLE}),

	-- C binding: `uintptr_t eulvgl_spinner_create(uintptr_t parent, uint32_t ms, uint32_t deg)` — creates spinner.
	C_SPINNER_CREATE          = lv_bind_func("eulvgl_spinner_create", {EU_C_HANDLE, C_UINT, C_UINT}, EU_C_HANDLE),
	-- C binding: `uintptr_t eulvgl_arc_create(uintptr_t parent, int min, int max, int val)` — creates arc widget.
	C_ARC_CREATE              = lv_bind_func("eulvgl_arc_create", {EU_C_HANDLE, C_INT, C_INT, C_INT}, EU_C_HANDLE),
	-- C binding: `void eulvgl_arc_set_value(uintptr_t arc, int val)` — sets arc value.
	C_ARC_SET_VALUE           = lv_bind_proc("eulvgl_arc_set_value", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_arc_get_value(uintptr_t arc)` — gets arc value.
	C_ARC_GET_VALUE           = lv_bind_func("eulvgl_arc_get_value", {EU_C_HANDLE}, C_INT),

	-- C binding: `int eulvgl_size_percent(int pct)` — converts percentage to LVGL coord sentinel.
	C_SIZE_PERCENT            = lv_bind_func("eulvgl_size_percent", {C_INT}, C_INT),
	-- C binding: `int eulvgl_size_content(void)` — returns `LV_SIZE_CONTENT` sentinel.
	C_SIZE_CONTENT            = lv_bind_func("eulvgl_size_content", {}, C_INT),
	-- C binding: `int eulvgl_grid_fr(int weight)` — converts flex ratio to `LV_GRID_FR(weight)`.
	C_GRID_FR                 = lv_bind_func("eulvgl_grid_fr", {C_INT}, C_INT),
	-- C binding: `int eulvgl_grid_content(void)` — returns `LV_GRID_CONTENT` sentinel.
	C_GRID_CONTENT            = lv_bind_func("eulvgl_grid_content", {}, C_INT),
	-- C binding: `void eulvgl_obj_set_size(uintptr_t obj, int w, int h)` — sets object width and height.
	C_OBJ_SET_SIZE            = lv_bind_proc("eulvgl_obj_set_size", {EU_C_HANDLE, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_set_width(uintptr_t obj, int w)` — sets object width.
	C_OBJ_SET_WIDTH           = lv_bind_proc("eulvgl_obj_set_width", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_height(uintptr_t obj, int h)` — sets object height.
	C_OBJ_SET_HEIGHT          = lv_bind_proc("eulvgl_obj_set_height", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_obj_get_width(uintptr_t obj)` — returns computed width in pixels.
	C_OBJ_GET_WIDTH           = lv_bind_func("eulvgl_obj_get_width", {EU_C_HANDLE}, C_INT),
	-- C binding: `int eulvgl_obj_get_height(uintptr_t obj)` — returns computed height in pixels.
	C_OBJ_GET_HEIGHT          = lv_bind_func("eulvgl_obj_get_height", {EU_C_HANDLE}, C_INT),
	-- C binding: `int eulvgl_obj_get_x(uintptr_t obj)` — returns relative X offset in pixels.
	C_OBJ_GET_X               = lv_bind_func("eulvgl_obj_get_x", {EU_C_HANDLE}, C_INT),
	-- C binding: `int eulvgl_obj_get_y(uintptr_t obj)` — returns relative Y offset in pixels.
	C_OBJ_GET_Y               = lv_bind_func("eulvgl_obj_get_y", {EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_obj_set_pos(uintptr_t obj, int x, int y)` — sets relative position (px).
	C_OBJ_SET_POS             = lv_bind_proc("eulvgl_obj_set_pos", {EU_C_HANDLE, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_center(uintptr_t obj)` — centers object inside parent.
	C_OBJ_CENTER              = lv_bind_proc("eulvgl_obj_center", {EU_C_HANDLE}),
	-- C binding: `void eulvgl_obj_align(uintptr_t obj, int align, int xo, int yo)` — aligns object in parent.
	C_OBJ_ALIGN               = lv_bind_proc("eulvgl_obj_align", {EU_C_HANDLE, C_INT, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_set_flex_flow(uintptr_t obj, int flow)` — sets Flexbox direction/wrap.
	C_OBJ_SET_FLEX_FLOW       = lv_bind_proc("eulvgl_obj_set_flex_flow", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_flex_align(uintptr_t obj, int m, int c, int t)` — sets Flexbox alignment.
	C_OBJ_SET_FLEX_ALIGN      = lv_bind_proc("eulvgl_obj_set_flex_align", {EU_C_HANDLE, C_INT, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_set_flex_grow(uintptr_t obj, int grow)` — sets Flexbox grow factor.
	C_OBJ_SET_FLEX_GROW       = lv_bind_proc("eulvgl_obj_set_flex_grow", {EU_C_HANDLE, C_INT}),
	-- C binding: `int eulvgl_obj_set_grid(uintptr_t obj, const int32_t *c, int nc, const int32_t *r, int nr)` — sets Grid tracks.
	C_OBJ_SET_GRID            = lv_bind_func("eulvgl_obj_set_grid", {EU_C_HANDLE, C_POINTER, C_INT, C_POINTER, C_INT}, C_INT),
	-- C binding: `void eulvgl_obj_set_grid_cell(...)` — places child inside a Grid cell.
	C_OBJ_SET_GRID_CELL       = lv_bind_proc("eulvgl_obj_set_grid_cell", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_INT, C_INT, C_INT}),

	-- C binding: `void eulvgl_obj_set_pad_all(uintptr_t obj, int pad)` — sets uniform inner padding.
	C_OBJ_SET_PAD_ALL         = lv_bind_proc("eulvgl_obj_set_pad_all", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_pad(uintptr_t obj, int t, int r, int b, int l)` — sets per-side padding.
	C_OBJ_SET_PAD             = lv_bind_proc("eulvgl_obj_set_pad", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_set_pad_gap(uintptr_t obj, int rg, int cg)` — sets Flexbox/Grid gaps.
	C_OBJ_SET_PAD_GAP         = lv_bind_proc("eulvgl_obj_set_pad_gap", {EU_C_HANDLE, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_set_margin_all(uintptr_t obj, int m)` — sets uniform outer margin.
	C_OBJ_SET_MARGIN_ALL      = lv_bind_proc("eulvgl_obj_set_margin_all", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_margin(uintptr_t obj, int t, int r, int b, int l)` — sets per-side margin.
	C_OBJ_SET_MARGIN          = lv_bind_proc("eulvgl_obj_set_margin", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_INT}),
	-- C binding: `void eulvgl_obj_set_bg_color(uintptr_t obj, uint32_t rgb, int opa)` — sets background color/opacity.
	C_OBJ_SET_BG_COLOR        = lv_bind_proc("eulvgl_obj_set_bg_color", {EU_C_HANDLE, C_UINT, C_INT}),
	-- C binding: `void eulvgl_obj_set_text_color(uintptr_t obj, uint32_t rgb)` — sets text color.
	C_OBJ_SET_TEXT_COLOR      = lv_bind_proc("eulvgl_obj_set_text_color", {EU_C_HANDLE, C_UINT}),
	-- C binding: `void eulvgl_obj_set_border(uintptr_t obj, int w, uint32_t rgb, int opa)` — sets border style.
	C_OBJ_SET_BORDER          = lv_bind_proc("eulvgl_obj_set_border", {EU_C_HANDLE, C_INT, C_UINT, C_INT}),
	-- C binding: `void eulvgl_obj_set_radius(uintptr_t obj, int r)` — sets corner radius (px).
	C_OBJ_SET_RADIUS          = lv_bind_proc("eulvgl_obj_set_radius", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_opa(uintptr_t obj, int opa)` — sets overall widget opacity.
	C_OBJ_SET_OPA             = lv_bind_proc("eulvgl_obj_set_opa", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_font_size(uintptr_t obj, int px)` — sets Montserrat font size (12–24 px).
	C_OBJ_SET_FONT_SIZE       = lv_bind_proc("eulvgl_obj_set_font_size", {EU_C_HANDLE, C_INT}),
	-- C binding: `void eulvgl_obj_set_shadow(...)` — sets drop shadow parameters.
	C_OBJ_SET_SHADOW          = lv_bind_proc("eulvgl_obj_set_shadow", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_UINT, C_INT}),

	-- C binding: `int eulvgl_on_event(uintptr_t obj, int code, cb, uintptr_t ud)` — attaches raw C callback.
	C_ON_EVENT                = lv_bind_func("eulvgl_on_event", {EU_C_HANDLE, C_INT, C_POINTER, EU_C_HANDLE}, C_INT),
	-- C binding: `void eulvgl_off_event(int reg_id)` — removes event registration by ID.
	C_OFF_EVENT               = lv_bind_proc("eulvgl_off_event", {C_INT}),
	-- C binding: `int eulvgl_bind_event(uintptr_t obj, int code, uintptr_t tag)` — binds widget to event queue.
	C_BIND_EVENT              = lv_bind_func("eulvgl_bind_event", {EU_C_HANDLE, C_INT, EU_C_HANDLE}, C_INT),
	-- C binding: `int eulvgl_poll_event(void)` — pops next queued event (`1` if available, `0` if empty).
	C_POLL_EVENT              = lv_bind_func("eulvgl_poll_event", {}, C_INT),
	-- C binding: `uintptr_t eulvgl_event_obj(void)` — returns widget handle of last polled event.
	C_EVENT_OBJ               = lv_bind_func("eulvgl_event_obj", {}, EU_C_HANDLE),
	-- C binding: `int eulvgl_event_code(void)` — returns event code of last polled event.
	C_EVENT_CODE              = lv_bind_func("eulvgl_event_code", {}, C_INT),
	-- C binding: `uintptr_t eulvgl_event_tag(void)` — returns user tag of last polled event.
	C_EVENT_TAG               = lv_bind_func("eulvgl_event_tag", {}, EU_C_HANDLE)
