#ifndef EULVGL_H
#define EULVGL_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32) || defined(__CYGWIN__)
  #ifdef EULVGL_EXPORTS
    #define EULVGL_API __declspec(dllexport)
  #else
    #define EULVGL_API __declspec(dllimport)
  #endif
#else
  #if defined(__GNUC__) && __GNUC__ >= 4
    #define EULVGL_API __attribute__((visibility("default")))
  #else
    #define EULVGL_API
  #endif
#endif

/* ============================================================================
 * Event codes (stable flat ABI values mapped to lv_event_code_t in eulvgl.c)
 * ============================================================================ */

enum {
    EULVGL_EVENT_ALL           = 0,
    EULVGL_EVENT_PRESSED       = 1,
    EULVGL_EVENT_RELEASED      = 2,
    EULVGL_EVENT_CLICKED       = 3,
    EULVGL_EVENT_LONG_PRESSED  = 4,
    EULVGL_EVENT_VALUE_CHANGED = 5,
    EULVGL_EVENT_READY         = 6,
    EULVGL_EVENT_CANCEL        = 7,
    EULVGL_EVENT_FOCUSED       = 8,
    EULVGL_EVENT_DEFOCUSED     = 9,
    EULVGL_EVENT_DELETE        = 10
};

/* Flex flow values */
enum {
    EULVGL_FLEX_ROW            = 0,
    EULVGL_FLEX_COLUMN         = 1,
    EULVGL_FLEX_ROW_WRAP       = 2,
    EULVGL_FLEX_COLUMN_WRAP    = 3
};

/* Flex align values */
enum {
    EULVGL_FLEX_ALIGN_START         = 0,
    EULVGL_FLEX_ALIGN_END           = 1,
    EULVGL_FLEX_ALIGN_CENTER        = 2,
    EULVGL_FLEX_ALIGN_SPACE_EVENLY  = 3,
    EULVGL_FLEX_ALIGN_SPACE_AROUND  = 4,
    EULVGL_FLEX_ALIGN_SPACE_BETWEEN = 5
};

/* Grid align values */
enum {
    EULVGL_GRID_ALIGN_START         = 0,
    EULVGL_GRID_ALIGN_CENTER        = 1,
    EULVGL_GRID_ALIGN_END           = 2,
    EULVGL_GRID_ALIGN_STRETCH       = 3,
    EULVGL_GRID_ALIGN_SPACE_EVENLY  = 4,
    EULVGL_GRID_ALIGN_SPACE_AROUND  = 5,
    EULVGL_GRID_ALIGN_SPACE_BETWEEN = 6
};

/* Alignment values */
enum {
    EULVGL_ALIGN_DEFAULT       = 0,
    EULVGL_ALIGN_TOP_LEFT      = 1,
    EULVGL_ALIGN_TOP_MID       = 2,
    EULVGL_ALIGN_TOP_RIGHT     = 3,
    EULVGL_ALIGN_BOTTOM_LEFT   = 4,
    EULVGL_ALIGN_BOTTOM_MID    = 5,
    EULVGL_ALIGN_BOTTOM_RIGHT  = 6,
    EULVGL_ALIGN_LEFT_MID      = 7,
    EULVGL_ALIGN_RIGHT_MID     = 8,
    EULVGL_ALIGN_CENTER        = 9
};

/* Label long modes */
enum {
    EULVGL_LABEL_LONG_WRAP          = 0,
    EULVGL_LABEL_LONG_DOTS          = 1,
    EULVGL_LABEL_LONG_SCROLL        = 2,
    EULVGL_LABEL_LONG_SCROLL_CIRC   = 3,
    EULVGL_LABEL_LONG_CLIP          = 4
};

/* Chart types */
enum {
    EULVGL_CHART_TYPE_NONE     = 0,
    EULVGL_CHART_TYPE_LINE     = 1,
    EULVGL_CHART_TYPE_BAR      = 2,
    EULVGL_CHART_TYPE_SCATTER  = 3
};

/* Resize behavior modes */
enum {
    EULVGL_RESIZE_DEFERRED = 0,
    EULVGL_RESIZE_REALTIME = 1
};

