--**
-- **Layer 2 — Layout API** (`namespace lvgl_layout`).
--
-- Geometry, alignment, Flexbox, and CSS-style Grid helpers. Accepts plain
-- Euphoria sequences for Grid tracks (no raw C array allocation or `poke4()`
-- required). Grid row/column positions are **0-based** to match LVGL docs.

namespace lvgl_layout

include std/machine.e
include ext/lvgl/loader.e

public constant
	-- Horizontal Flexbox row (`left -> right`).
	FLEX_ROW                  = 0,
	-- Vertical Flexbox column (`top -> bottom`).
	FLEX_COLUMN               = 1,
	-- Horizontal Flexbox row that wraps onto additional lines.
	FLEX_ROW_WRAP             = 2,
	-- Vertical Flexbox column that wraps onto additional columns.
	FLEX_COLUMN_WRAP          = 3,

	-- Pack Flexbox items at the start of the axis.
	FLEX_ALIGN_START          = 0,
	-- Pack Flexbox items at the end of the axis.
	FLEX_ALIGN_END            = 1,
	-- Center Flexbox items along the axis.
	FLEX_ALIGN_CENTER         = 2,
	-- Distribute equal space around and between Flexbox items.
	FLEX_ALIGN_SPACE_EVENLY   = 3,
	-- Distribute equal half-space at container edges and full space between items.
	FLEX_ALIGN_SPACE_AROUND   = 4,
	-- Push first/last items to container edges and space remaining items evenly.
	FLEX_ALIGN_SPACE_BETWEEN  = 5,

	-- Align Grid item at the start of its track.
	GRID_ALIGN_START          = 0,
	-- Center Grid item within its track.
	GRID_ALIGN_CENTER         = 1,
	-- Align Grid item at the end of its track.
	GRID_ALIGN_END            = 2,
	-- Stretch Grid item to fill its track.
	GRID_ALIGN_STRETCH        = 3,
	-- Distribute Grid tracks evenly.
	GRID_ALIGN_SPACE_EVENLY   = 4,
	-- Distribute Grid tracks with half-space at edges.
	GRID_ALIGN_SPACE_AROUND   = 5,
	-- Distribute Grid tracks edge to edge.
	GRID_ALIGN_SPACE_BETWEEN  = 6,

	-- Default LVGL alignment (`top-left` inside content area).
	ALIGN_DEFAULT             = 0,
	-- Align to parent's top-left corner.
	ALIGN_TOP_LEFT            = 1,
	-- Align to parent's top edge, horizontally centered.
	ALIGN_TOP_MID             = 2,
	-- Align to parent's top-right corner.
	ALIGN_TOP_RIGHT           = 3,
	-- Align to parent's bottom-left corner.
	ALIGN_BOTTOM_LEFT         = 4,
	-- Align to parent's bottom edge, horizontally centered.
	ALIGN_BOTTOM_MID          = 5,
	-- Align to parent's bottom-right corner.
	ALIGN_BOTTOM_RIGHT        = 6,
	-- Align to parent's left edge, vertically centered.
	ALIGN_LEFT_MID            = 7,
	-- Align to parent's right edge, vertically centered.
	ALIGN_RIGHT_MID           = 8,
	-- Center both horizontally and vertically inside parent.
	ALIGN_CENTER              = 9

--**
-- Convert a percentage (`0..100`) into an LVGL percentage coordinate value.
--
-- Parameters:
-- - `pct`: percentage of parent size (e.g. `100` for full width/height).
--
-- Returns:
-- Encoded LVGL coordinate integer suitable for `lvgl_set_size()`, `lvgl_set_width()`, or `lvgl_set_height()`.
--
-- Example:
-- ```euphoria
-- lvgl_set_size(panel, lvgl_pct(100), lvgl_content())
-- ```
public function lvgl_pct(integer pct)
	return c_func(C_SIZE_PERCENT, {pct})
end function

--**
-- Return the LVGL `SIZE_CONTENT` automatic sizing sentinel so a widget shrinks
-- or expands to fit its children or text.
--
-- Returns:
-- Encoded LVGL coordinate integer.
public function lvgl_content()
	return c_func(C_SIZE_CONTENT, {})
end function

--**
-- Create a proportional Grid track unit (equivalent to CSS `fr`).
--
-- Parameters:
-- - `weight`: relative share of remaining Grid space (default `1`).
--
-- Returns:
-- Encoded Grid track descriptor integer for `lvgl_grid_set()`.
--
-- Example:
-- ```euphoria
-- {} = lvgl_grid_set(grid, {lvgl_fr(1), lvgl_fr(2)}, {lvgl_grid_content()})
-- ```
public function lvgl_fr(integer weight = 1)
	return c_func(C_GRID_FR, {weight})
end function

--**
-- Return a Grid track descriptor that fits the largest cell content in that row/column.
--
-- Returns:
-- Encoded Grid track descriptor integer for `lvgl_grid_set()`.
public function lvgl_grid_content()
	return c_func(C_GRID_CONTENT, {})
end function

--**
-- Set both width and height of a widget.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `w`: width in pixels, `lvgl_pct(n)`, or `lvgl_content()`.
-- - `h`: height in pixels, `lvgl_pct(n)`, or `lvgl_content()`.
public procedure lvgl_set_size(atom obj, integer w, integer h)
	c_proc(C_OBJ_SET_SIZE, {obj, w, h})
end procedure

--**
-- Set widget width.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `w`: width in pixels, `lvgl_pct(n)`, or `lvgl_content()`.
public procedure lvgl_set_width(atom obj, integer w)
	c_proc(C_OBJ_SET_WIDTH, {obj, w})
end procedure

