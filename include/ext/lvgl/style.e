--**
-- **Layer 2 — Styling API** (`namespace lvgl_style`).
--
-- Padding, margin, RGB colors, border, radius, opacity, font size (Montserrat
-- 12–24 px), and shadow helpers with clean dark-theme palette constants.

namespace lvgl_style

include ext/lvgl/loader.e

public constant
	-- Dark theme window background (`#181B22`).
	COLOR_BG_DARK   = #181B22,
	-- Dark theme elevated card surface (`#232833`).
	COLOR_SURFACE   = #232833,
	-- Subtle dark border (`#343B4A`).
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
-- Pack 8-bit `r`, `g`, `b` channels into a `0xRRGGBB` color integer.
public function lvgl_rgb(integer r, integer g, integer b)
	return (and_bits(r, #FF) * #10000) + (and_bits(g, #FF) * #100) + and_bits(b, #FF)
end function

--**
-- Set uniform padding on all four sides (pixels).
public procedure lvgl_pad_all(atom obj, integer pad)
	c_proc(C_OBJ_SET_PAD_ALL, {obj, pad})
end procedure

--**
-- Set individual padding `(top, right, bottom, left)` in pixels.
public procedure lvgl_pad(atom obj, integer top, integer right, integer bottom, integer left)
	c_proc(C_OBJ_SET_PAD, {obj, top, right, bottom, left})
end procedure

--**
-- Set row and column gap spacing between children (Flexbox / Grid).
public procedure lvgl_pad_gap(atom obj, integer row_gap, integer col_gap = -1)
	if col_gap < 0 then
		col_gap = row_gap
	end if
	c_proc(C_OBJ_SET_PAD_GAP, {obj, row_gap, col_gap})
end procedure

--**
-- Set uniform outer margin on all four sides.
public procedure lvgl_margin_all(atom obj, integer margin)
	c_proc(C_OBJ_SET_MARGIN_ALL, {obj, margin})
end procedure

--**
-- Set individual outer margin `(top, right, bottom, left)`.
public procedure lvgl_margin(atom obj, integer top, integer right, integer bottom, integer left)
	c_proc(C_OBJ_SET_MARGIN, {obj, top, right, bottom, left})
end procedure

--**
-- Set background color (`0xRRGGBB`) and opacity (`0..255`).
public procedure lvgl_bg_color(atom obj, atom rgb, integer opa = 255)
	c_proc(C_OBJ_SET_BG_COLOR, {obj, rgb, opa})
end procedure

--**
-- Set foreground text color (`0xRRGGBB`).
public procedure lvgl_text_color(atom obj, atom rgb)
	c_proc(C_OBJ_SET_TEXT_COLOR, {obj, rgb})
end procedure

--**
-- Set border width, color (`0xRRGGBB`), and opacity (`0..255`).
public procedure lvgl_border(atom obj, integer width, atom rgb = COLOR_BORDER, integer opa = 255)
	c_proc(C_OBJ_SET_BORDER, {obj, width, rgb, opa})
end procedure

--**
-- Set corner radius in pixels.
public procedure lvgl_radius(atom obj, integer radius)
	c_proc(C_OBJ_SET_RADIUS, {obj, radius})
end procedure

--**
-- Set overall widget opacity (`0..255`).
public procedure lvgl_opa(atom obj, integer opa)
	c_proc(C_OBJ_SET_OPA, {obj, opa})
end procedure

--**
-- Set Montserrat font size (`12`, `14`, `16`, `18`, `20`, or `24` px).
public procedure lvgl_font_size(atom obj, integer px)
	c_proc(C_OBJ_SET_FONT_SIZE, {obj, px})
end procedure

--**
-- Set drop shadow parameters on `obj`.
public procedure lvgl_shadow(atom obj, integer width, integer ofs_x = 0, integer ofs_y = 2,
                             atom rgb = #000000, integer opa = 96)
	c_proc(C_OBJ_SET_SHADOW, {obj, width, ofs_x, ofs_y, rgb, opa})
end procedure
