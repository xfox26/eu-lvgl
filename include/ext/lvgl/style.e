--**
-- **Layer 2 — Styling API** (`namespace lvgl_style`).
--
-- Padding, margin, RGB colors (`0xRRGGBB`), border, corner radius, opacity,
-- Montserrat font sizes (`12..24` px), and drop shadows, plus ready-to-use
-- dark-theme palette constants.

namespace lvgl_style

include ext/lvgl/loader.e

public constant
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
