--**
-- **Low-Level FFI Loader & Raw Bindings** (`namespace eulvgl_loader`).
--
-- Handles zero-config native library discovery (`<eu_root>/lib/`, `$EUDIR/lib/`,
-- `./lib/`, then OS fallback — never calls `SetDllDirectoryW`), defines portable
-- cross-architecture C types (`EU_C_HANDLE`), and binds all 131 flat C shim
-- functions exported by `libeulvgl.so` / `eulvgl.dll`.
--
-- Application code should normally `include ext/lvgl/lvgl.e` (or `ui.e`)
-- instead of calling symbols in this module directly.

namespace eulvgl_loader

include std/dll.e
include std/filesys.e
include std/machine.e
include std/os.e

-- Portable exact-width opaque handle (`uintptr_t`) across all 6 target
-- architectures and Euphoria 4.1 / 4.2 `std/dll.e` versions ([EINS-011]).
ifdef BITS64 then
	public constant
		-- Pointer-width opaque handle type (`uintptr_t`, 64-bit on `BITS64`).
		EU_C_HANDLE = C_POINTER
elsedef
	public constant
		-- Pointer-width opaque handle type (`uintptr_t`, 32-bit on `BITS32`).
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
-- Never calls `SetDllDirectoryW`.
--
-- Parameters:
-- - `candidates`: sequence of library filenames to try.
-- - `display_name`: human-readable package label (reserved for diagnostics).
--
-- Returns:
-- Non-zero `open_dll()` handle on success, or `0` if not found.
public function load_ext_library(sequence candidates, sequence display_name)
	sequence roots = {}
	sequence eu_root = exe_eu_root()
	object env_eudir = getenv("EUDIR")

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
-- - `name`: bare exported C symbol name.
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
-- Create a portable C callback address from a Euphoria routine ID.
-- Uses `{'+', rid}` (`cdecl`) automatically on Windows 32-bit (`[EINS-002]`).
--
-- Parameters:
-- - `rid`: Euphoria routine ID returned by `routine_id()`.
--
-- Returns:
-- Callable C function pointer address.
public function make_c_callback(integer rid)
	ifdef WINDOWS then
		ifdef BITS32 then
			return call_back({'+', rid})
		end ifdef
	end ifdef
	return call_back(rid)
end function

--**
-- Cached native library handle (`libeulvgl.so` / `eulvgl.dll`).
public atom eulvgl_dll = 0

--**
-- Lazily load and return the native `eu-lvgl` shared library handle.
-- Aborts with a clear message on `stderr` if the library cannot be found.
--
-- Returns:
-- Non-zero `open_dll()` handle.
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
		abort(1)
	end if
	return eulvgl_dll
end function