/* Built-in desktop theme presets */
enum {
    EULVGL_THEME_DEFAULT   = 0,
    EULVGL_THEME_FLUENT    = 1,
    EULVGL_THEME_ADWAITA   = 2,
    EULVGL_THEME_NORD      = 3,
    EULVGL_THEME_DRACULA   = 4,
    EULVGL_THEME_AUTO      = 5
};

/* Theme customization tokens (for built-in presets or external .theme files) */
enum {
    EULVGL_THEME_TOK_DARK          = 0,
    EULVGL_THEME_TOK_BG            = 1,
    EULVGL_THEME_TOK_SURFACE       = 2,
    EULVGL_THEME_TOK_SURFACE_ALT   = 3,
    EULVGL_THEME_TOK_HOVER         = 4,
    EULVGL_THEME_TOK_PRESSED       = 5,
    EULVGL_THEME_TOK_BORDER        = 6,
    EULVGL_THEME_TOK_TEXT          = 7,
    EULVGL_THEME_TOK_MUTED         = 8,
    EULVGL_THEME_TOK_PRIMARY       = 9,
    EULVGL_THEME_TOK_PRIMARY_HOVER = 10,
    EULVGL_THEME_TOK_SECONDARY     = 11,
    EULVGL_THEME_TOK_PRIMARY_TEXT  = 12,
    EULVGL_THEME_TOK_RADIUS        = 13,
    EULVGL_THEME_TOK_BORDER_WIDTH  = 14,
    EULVGL_THEME_TOK_PAD           = 15,
    EULVGL_THEME_TOK_FONT_SIZE     = 16
};

/* Flat C callback signature compatible with Euphoria call_back() (use '+' on Win32 x86). */
typedef void (*eulvgl_event_cb)(uintptr_t obj, int event_code, uintptr_t user_data);

/* ============================================================================
 * Version & Diagnostics
 * ============================================================================ */

EULVGL_API const char *eulvgl_version(void);
EULVGL_API const char *eulvgl_lvgl_version(void);
EULVGL_API int         eulvgl_sdl_version(void);
EULVGL_API const char *eulvgl_last_error(void);

/* ============================================================================
 * Lifecycle & Event-Driven Loop
 * ============================================================================ */

EULVGL_API int  eulvgl_init(const char *title, int width, int height, int dark_mode);
EULVGL_API int  eulvgl_step(int max_wait_ms);
EULVGL_API int  eulvgl_wake(void);
EULVGL_API void eulvgl_request_quit(void);
EULVGL_API int  eulvgl_is_running(void);
EULVGL_API int      eulvgl_window_width(void);
EULVGL_API int      eulvgl_window_height(void);
EULVGL_API uint32_t eulvgl_pixel(int x, int y);
EULVGL_API void     eulvgl_set_window_title(const char *title);
EULVGL_API void     eulvgl_set_resize_mode(int mode);
EULVGL_API int      eulvgl_get_resize_mode(void);
EULVGL_API void     eulvgl_set_theme(int dark_mode, uint32_t primary_rgb, uint32_t secondary_rgb);
EULVGL_API void     eulvgl_theme_set_preset(int preset_id, int dark_mode);
EULVGL_API void     eulvgl_theme_set_token(int token_id, uint32_t value);
EULVGL_API void     eulvgl_theme_apply(void);
EULVGL_API void     eulvgl_shutdown(void);

/* ============================================================================
 * Screens, Containers & Generic Object Operations
 * ============================================================================ */

EULVGL_API uintptr_t eulvgl_screen_active(void);
EULVGL_API uintptr_t eulvgl_screen_create(void);
EULVGL_API void      eulvgl_screen_load(uintptr_t scr);