--**
-- Set widget height.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `h`: height in pixels, `lvgl_pct(n)`, or `lvgl_content()`.
public procedure lvgl_set_height(atom obj, integer h)
	c_proc(C_OBJ_SET_HEIGHT, {obj, h})
end procedure

--**
-- Query the computed size of a widget.
--
-- Parameters:
-- - `obj`: widget handle.
--
-- Returns:
-- 2-element sequence `{width, height}` in pixels.
public function lvgl_get_size(atom obj)
	return {c_func(C_OBJ_GET_WIDTH, {obj}), c_func(C_OBJ_GET_HEIGHT, {obj})}
end function

--**
-- Query the position of a widget relative to its parent.
--
-- Parameters:
-- - `obj`: widget handle.
--
-- Returns:
-- 2-element sequence `{x, y}` in pixels.
public function lvgl_get_pos(atom obj)
	return {c_func(C_OBJ_GET_X, {obj}), c_func(C_OBJ_GET_Y, {obj})}
end function

--**
-- Move a widget to explicit coordinates relative to its parent (ignored when
-- managed by Flexbox or Grid).
--
-- Parameters:
-- - `obj`: widget handle.
-- - `x`: horizontal offset in pixels.
-- - `y`: vertical offset in pixels.
public procedure lvgl_set_pos(atom obj, integer x, integer y)
	c_proc(C_OBJ_SET_POS, {obj, x, y})
end procedure

--**
-- Center a widget both horizontally and vertically inside its parent.
--
-- Parameters:
-- - `obj`: widget handle.
public procedure lvgl_center(atom obj)
	c_proc(C_OBJ_CENTER, {obj})
end procedure

--**
-- Align a widget relative to its parent using an `ALIGN_*` constant.
--
-- Parameters:
-- - `obj`: widget handle.
-- - `align`: alignment constant (`ALIGN_TOP_LEFT` .. `ALIGN_CENTER`).
-- - `x_ofs`: optional horizontal shift in pixels (default `0`).
-- - `y_ofs`: optional vertical shift in pixels (default `0`).
public procedure lvgl_align(atom obj, integer align, integer x_ofs = 0, integer y_ofs = 0)
	c_proc(C_OBJ_ALIGN, {obj, align, x_ofs, y_ofs})
end procedure

--**
-- Enable Flexbox layout on a container with the given flow direction.
--
-- Parameters:
-- - `obj`: container widget handle.
-- - `flow`: `FLEX_ROW`, `FLEX_COLUMN`, `FLEX_ROW_WRAP`, or `FLEX_COLUMN_WRAP`.
public procedure lvgl_flex_flow(atom obj, integer flow)
	c_proc(C_OBJ_SET_FLEX_FLOW, {obj, flow})
end procedure

--**
-- Configure Flexbox main-axis, cross-axis, and multi-track alignment.
--
-- Parameters:
-- - `obj`: container widget handle.
-- - `main_place`: placement along main axis (`FLEX_ALIGN_*`, default `FLEX_ALIGN_START`).
-- - `cross_place`: placement along cross axis (default `FLEX_ALIGN_START`).
-- - `track_cross`: placement of wrapped tracks (default `FLEX_ALIGN_START`).
public procedure lvgl_flex_align(atom obj, integer main_place = FLEX_ALIGN_START,
                                 integer cross_place = FLEX_ALIGN_START,
                                 integer track_cross = FLEX_ALIGN_START)
	c_proc(C_OBJ_SET_FLEX_ALIGN, {obj, main_place, cross_place, track_cross})
end procedure

--**
-- Set a child's Flexbox grow factor so it expands to fill remaining space.
--
-- Parameters:
-- - `obj`: child widget handle.
-- - `grow`: relative grow weight (`0` disables growing, default `1`).
public procedure lvgl_flex_grow(atom obj, integer grow = 1)
	c_proc(C_OBJ_SET_FLEX_GROW, {obj, grow})
end procedure

--**
-- Configure CSS-style Grid tracks on a container from Euphoria integer sequences.
-- Track descriptor memory is copied into C and freed automatically when the
-- container is deleted.
--
-- Parameters:
-- - `obj`: container widget handle.
-- - `col_specs`: non-empty sequence of column sizes (pixels, `lvgl_fr(n)`, or `lvgl_grid_content()`).
-- - `row_specs`: non-empty sequence of row sizes (pixels, `lvgl_fr(n)`, or `lvgl_grid_content()`).
--
-- Returns:
-- `0` on success, `-1` if either track list is empty or allocation failed.
--
-- Example:
-- ```euphoria
-- {} = lvgl_grid_set(grid, {120, lvgl_fr(1)}, {lvgl_grid_content(), lvgl_fr(1)})
-- ```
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
-- Place a child widget into a Grid cell `(col_pos, row_pos)`.
--
-- Parameters:
-- - `obj`: child widget handle.
-- - `col_pos`: 0-based column index.
-- - `row_pos`: 0-based row index.
-- - `col_span`: number of columns to span (default `1`).
-- - `row_span`: number of rows to span (default `1`).
-- - `col_align`: horizontal alignment inside cell (`GRID_ALIGN_*`, default `GRID_ALIGN_STRETCH`).
-- - `row_align`: vertical alignment inside cell (`GRID_ALIGN_*`, default `GRID_ALIGN_CENTER`).
public procedure lvgl_grid_cell(atom obj, integer col_pos, integer row_pos,
                                integer col_span = 1, integer row_span = 1,
                                integer col_align = GRID_ALIGN_STRETCH,
                                integer row_align = GRID_ALIGN_CENTER)
	c_proc(C_OBJ_SET_GRID_CELL, {obj, col_align, col_pos, col_span, row_align, row_pos, row_span})
end procedure
