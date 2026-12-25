--**
-- **Layer 2 — Styling API** (`namespace lvgl_style`).
--
-- Padding, margin, RGB colors (`0xRRGGBB`), border, corner radius, opacity,
-- Montserrat font sizes (`12..24` px), and drop shadows, plus ready-to-use
-- dark-theme palette constants.

namespace lvgl_style

include std/io.e
include std/text.e
include std/get.e
include ext/lvgl/loader.e

public constant
	-- Built-in default LVGL-inspired desktop theme.
	THEME_DEFAULT          = 0,
	-- Windows 11 Fluent-inspired preset (subtle borders, `#0067C0`/`#60CDFF`).
	THEME_FLUENT           = 1,
	-- Linux/GTK Adwaita-inspired preset (rounded 8 px controls, `#3584E4`).
	THEME_ADWAITA          = 2,
	-- Arctic slate Nord palette preset.
	THEME_NORD             = 3,
	-- Vibrant Dracula dark/light palette preset.
	THEME_DRACULA          = 4,
	-- Automatically picks `THEME_FLUENT` on Windows and `THEME_ADWAITA` on Linux.
	THEME_AUTO             = 5,

	-- Token: dark mode flag (`1` = dark, `0` = light).
	THEME_TOK_DARK          = 0,
	-- Token: window background color (`0xRRGGBB`).
	THEME_TOK_BG            = 1,
	-- Token: card / input / table surface color (`0xRRGGBB`).
	THEME_TOK_SURFACE       = 2,
	-- Token: secondary surface / disabled button / bar track color (`0xRRGGBB`).
	THEME_TOK_SURFACE_ALT   = 3,
	-- Token: hover highlight background (`0xRRGGBB`).
	THEME_TOK_HOVER         = 4,
	-- Token: pressed control background (`0xRRGGBB`).
	THEME_TOK_PRESSED       = 5,
	-- Token: border color (`0xRRGGBB`).
	THEME_TOK_BORDER        = 6,
	-- Token: primary foreground text color (`0xRRGGBB`).
	THEME_TOK_TEXT          = 7,
	-- Token: muted/secondary text color (`0xRRGGBB`).
	THEME_TOK_MUTED         = 8,
	-- Token: primary accent color (`0xRRGGBB`).
	THEME_TOK_PRIMARY       = 9,
	-- Token: primary accent hover color (`0xRRGGBB`).
	THEME_TOK_PRIMARY_HOVER = 10,
	-- Token: secondary accent color (`0xRRGGBB`).
	THEME_TOK_SECONDARY     = 11,
	-- Token: text color drawn on top of primary buttons (`0xRRGGBB`).
	THEME_TOK_PRIMARY_TEXT  = 12,
	-- Token: default corner radius in pixels (`0..48`).
	THEME_TOK_RADIUS        = 13,
	-- Token: default border width in pixels (`0..8`).
	THEME_TOK_BORDER_WIDTH  = 14,
	-- Token: default control padding in pixels (`0..40`).
	THEME_TOK_PAD           = 15,
	-- Token: default Montserrat font size (`12`, `14`, `16`, `18`, `20`, or `24`).
	THEME_TOK_FONT_SIZE     = 16,
	-- Dark theme window background (`#181B22`).
	COLOR_BG_DARK   = #181B22,
	-- Dark theme elevated card surface (`#232833`).
	COLOR_SURFACE   = #232833,
	-- Subtle dark border color (`#343B4A`).
	COLOR_BORDER    = #343B4A,
	-- Primary readable text on dark background (`#E6EAF2`).
	COLOR_TEXT      = #E6EAF2,
	-- Muted secondary label text (`#9AA4B8`).
	COLOR_MUTED     = #9AA4B8,
	-- Primary accent blue (`#3B82F6`).
	COLOR_PRIMARY   = #3B82F6,
	-- Success green (`#10B981`).
	COLOR_SUCCESS   = #10B981,
	-- Warning amber (`#F59E0B`).
	COLOR_WARNING   = #F59E0B,
	-- Danger red (`#EF4444`).
	COLOR_DANGER    = #EF4444,
	-- Full opacity (`255`).
	OPA_COVER       = 255,
	-- Fully transparent (`0`).
	OPA_TRANSP      = 0