EULVGL_API uintptr_t eulvgl_obj_create(uintptr_t parent);
EULVGL_API uintptr_t eulvgl_panel_create(uintptr_t parent);
EULVGL_API void      eulvgl_obj_delete(uintptr_t obj);
EULVGL_API void      eulvgl_obj_clean(uintptr_t obj);
EULVGL_API void      eulvgl_obj_set_enabled(uintptr_t obj, int enabled);
EULVGL_API int       eulvgl_obj_is_enabled(uintptr_t obj);
EULVGL_API void      eulvgl_obj_set_visible(uintptr_t obj, int visible);
EULVGL_API int       eulvgl_obj_is_visible(uintptr_t obj);
EULVGL_API void      eulvgl_obj_set_checked(uintptr_t obj, int checked);
EULVGL_API int       eulvgl_obj_is_checked(uintptr_t obj);
EULVGL_API void      eulvgl_obj_set_clickable(uintptr_t obj, int clickable);
EULVGL_API void      eulvgl_obj_set_scrollable(uintptr_t obj, int scrollable);
EULVGL_API uint32_t  eulvgl_obj_get_child_count(uintptr_t obj);
EULVGL_API uintptr_t eulvgl_obj_get_child(uintptr_t obj, int index);
EULVGL_API void      eulvgl_group_add(uintptr_t obj);
EULVGL_API void      eulvgl_focus_next(void);
EULVGL_API void      eulvgl_focus_prev(void);

/* ============================================================================
 * Widgets
 * ============================================================================ */

/* Label */
EULVGL_API uintptr_t   eulvgl_label_create(uintptr_t parent, const char *text);
EULVGL_API void        eulvgl_label_set_text(uintptr_t label, const char *text);
EULVGL_API const char *eulvgl_label_get_text(uintptr_t label);
EULVGL_API void        eulvgl_label_set_long_mode(uintptr_t label, int mode);

/* Button */
EULVGL_API uintptr_t   eulvgl_button_create(uintptr_t parent, const char *text);
EULVGL_API void        eulvgl_button_set_text(uintptr_t btn, const char *text);
EULVGL_API const char *eulvgl_button_get_text(uintptr_t btn);

/* TextArea */
EULVGL_API uintptr_t   eulvgl_textarea_create(uintptr_t parent, const char *placeholder, int one_line);
EULVGL_API void        eulvgl_textarea_set_text(uintptr_t ta, const char *text);
EULVGL_API const char *eulvgl_textarea_get_text(uintptr_t ta);
EULVGL_API void        eulvgl_textarea_set_placeholder(uintptr_t ta, const char *placeholder);
EULVGL_API void        eulvgl_textarea_set_password_mode(uintptr_t ta, int enabled);
EULVGL_API void        eulvgl_textarea_set_max_length(uintptr_t ta, uint32_t max_len);
EULVGL_API void        eulvgl_textarea_set_accepted_chars(uintptr_t ta, const char *chars);

/* Code Editor (line-numbered monospace text box) */
EULVGL_API uintptr_t   eulvgl_code_editor_create(uintptr_t parent, const char *initial_text);
EULVGL_API void        eulvgl_code_editor_set_text(uintptr_t ed, const char *text);
EULVGL_API const char *eulvgl_code_editor_get_text(uintptr_t ed);
EULVGL_API void        eulvgl_code_editor_set_readonly(uintptr_t ed, int readonly);
EULVGL_API int         eulvgl_code_editor_get_line_count(uintptr_t ed);
EULVGL_API void        eulvgl_code_editor_set_font_size(uintptr_t ed, int px);
EULVGL_API uintptr_t   eulvgl_code_editor_get_textarea(uintptr_t ed);

/* Checkbox */
EULVGL_API uintptr_t   eulvgl_checkbox_create(uintptr_t parent, const char *text);
EULVGL_API void        eulvgl_checkbox_set_text(uintptr_t cb, const char *text);
EULVGL_API int         eulvgl_checkbox_is_checked(uintptr_t cb);
EULVGL_API void        eulvgl_checkbox_set_checked(uintptr_t cb, int checked);

/* Switch */
EULVGL_API uintptr_t   eulvgl_switch_create(uintptr_t parent);
EULVGL_API int         eulvgl_switch_is_checked(uintptr_t sw);
EULVGL_API void        eulvgl_switch_set_checked(uintptr_t sw, int checked);

