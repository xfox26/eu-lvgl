--**
-- **Layer 2 — Layout API** (`namespace lvgl_layout`).
--
-- Geometry, alignment, Flexbox, and CSS-style Grid helpers. Accepts plain
-- Euphoria sequences for grid tracks (no raw C array allocation required).

namespace lvgl_layout

include std/machine.e
include ext/lvgl/loader.e

public constant
	-- Horizontal flex row.
	FLEX_ROW                  = 0,
	-- Vertical flex column.
	FLEX_COLUMN               = 1,
	-- Wrapping horizontal flex row.
	FLEX_ROW_WRAP             = 2,
	-- Wrapping vertical flex column.
	FLEX_COLUMN_WRAP          = 3,

	-- Pack items at start.
	FLEX_ALIGN_START          = 0,
	-- Pack items at end.
	FLEX_ALIGN_END            = 1,
	-- Center items along axis.
	FLEX_ALIGN_CENTER         = 2,
	-- Distribute equal space around and between items.
	FLEX_ALIGN_SPACE_EVENLY   = 3,
	-- Distribute equal half-space at edges.
	FLEX_ALIGN_SPACE_AROUND   = 4,
	-- Push first/last items to edges, space evenly between.
	FLEX_ALIGN_SPACE_BETWEEN  = 5,

	-- Align grid item at track start.
	GRID_ALIGN_START          = 0,
	-- Center grid item in track.
	GRID_ALIGN_CENTER         = 1,
	-- Align grid item at track end.
	GRID_ALIGN_END            = 2,
	-- Stretch grid item to fill track.
	GRID_ALIGN_STRETCH        = 3,
	-- Distribute grid tracks evenly.
	GRID_ALIGN_SPACE_EVENLY   = 4,
	-- Distribute grid tracks with half-space at edges.
	GRID_ALIGN_SPACE_AROUND   = 5,
	-- Distribute grid tracks edge to edge.
	GRID_ALIGN_SPACE_BETWEEN  = 6,

	ALIGN_DEFAULT             = 0,
	ALIGN_TOP_LEFT            = 1,
	ALIGN_TOP_MID             = 2,
	ALIGN_TOP_RIGHT           = 3,
	ALIGN_BOTTOM_LEFT         = 4,
	ALIGN_BOTTOM_MID          = 5,
	ALIGN_BOTTOM_RIGHT        = 6,
	ALIGN_LEFT_MID            = 7,
	ALIGN_RIGHT_MID           = 8,
	ALIGN_CENTER              = 9

--**
-- Return an LVGL percentage size value (e.g. `lvgl_pct(100)`).
public function lvgl_pct(integer pct)
	return c_func(C_SIZE_PERCENT, {pct})
end function

--**
-- Return the LVGL `SIZE_CONTENT` automatic sizing value.
public function lvgl_content()
	return c_func(C_SIZE_CONTENT, {})
end function

--**
-- Return a proportional grid track unit (`fr(weight)`).
public function lvgl_fr(integer weight = 1)
	return c_func(C_GRID_FR, {weight})
end function

--**
-- Return a grid track sized to fit its content.
public function lvgl_grid_content()
	return c_func(C_GRID_CONTENT, {})
end function

--**
-- Set object width and height (pixels, `lvgl_pct(n)`, or `lvgl_content()`).
public procedure lvgl_set_size(atom obj, integer w, integer h)
	c_proc(C_OBJ_SET_SIZE, {obj, w, h})
end procedure

--**
-- Set object width.
public procedure lvgl_set_width(atom obj, integer w)
	c_proc(C_OBJ_SET_WIDTH, {obj, w})
end procedure

--**
-- Set object height.
public procedure lvgl_set_height(atom obj, integer h)
	c_proc(C_OBJ_SET_HEIGHT, {obj, h})
end procedure

--**
-- Return object size as `{width, height}`.
public function lvgl_get_size(atom obj)
	return {c_func(C_OBJ_GET_WIDTH, {obj}), c_func(C_OBJ_GET_HEIGHT, {obj})}
end function

--**
-- Return object position relative to parent as `{x, y}`.
public function lvgl_get_pos(atom obj)
	return {c_func(C_OBJ_GET_X, {obj}), c_func(C_OBJ_GET_Y, {obj})}
end function

--**
-- Set object position `(x, y)` relative to parent.
public procedure lvgl_set_pos(atom obj, integer x, integer y)
	c_proc(C_OBJ_SET_POS, {obj, x, y})
end procedure

--**
-- Center `obj` inside its parent.
public procedure lvgl_center(atom obj)
	c_proc(C_OBJ_CENTER, {obj})
end procedure

--**
-- Align `obj` inside its parent using an `ALIGN_*` constant and pixel offsets.
public procedure lvgl_align(atom obj, integer align, integer x_ofs = 0, integer y_ofs = 0)
	c_proc(C_OBJ_ALIGN, {obj, align, x_ofs, y_ofs})
end procedure

--**
-- Enable Flexbox layout on `obj` with flow `FLEX_ROW`, `FLEX_COLUMN`, etc.
public procedure lvgl_flex_flow(atom obj, integer flow)
	c_proc(C_OBJ_SET_FLEX_FLOW, {obj, flow})
end procedure

--**
-- Configure Flexbox main-axis, cross-axis, and multi-track alignment.
public procedure lvgl_flex_align(atom obj, integer main_place = FLEX_ALIGN_START,
                                 integer cross_place = FLEX_ALIGN_START,
                                 integer track_cross = FLEX_ALIGN_START)
	c_proc(C_OBJ_SET_FLEX_ALIGN, {obj, main_place, cross_place, track_cross})
end procedure

--**
-- Set flex grow weight so `obj` expands to consume remaining container space.
public procedure lvgl_flex_grow(atom obj, integer grow = 1)
	c_proc(C_OBJ_SET_FLEX_GROW, {obj, grow})
end procedure

--**
-- Configure CSS-style Grid tracks on `obj` from Euphoria integer sequences
-- (e.g. `lvgl_grid_set(panel, {lvgl_fr(1), lvgl_fr(2)}, {lvgl_grid_content()})`).
-- Returns `0` on success, negative on error.
public function lvgl_grid_set(atom obj, sequence col_specs, sequence row_specs)
	integer nc = length(col_specs)
	integer nr = length(row_specs)
	if nc <= 0 or nr <= 0 then
		return -1
	end if
	atom cbuf = allocate(nc * 4)
	atom rbuf = allocate(nr * 4)
	for i = 1 to nc do
		poke4(cbuf + (i - 1) * 4, col_specs[i])
	end for
	for i = 1 to nr do
		poke4(rbuf + (i - 1) * 4, row_specs[i])
	end for
	integer rc = c_func(C_OBJ_SET_GRID, {obj, cbuf, nc, rbuf, nr})
	free(cbuf)
	free(rbuf)
	return rc
end function

--**
-- Place `obj` into a Grid cell `(col_pos, row_pos)` (0-based) with optional spans and alignment.
public procedure lvgl_grid_cell(atom obj, integer col_pos, integer row_pos,
                                integer col_span = 1, integer row_span = 1,
                                integer col_align = GRID_ALIGN_STRETCH,
                                integer row_align = GRID_ALIGN_CENTER)
	c_proc(C_OBJ_SET_GRID_CELL, {obj, col_align, col_pos, col_span, row_align, row_pos, row_span})
end procedure