--**
-- Pack 8-bit red, green, and blue channels into a `0xRRGGBB` color integer.
--
-- Parameters:
-- - `r`: red channel (`0..255`).
-- - `g`: green channel (`0..255`).
-- - `b`: blue channel (`0..255`).
--
-- Returns:
-- Packed 24-bit `0xRRGGBB` integer suitable for `lvgl_bg_color()`, `lvgl_text_color()`, etc.
--
-- Example:
-- ```euphoria
-- lvgl_bg_color(card, lvgl_rgb(35, 40, 51), OPA_COVER)
-- ```
public function lvgl_rgb(integer r, integer g, integer b)
	return (and_bits(r, #FF) * #10000) + (and_bits(g, #FF) * #100) + and_bits(b, #FF)
end function

--**
-- Set uniform inner padding on all four sides of a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `pad`: padding in pixels.
public procedure lvgl_pad_all(atom obj, integer pad)
	c_proc(C_OBJ_SET_PAD_ALL, {obj, pad})
end procedure

--**
-- Set individual inner padding on each side of a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `top`: top padding in pixels.
-- - `right`: right padding in pixels.
-- - `bottom`: bottom padding in pixels.
-- - `left`: left padding in pixels.
public procedure lvgl_pad(atom obj, integer top, integer right, integer bottom, integer left)
	c_proc(C_OBJ_SET_PAD, {obj, top, right, bottom, left})
end procedure

--**
-- Set row and column gap spacing between children in Flexbox or Grid layouts.
--
-- Parameters:
-- - `obj`: container widget handle.
-- - `row_gap`: vertical gap between rows/children in pixels.
-- - `col_gap`: horizontal gap between columns/children in pixels (defaults to `row_gap` when `< 0`).
public procedure lvgl_pad_gap(atom obj, integer row_gap, integer col_gap = -1)
	if col_gap < 0 then
		col_gap = row_gap
	end if
	c_proc(C_OBJ_SET_PAD_GAP, {obj, row_gap, col_gap})
end procedure

--**
-- Set uniform outer margin on all four sides of a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `margin`: margin in pixels.
public procedure lvgl_margin_all(atom obj, integer margin)
	c_proc(C_OBJ_SET_MARGIN_ALL, {obj, margin})
end procedure

--**
-- Set individual outer margins on each side of a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `top`: top margin in pixels.
-- - `right`: right margin in pixels.
-- - `bottom`: bottom margin in pixels.
-- - `left`: left margin in pixels.
public procedure lvgl_margin(atom obj, integer top, integer right, integer bottom, integer left)
	c_proc(C_OBJ_SET_MARGIN, {obj, top, right, bottom, left})
end procedure

--**
-- Set widget background color and opacity.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `rgb`: 24-bit color (`0xRRGGBB`, e.g. `COLOR_SURFACE` or `lvgl_rgb(35, 40, 51)`).
-- - `opa`: background opacity `0..255` (default `255` / `OPA_COVER`).
public procedure lvgl_bg_color(atom obj, atom rgb, integer opa = 255)
	c_proc(C_OBJ_SET_BG_COLOR, {obj, rgb, opa})
end procedure

--**
-- Set foreground text color.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `rgb`: 24-bit color (`0xRRGGBB`, e.g. `COLOR_TEXT`).
public procedure lvgl_text_color(atom obj, atom rgb)
	c_proc(C_OBJ_SET_TEXT_COLOR, {obj, rgb})
end procedure

--**
-- Set border width, color, and opacity.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `width`: border thickness in pixels (`0` hides border).
-- - `rgb`: border color (`0xRRGGBB`, default `COLOR_BORDER`).
-- - `opa`: border opacity `0..255` (default `255`).
public procedure lvgl_border(atom obj, integer width, atom rgb = COLOR_BORDER, integer opa = 255)
	c_proc(C_OBJ_SET_BORDER, {obj, width, rgb, opa})
end procedure

--**
-- Set corner rounding radius in pixels.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `radius`: radius in pixels (`0` for sharp corners).
public procedure lvgl_radius(atom obj, integer radius)
	c_proc(C_OBJ_SET_RADIUS, {obj, radius})
end procedure

--**
-- Set overall widget opacity (affects background, border, and children).
--
-- Parameters:
-- - `obj`: widget handle.
-- - `opa`: opacity `0..255` (`0` = invisible, `255` = opaque).
public procedure lvgl_opa(atom obj, integer opa)
	c_proc(C_OBJ_SET_OPA, {obj, opa})
end procedure

--**
-- Select the built-in Montserrat font closest to `px`.
-- Embedded sizes: `12`, `14` (default), `16`, `18`, `20`, and `24` px.
--
-- Parameters:
-- - `obj`: widget handle (typically a label, title, or container).
-- - `px`: desired font size in pixels.
public procedure lvgl_font_size(atom obj, integer px)
	c_proc(C_OBJ_SET_FONT_SIZE, {obj, px})
end procedure

--**
-- Configure a drop shadow under a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `width`: blur spread width in pixels (`0` disables shadow).
-- - `ofs_x`: horizontal shadow offset in pixels (default `0`).
-- - `ofs_y`: vertical shadow offset in pixels (default `2`).
-- - `rgb`: shadow color (`0xRRGGBB`, default `#000000`).
-- - `opa`: shadow opacity `0..255` (default `96`).
public procedure lvgl_shadow(atom obj, integer width, integer ofs_x = 0, integer ofs_y = 2,
                             atom rgb = #000000, integer opa = 96)
	c_proc(C_OBJ_SET_SHADOW, {obj, width, ofs_x, ofs_y, rgb, opa})
end procedure

-- ============================================================================
-- Dynamic Desktop Themes (Built-in Presets & External `.theme` Files)
-- ============================================================================

--**
-- Switch the active theme to a built-in desktop preset and immediately refresh
-- all existing widgets on the active screen.
--
-- Parameters:
-- - `preset_id`: one of `THEME_DEFAULT`, `THEME_FLUENT`, `THEME_ADWAITA`, `THEME_NORD`, `THEME_DRACULA`, or `THEME_AUTO`.
-- - `dark_mode`: `1` for dark variant (default), `0` for light variant.
--
-- Example:
-- ```euphoria
-- lvgl_set_preset_theme(THEME_AUTO, 1)
-- ```
public procedure lvgl_set_preset_theme(integer preset_id, integer dark_mode = 1)
	c_proc(C_THEME_SET_PRESET, {preset_id, dark_mode})
end procedure

--**
-- Stage a single theme token value (`THEME_TOK_*`). Call `lvgl_theme_apply()`
-- after updating one or more tokens to refresh the UI.
--
-- Parameters:
-- - `token_id`: one of `THEME_TOK_*`.
-- - `value`: `0xRRGGBB` color integer or numeric metric (px / flag).
public procedure lvgl_theme_set_token(integer token_id, atom value)
	c_proc(C_THEME_SET_TOKEN, {token_id, value})
end procedure

--**
-- Commit staged theme tokens and dynamically refresh the active screen and all
-- existing widgets.
public procedure lvgl_theme_apply()
	c_proc(C_THEME_APPLY, {})
end procedure

function parse_theme_value(sequence raw)
	sequence s = trim(raw)
	if length(s) = 0 then
		return {-1, 0}
	end if
	sequence lo = lower(s)
	if equal(lo, "true") or equal(lo, "yes") or equal(lo, "on") or equal(lo, "dark") then
		return {1, 1}
	elsif equal(lo, "false") or equal(lo, "no") or equal(lo, "off") or equal(lo, "light") then
		return {1, 0}
	end if
	if s[1] = '#' then
		s = upper(s[2 .. $])
		sequence v = value("#" & s)
		if v[1] = GET_SUCCESS then
			return {1, floor(v[2])}
		end if
	elsif length(s) > 2 and equal(lo[1..2], "0x") then
		sequence v = value("#" & upper(s[3 .. $]))
		if v[1] = GET_SUCCESS then
			return {1, floor(v[2])}
		end if
	else
		sequence v = value(s)
		if v[1] = GET_SUCCESS then
			return {1, floor(v[2])}
		end if
	end if
	return {0, 0}
end function

function theme_key_to_token(sequence key)
	sequence k = lower(trim(key))
	if equal(k, "dark") then return THEME_TOK_DARK
	elsif equal(k, "bg") or equal(k, "background") then return THEME_TOK_BG
	elsif equal(k, "surface") or equal(k, "card") then return THEME_TOK_SURFACE
	elsif equal(k, "surface_alt") then return THEME_TOK_SURFACE_ALT
	elsif equal(k, "hover") then return THEME_TOK_HOVER
	elsif equal(k, "pressed") then return THEME_TOK_PRESSED
	elsif equal(k, "border") then return THEME_TOK_BORDER
	elsif equal(k, "text") then return THEME_TOK_TEXT
	elsif equal(k, "muted") then return THEME_TOK_MUTED
	elsif equal(k, "primary") or equal(k, "accent") then return THEME_TOK_PRIMARY
	elsif equal(k, "primary_hover") then return THEME_TOK_PRIMARY_HOVER
	elsif equal(k, "secondary") then return THEME_TOK_SECONDARY
	elsif equal(k, "primary_text") then return THEME_TOK_PRIMARY_TEXT
	elsif equal(k, "radius") then return THEME_TOK_RADIUS
	elsif equal(k, "border_width") then return THEME_TOK_BORDER_WIDTH
	elsif equal(k, "pad") or equal(k, "padding") then return THEME_TOK_PAD
	elsif equal(k, "font_size") then return THEME_TOK_FONT_SIZE
	end if
	return -1
end function

--**
-- Load a custom plain-text `.theme` file (`key = value` pairs, `#` comments,
-- `#RRGGBB` / `0xRRGGBB` hex colors, integer sizes) and apply it dynamically.
-- Unknown keys and blank/comment lines are safely ignored.
--
-- Supported keys: `base` (`default`/`fluent`/`adwaita`/`nord`/`dracula`/`auto`),
-- `dark`, `bg`, `surface`, `surface_alt`, `hover`, `pressed`, `border`, `text`,
-- `muted`, `primary`, `primary_hover`, `secondary`, `primary_text`, `radius`,
-- `border_width`, `pad`, `font_size`.
--
-- Parameters:
-- - `path`: filesystem path to the `.theme` file.
--
-- Returns:
-- `1` if the file was loaded and applied successfully, `0` if it could not be opened.
--
-- Example:
-- ```euphoria
-- if lvgl_load_theme_file("demo/ext/lvgl/themes/cyber_amber.theme") = 0 then
--     puts(2, "Failed to load theme file\n")
-- end if
-- ```
public function lvgl_load_theme_file(sequence path)
	object lines = read_lines(path)
	if atom(lines) then
		return 0
	end if
	integer base_preset = -1
	integer dark_val = 1
	sequence overrides = {}

	for i = 1 to length(lines) do
		sequence line = trim(lines[i])
		if length(line) = 0 or line[1] = '#' or line[1] = ';' or line[1] = '[' then
			continue
		end if
		integer eq = find('=', line)
		if eq <= 1 then
			continue
		end if
		sequence key = lower(trim(line[1 .. eq - 1]))
		sequence raw_val = trim(line[eq + 1 .. $])
		-- Strip trailing inline comment (only when preceded by whitespace so `#RRGGBB` stays intact).
		integer semi = find(';', raw_val)
		if semi > 0 then
			raw_val = trim(raw_val[1 .. semi - 1])
		end if
		if equal(key, "base") then
			sequence b = lower(raw_val)
			if equal(b, "fluent") then base_preset = THEME_FLUENT
			elsif equal(b, "adwaita") then base_preset = THEME_ADWAITA
			elsif equal(b, "nord") then base_preset = THEME_NORD
			elsif equal(b, "dracula") then base_preset = THEME_DRACULA
			elsif equal(b, "auto") then base_preset = THEME_AUTO
			else base_preset = THEME_DEFAULT
			end if
		else
			integer tok = theme_key_to_token(key)
			if tok >= 0 then
				sequence pv = parse_theme_value(raw_val)
				if pv[1] = 1 then
					if tok = THEME_TOK_DARK then
						dark_val = pv[2]
					else
						overrides = append(overrides, {tok, pv[2]})
					end if
				end if
			end if
		end if
	end for

	if base_preset >= 0 then
		lvgl_set_preset_theme(base_preset, dark_val)
	else
		lvgl_theme_set_token(THEME_TOK_DARK, dark_val)
	end if
	for i = 1 to length(overrides) do
		lvgl_theme_set_token(overrides[i][1], overrides[i][2])
	end for
	lvgl_theme_apply()
	return 1
end function