/* Slider */
EULVGL_API uintptr_t   eulvgl_slider_create(uintptr_t parent, int min_val, int max_val, int val);
EULVGL_API void        eulvgl_slider_set_value(uintptr_t slider, int val, int anim);
EULVGL_API int         eulvgl_slider_get_value(uintptr_t slider);
EULVGL_API void        eulvgl_slider_set_range(uintptr_t slider, int min_val, int max_val);

/* Bar */
EULVGL_API uintptr_t   eulvgl_bar_create(uintptr_t parent, int min_val, int max_val, int val);
EULVGL_API void        eulvgl_bar_set_value(uintptr_t bar, int val, int anim);
EULVGL_API int         eulvgl_bar_get_value(uintptr_t bar);
EULVGL_API void        eulvgl_bar_set_range(uintptr_t bar, int min_val, int max_val);

/* Dropdown */
EULVGL_API uintptr_t   eulvgl_dropdown_create(uintptr_t parent, const char *options_newline);
EULVGL_API void        eulvgl_dropdown_set_options(uintptr_t dd, const char *options_newline);
EULVGL_API void        eulvgl_dropdown_set_selected(uintptr_t dd, uint32_t index);
EULVGL_API uint32_t    eulvgl_dropdown_get_selected(uintptr_t dd);
EULVGL_API const char *eulvgl_dropdown_get_selected_text(uintptr_t dd);

/* List */
EULVGL_API uintptr_t   eulvgl_list_create(uintptr_t parent);
EULVGL_API uintptr_t   eulvgl_list_add_text(uintptr_t list, const char *text);
EULVGL_API uintptr_t   eulvgl_list_add_button(uintptr_t list, const char *text);
EULVGL_API const char *eulvgl_list_get_button_text(uintptr_t list, uintptr_t btn);

/* Table */
EULVGL_API uintptr_t   eulvgl_table_create(uintptr_t parent, uint32_t rows, uint32_t cols);
EULVGL_API void        eulvgl_table_set_size(uintptr_t table, uint32_t rows, uint32_t cols);
EULVGL_API void        eulvgl_table_set_cell(uintptr_t table, uint32_t row, uint32_t col, const char *text);
EULVGL_API const char *eulvgl_table_get_cell(uintptr_t table, uint32_t row, uint32_t col);
EULVGL_API void        eulvgl_table_set_col_width(uintptr_t table, uint32_t col, int width);

/* Chart */
EULVGL_API uintptr_t   eulvgl_chart_create(uintptr_t parent, int chart_type, uint32_t point_count);
EULVGL_API void        eulvgl_chart_set_range(uintptr_t chart, int min_val, int max_val);
EULVGL_API uintptr_t   eulvgl_chart_add_series(uintptr_t chart, uint32_t color_rgb);
EULVGL_API void        eulvgl_chart_set_next_value(uintptr_t chart, uintptr_t series, int value);
EULVGL_API void        eulvgl_chart_refresh(uintptr_t chart);

/* TabView */
EULVGL_API uintptr_t   eulvgl_tabview_create(uintptr_t parent);
EULVGL_API uintptr_t   eulvgl_tabview_add_tab(uintptr_t tv, const char *name);
EULVGL_API void        eulvgl_tabview_set_active(uintptr_t tv, uint32_t index, int anim);
EULVGL_API uint32_t    eulvgl_tabview_get_active(uintptr_t tv);

/* MsgBox */
EULVGL_API uintptr_t   eulvgl_msgbox_create(const char *title, const char *body, int add_close_btn);
EULVGL_API uintptr_t   eulvgl_msgbox_add_button(uintptr_t mbox, const char *text);
EULVGL_API void        eulvgl_msgbox_close(uintptr_t mbox);

/* Spinner & Arc */
EULVGL_API uintptr_t   eulvgl_spinner_create(uintptr_t parent, uint32_t spin_time_ms, uint32_t arc_deg);
EULVGL_API uintptr_t   eulvgl_arc_create(uintptr_t parent, int min_val, int max_val, int val);
EULVGL_API void        eulvgl_arc_set_value(uintptr_t arc, int val);
EULVGL_API int         eulvgl_arc_get_value(uintptr_t arc);