--**
-- Bind a C function exported by `eulvgl` using portable `cdecl` naming.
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
-- Bind a C procedure (void return) exported by `eulvgl` using portable `cdecl` naming.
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
-- Safely convert a C `const char*` address into a Euphoria string (`""` for NULL).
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
	-- Version & Diagnostics
	C_VERSION                 = lv_bind_func("eulvgl_version", {}, C_POINTER),
	C_LVGL_VERSION            = lv_bind_func("eulvgl_lvgl_version", {}, C_POINTER),
	C_SDL_VERSION             = lv_bind_func("eulvgl_sdl_version", {}, C_INT),
	C_LAST_ERROR              = lv_bind_func("eulvgl_last_error", {}, C_POINTER),

	-- Lifecycle
	C_INIT                    = lv_bind_func("eulvgl_init", {C_POINTER, C_INT, C_INT, C_INT}, C_INT),
	C_STEP                    = lv_bind_func("eulvgl_step", {C_INT}, C_INT),
	C_WAKE                    = lv_bind_func("eulvgl_wake", {}, C_INT),
	C_REQUEST_QUIT            = lv_bind_proc("eulvgl_request_quit", {}),
	C_IS_RUNNING              = lv_bind_func("eulvgl_is_running", {}, C_INT),
	C_WINDOW_WIDTH            = lv_bind_func("eulvgl_window_width", {}, C_INT),
	C_WINDOW_HEIGHT           = lv_bind_func("eulvgl_window_height", {}, C_INT),
	C_SET_WINDOW_TITLE        = lv_bind_proc("eulvgl_set_window_title", {C_POINTER}),
	C_SET_THEME               = lv_bind_proc("eulvgl_set_theme", {C_INT, C_UINT, C_UINT}),
	C_SHUTDOWN                = lv_bind_proc("eulvgl_shutdown", {}),

	-- Screens, Containers & Generic Object Ops
	C_SCREEN_ACTIVE           = lv_bind_func("eulvgl_screen_active", {}, EU_C_HANDLE),
	C_SCREEN_CREATE           = lv_bind_func("eulvgl_screen_create", {}, EU_C_HANDLE),
	C_SCREEN_LOAD             = lv_bind_proc("eulvgl_screen_load", {EU_C_HANDLE}),
	C_OBJ_CREATE              = lv_bind_func("eulvgl_obj_create", {EU_C_HANDLE}, EU_C_HANDLE),
	C_PANEL_CREATE            = lv_bind_func("eulvgl_panel_create", {EU_C_HANDLE}, EU_C_HANDLE),
	C_OBJ_DELETE              = lv_bind_proc("eulvgl_obj_delete", {EU_C_HANDLE}),
	C_OBJ_CLEAN               = lv_bind_proc("eulvgl_obj_clean", {EU_C_HANDLE}),
	C_OBJ_SET_ENABLED         = lv_bind_proc("eulvgl_obj_set_enabled", {EU_C_HANDLE, C_INT}),
	C_OBJ_IS_ENABLED          = lv_bind_func("eulvgl_obj_is_enabled", {EU_C_HANDLE}, C_INT),
	C_OBJ_SET_VISIBLE         = lv_bind_proc("eulvgl_obj_set_visible", {EU_C_HANDLE, C_INT}),
	C_OBJ_IS_VISIBLE          = lv_bind_func("eulvgl_obj_is_visible", {EU_C_HANDLE}, C_INT),
	C_OBJ_SET_CHECKED         = lv_bind_proc("eulvgl_obj_set_checked", {EU_C_HANDLE, C_INT}),
	C_OBJ_IS_CHECKED          = lv_bind_func("eulvgl_obj_is_checked", {EU_C_HANDLE}, C_INT),
	C_OBJ_SET_CLICKABLE       = lv_bind_proc("eulvgl_obj_set_clickable", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_SCROLLABLE      = lv_bind_proc("eulvgl_obj_set_scrollable", {EU_C_HANDLE, C_INT}),
	C_OBJ_GET_CHILD_COUNT     = lv_bind_func("eulvgl_obj_get_child_count", {EU_C_HANDLE}, C_UINT),
	C_OBJ_GET_CHILD           = lv_bind_func("eulvgl_obj_get_child", {EU_C_HANDLE, C_INT}, EU_C_HANDLE),
	C_GROUP_ADD               = lv_bind_proc("eulvgl_group_add", {EU_C_HANDLE}),
	C_FOCUS_NEXT              = lv_bind_proc("eulvgl_focus_next", {}),
	C_FOCUS_PREV              = lv_bind_proc("eulvgl_focus_prev", {}),

	-- Label
	C_LABEL_CREATE            = lv_bind_func("eulvgl_label_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_LABEL_SET_TEXT          = lv_bind_proc("eulvgl_label_set_text", {EU_C_HANDLE, C_POINTER}),
	C_LABEL_GET_TEXT          = lv_bind_func("eulvgl_label_get_text", {EU_C_HANDLE}, C_POINTER),
	C_LABEL_SET_LONG_MODE     = lv_bind_proc("eulvgl_label_set_long_mode", {EU_C_HANDLE, C_INT}),

	-- Button
	C_BUTTON_CREATE           = lv_bind_func("eulvgl_button_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_BUTTON_SET_TEXT         = lv_bind_proc("eulvgl_button_set_text", {EU_C_HANDLE, C_POINTER}),
	C_BUTTON_GET_TEXT         = lv_bind_func("eulvgl_button_get_text", {EU_C_HANDLE}, C_POINTER),

	-- TextArea
	C_TEXTAREA_CREATE         = lv_bind_func("eulvgl_textarea_create", {EU_C_HANDLE, C_POINTER, C_INT}, EU_C_HANDLE),
	C_TEXTAREA_SET_TEXT       = lv_bind_proc("eulvgl_textarea_set_text", {EU_C_HANDLE, C_POINTER}),
	C_TEXTAREA_GET_TEXT       = lv_bind_func("eulvgl_textarea_get_text", {EU_C_HANDLE}, C_POINTER),
	C_TEXTAREA_SET_PLACEHOLDER= lv_bind_proc("eulvgl_textarea_set_placeholder", {EU_C_HANDLE, C_POINTER}),
	C_TEXTAREA_SET_PASSWORD   = lv_bind_proc("eulvgl_textarea_set_password_mode", {EU_C_HANDLE, C_INT}),
	C_TEXTAREA_SET_MAX_LENGTH = lv_bind_proc("eulvgl_textarea_set_max_length", {EU_C_HANDLE, C_UINT}),
	C_TEXTAREA_SET_ACCEPTED   = lv_bind_proc("eulvgl_textarea_set_accepted_chars", {EU_C_HANDLE, C_POINTER}),

	-- Checkbox
	C_CHECKBOX_CREATE         = lv_bind_func("eulvgl_checkbox_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_CHECKBOX_SET_TEXT       = lv_bind_proc("eulvgl_checkbox_set_text", {EU_C_HANDLE, C_POINTER}),
	C_CHECKBOX_IS_CHECKED     = lv_bind_func("eulvgl_checkbox_is_checked", {EU_C_HANDLE}, C_INT),
	C_CHECKBOX_SET_CHECKED    = lv_bind_proc("eulvgl_checkbox_set_checked", {EU_C_HANDLE, C_INT}),

	-- Switch
	C_SWITCH_CREATE           = lv_bind_func("eulvgl_switch_create", {EU_C_HANDLE}, EU_C_HANDLE),
	C_SWITCH_IS_CHECKED       = lv_bind_func("eulvgl_switch_is_checked", {EU_C_HANDLE}, C_INT),
	C_SWITCH_SET_CHECKED      = lv_bind_proc("eulvgl_switch_set_checked", {EU_C_HANDLE, C_INT}),

	-- Slider
	C_SLIDER_CREATE           = lv_bind_func("eulvgl_slider_create", {EU_C_HANDLE, C_INT, C_INT, C_INT}, EU_C_HANDLE),
	C_SLIDER_SET_VALUE        = lv_bind_proc("eulvgl_slider_set_value", {EU_C_HANDLE, C_INT, C_INT}),
	C_SLIDER_GET_VALUE        = lv_bind_func("eulvgl_slider_get_value", {EU_C_HANDLE}, C_INT),
	C_SLIDER_SET_RANGE        = lv_bind_proc("eulvgl_slider_set_range", {EU_C_HANDLE, C_INT, C_INT}),

	-- Bar
	C_BAR_CREATE              = lv_bind_func("eulvgl_bar_create", {EU_C_HANDLE, C_INT, C_INT, C_INT}, EU_C_HANDLE),
	C_BAR_SET_VALUE           = lv_bind_proc("eulvgl_bar_set_value", {EU_C_HANDLE, C_INT, C_INT}),
	C_BAR_GET_VALUE           = lv_bind_func("eulvgl_bar_get_value", {EU_C_HANDLE}, C_INT),
	C_BAR_SET_RANGE           = lv_bind_proc("eulvgl_bar_set_range", {EU_C_HANDLE, C_INT, C_INT}),

	-- Dropdown
	C_DROPDOWN_CREATE         = lv_bind_func("eulvgl_dropdown_create", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_DROPDOWN_SET_OPTIONS    = lv_bind_proc("eulvgl_dropdown_set_options", {EU_C_HANDLE, C_POINTER}),
	C_DROPDOWN_SET_SELECTED   = lv_bind_proc("eulvgl_dropdown_set_selected", {EU_C_HANDLE, C_UINT}),
	C_DROPDOWN_GET_SELECTED   = lv_bind_func("eulvgl_dropdown_get_selected", {EU_C_HANDLE}, C_UINT),
	C_DROPDOWN_GET_SEL_TEXT   = lv_bind_func("eulvgl_dropdown_get_selected_text", {EU_C_HANDLE}, C_POINTER),

	-- List
	C_LIST_CREATE             = lv_bind_func("eulvgl_list_create", {EU_C_HANDLE}, EU_C_HANDLE),
	C_LIST_ADD_TEXT           = lv_bind_func("eulvgl_list_add_text", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_LIST_ADD_BUTTON         = lv_bind_func("eulvgl_list_add_button", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_LIST_GET_BUTTON_TEXT    = lv_bind_func("eulvgl_list_get_button_text", {EU_C_HANDLE, EU_C_HANDLE}, C_POINTER),

	-- Table
	C_TABLE_CREATE            = lv_bind_func("eulvgl_table_create", {EU_C_HANDLE, C_UINT, C_UINT}, EU_C_HANDLE),
	C_TABLE_SET_SIZE          = lv_bind_proc("eulvgl_table_set_size", {EU_C_HANDLE, C_UINT, C_UINT}),
	C_TABLE_SET_CELL          = lv_bind_proc("eulvgl_table_set_cell", {EU_C_HANDLE, C_UINT, C_UINT, C_POINTER}),
	C_TABLE_GET_CELL          = lv_bind_func("eulvgl_table_get_cell", {EU_C_HANDLE, C_UINT, C_UINT}, C_POINTER),
	C_TABLE_SET_COL_WIDTH     = lv_bind_proc("eulvgl_table_set_col_width", {EU_C_HANDLE, C_UINT, C_INT}),

	-- Chart
	C_CHART_CREATE            = lv_bind_func("eulvgl_chart_create", {EU_C_HANDLE, C_INT, C_UINT}, EU_C_HANDLE),
	C_CHART_SET_RANGE         = lv_bind_proc("eulvgl_chart_set_range", {EU_C_HANDLE, C_INT, C_INT}),
	C_CHART_ADD_SERIES        = lv_bind_func("eulvgl_chart_add_series", {EU_C_HANDLE, C_UINT}, EU_C_HANDLE),
	C_CHART_SET_NEXT_VALUE    = lv_bind_proc("eulvgl_chart_set_next_value", {EU_C_HANDLE, EU_C_HANDLE, C_INT}),
	C_CHART_REFRESH           = lv_bind_proc("eulvgl_chart_refresh", {EU_C_HANDLE}),

	-- TabView
	C_TABVIEW_CREATE          = lv_bind_func("eulvgl_tabview_create", {EU_C_HANDLE}, EU_C_HANDLE),
	C_TABVIEW_ADD_TAB         = lv_bind_func("eulvgl_tabview_add_tab", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_TABVIEW_SET_ACTIVE      = lv_bind_proc("eulvgl_tabview_set_active", {EU_C_HANDLE, C_UINT, C_INT}),
	C_TABVIEW_GET_ACTIVE      = lv_bind_func("eulvgl_tabview_get_active", {EU_C_HANDLE}, C_UINT),

	-- MsgBox
	C_MSGBOX_CREATE           = lv_bind_func("eulvgl_msgbox_create", {C_POINTER, C_POINTER, C_INT}, EU_C_HANDLE),
	C_MSGBOX_ADD_BUTTON       = lv_bind_func("eulvgl_msgbox_add_button", {EU_C_HANDLE, C_POINTER}, EU_C_HANDLE),
	C_MSGBOX_CLOSE            = lv_bind_proc("eulvgl_msgbox_close", {EU_C_HANDLE}),

	-- Spinner & Arc
	C_SPINNER_CREATE          = lv_bind_func("eulvgl_spinner_create", {EU_C_HANDLE, C_UINT, C_UINT}, EU_C_HANDLE),
	C_ARC_CREATE              = lv_bind_func("eulvgl_arc_create", {EU_C_HANDLE, C_INT, C_INT, C_INT}, EU_C_HANDLE),
	C_ARC_SET_VALUE           = lv_bind_proc("eulvgl_arc_set_value", {EU_C_HANDLE, C_INT}),
	C_ARC_GET_VALUE           = lv_bind_func("eulvgl_arc_get_value", {EU_C_HANDLE}, C_INT),

	-- Geometry, Flexbox & Grid
	C_SIZE_PERCENT            = lv_bind_func("eulvgl_size_percent", {C_INT}, C_INT),
	C_SIZE_CONTENT            = lv_bind_func("eulvgl_size_content", {}, C_INT),
	C_GRID_FR                 = lv_bind_func("eulvgl_grid_fr", {C_INT}, C_INT),
	C_GRID_CONTENT            = lv_bind_func("eulvgl_grid_content", {}, C_INT),
	C_OBJ_SET_SIZE            = lv_bind_proc("eulvgl_obj_set_size", {EU_C_HANDLE, C_INT, C_INT}),
	C_OBJ_SET_WIDTH           = lv_bind_proc("eulvgl_obj_set_width", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_HEIGHT          = lv_bind_proc("eulvgl_obj_set_height", {EU_C_HANDLE, C_INT}),
	C_OBJ_GET_WIDTH           = lv_bind_func("eulvgl_obj_get_width", {EU_C_HANDLE}, C_INT),
	C_OBJ_GET_HEIGHT          = lv_bind_func("eulvgl_obj_get_height", {EU_C_HANDLE}, C_INT),
	C_OBJ_GET_X               = lv_bind_func("eulvgl_obj_get_x", {EU_C_HANDLE}, C_INT),
	C_OBJ_GET_Y               = lv_bind_func("eulvgl_obj_get_y", {EU_C_HANDLE}, C_INT),
	C_OBJ_SET_POS             = lv_bind_proc("eulvgl_obj_set_pos", {EU_C_HANDLE, C_INT, C_INT}),
	C_OBJ_CENTER              = lv_bind_proc("eulvgl_obj_center", {EU_C_HANDLE}),
	C_OBJ_ALIGN               = lv_bind_proc("eulvgl_obj_align", {EU_C_HANDLE, C_INT, C_INT, C_INT}),
	C_OBJ_SET_FLEX_FLOW       = lv_bind_proc("eulvgl_obj_set_flex_flow", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_FLEX_ALIGN      = lv_bind_proc("eulvgl_obj_set_flex_align", {EU_C_HANDLE, C_INT, C_INT, C_INT}),
	C_OBJ_SET_FLEX_GROW       = lv_bind_proc("eulvgl_obj_set_flex_grow", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_GRID            = lv_bind_func("eulvgl_obj_set_grid", {EU_C_HANDLE, C_POINTER, C_INT, C_POINTER, C_INT}, C_INT),
	C_OBJ_SET_GRID_CELL       = lv_bind_proc("eulvgl_obj_set_grid_cell", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_INT, C_INT, C_INT}),

	-- Styling
	C_OBJ_SET_PAD_ALL         = lv_bind_proc("eulvgl_obj_set_pad_all", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_PAD             = lv_bind_proc("eulvgl_obj_set_pad", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_INT}),
	C_OBJ_SET_PAD_GAP         = lv_bind_proc("eulvgl_obj_set_pad_gap", {EU_C_HANDLE, C_INT, C_INT}),
	C_OBJ_SET_MARGIN_ALL      = lv_bind_proc("eulvgl_obj_set_margin_all", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_MARGIN          = lv_bind_proc("eulvgl_obj_set_margin", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_INT}),
	C_OBJ_SET_BG_COLOR        = lv_bind_proc("eulvgl_obj_set_bg_color", {EU_C_HANDLE, C_UINT, C_INT}),
	C_OBJ_SET_TEXT_COLOR      = lv_bind_proc("eulvgl_obj_set_text_color", {EU_C_HANDLE, C_UINT}),
	C_OBJ_SET_BORDER          = lv_bind_proc("eulvgl_obj_set_border", {EU_C_HANDLE, C_INT, C_UINT, C_INT}),
	C_OBJ_SET_RADIUS          = lv_bind_proc("eulvgl_obj_set_radius", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_OPA             = lv_bind_proc("eulvgl_obj_set_opa", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_FONT_SIZE       = lv_bind_proc("eulvgl_obj_set_font_size", {EU_C_HANDLE, C_INT}),
	C_OBJ_SET_SHADOW          = lv_bind_proc("eulvgl_obj_set_shadow", {EU_C_HANDLE, C_INT, C_INT, C_INT, C_UINT, C_INT}),

	-- Events
	C_ON_EVENT                = lv_bind_func("eulvgl_on_event", {EU_C_HANDLE, C_INT, C_POINTER, EU_C_HANDLE}, C_INT),
	C_OFF_EVENT               = lv_bind_proc("eulvgl_off_event", {C_INT}),
	C_BIND_EVENT              = lv_bind_func("eulvgl_bind_event", {EU_C_HANDLE, C_INT, EU_C_HANDLE}, C_INT),
	C_POLL_EVENT              = lv_bind_func("eulvgl_poll_event", {}, C_INT),
	C_EVENT_OBJ               = lv_bind_func("eulvgl_event_obj", {}, EU_C_HANDLE),
	C_EVENT_CODE              = lv_bind_func("eulvgl_event_code", {}, C_INT),
	C_EVENT_TAG               = lv_bind_func("eulvgl_event_tag", {}, EU_C_HANDLE)