/* ============================================================================
 * Geometry, Flexbox & Grid Layout
 * ============================================================================ */

EULVGL_API int  eulvgl_size_percent(int pct);
EULVGL_API int  eulvgl_size_content(void);
EULVGL_API int  eulvgl_grid_fr(int weight);
EULVGL_API int  eulvgl_grid_content(void);

EULVGL_API void eulvgl_obj_set_size(uintptr_t obj, int w, int h);
EULVGL_API void eulvgl_obj_set_width(uintptr_t obj, int w);
EULVGL_API void eulvgl_obj_set_height(uintptr_t obj, int h);
EULVGL_API int  eulvgl_obj_get_width(uintptr_t obj);
EULVGL_API int  eulvgl_obj_get_height(uintptr_t obj);
EULVGL_API int  eulvgl_obj_get_x(uintptr_t obj);
EULVGL_API int  eulvgl_obj_get_y(uintptr_t obj);
EULVGL_API void eulvgl_obj_set_pos(uintptr_t obj, int x, int y);
EULVGL_API void eulvgl_obj_center(uintptr_t obj);
EULVGL_API void eulvgl_obj_align(uintptr_t obj, int align, int x_ofs, int y_ofs);

EULVGL_API void eulvgl_obj_set_flex_flow(uintptr_t obj, int flow);
EULVGL_API void eulvgl_obj_set_flex_align(uintptr_t obj, int main_place, int cross_place, int track_cross);
EULVGL_API void eulvgl_obj_set_flex_grow(uintptr_t obj, int grow);

EULVGL_API int  eulvgl_obj_set_grid(uintptr_t obj, const int32_t *col_dsc, int col_count,
                                    const int32_t *row_dsc, int row_count);
EULVGL_API void eulvgl_obj_set_grid_cell(uintptr_t obj, int col_align, int col_pos, int col_span,
                                         int row_align, int row_pos, int row_span);

/* ============================================================================
 * Styling
 * ============================================================================ */

EULVGL_API void eulvgl_obj_set_pad_all(uintptr_t obj, int pad);
EULVGL_API void eulvgl_obj_set_pad(uintptr_t obj, int top, int right, int bottom, int left);
EULVGL_API void eulvgl_obj_set_pad_gap(uintptr_t obj, int row_gap, int col_gap);
EULVGL_API void eulvgl_obj_set_margin_all(uintptr_t obj, int margin);
EULVGL_API void eulvgl_obj_set_margin(uintptr_t obj, int top, int right, int bottom, int left);
EULVGL_API void eulvgl_obj_set_bg_color(uintptr_t obj, uint32_t rgb, int opa);
EULVGL_API void eulvgl_obj_set_text_color(uintptr_t obj, uint32_t rgb);
EULVGL_API void eulvgl_obj_set_border(uintptr_t obj, int width, uint32_t rgb, int opa);
EULVGL_API void eulvgl_obj_set_radius(uintptr_t obj, int radius);
EULVGL_API void eulvgl_obj_set_opa(uintptr_t obj, int opa);
EULVGL_API void eulvgl_obj_set_font_size(uintptr_t obj, int px);
EULVGL_API void eulvgl_obj_set_shadow(uintptr_t obj, int width, int ofs_x, int ofs_y, uint32_t rgb, int opa);

/* ============================================================================
 * Events (both raw C callback and zero-callback polled queue)
 * ============================================================================ */

EULVGL_API int       eulvgl_on_event(uintptr_t obj, int event_code, eulvgl_event_cb cb, uintptr_t user_data);
EULVGL_API void      eulvgl_off_event(int reg_id);

/* Built-in event queue (avoids call_back() / cdecl trampolines when preferred). */
EULVGL_API int       eulvgl_bind_event(uintptr_t obj, int event_code, uintptr_t tag);
EULVGL_API int       eulvgl_poll_event(void);
EULVGL_API uintptr_t eulvgl_event_obj(void);
EULVGL_API int       eulvgl_event_code(void);
EULVGL_API uintptr_t eulvgl_event_tag(void);

#ifdef __cplusplus
}
#endif

#endif /* EULVGL_H */
