#include "eulvgl.h"

#include <stdio.h>
#include <string.h>

static int g_cb_count = 0;
static uintptr_t g_cb_last_tag = 0;

static void on_test_event(uintptr_t obj, int event_code, uintptr_t user_data) {
    (void)obj;
    (void)event_code;
    g_cb_count++;
    g_cb_last_tag = user_data;
}

static int check(int cond, const char *msg) {
    if (!cond) {
        fprintf(stderr, "FAIL: %s (err=%s)\n", msg, eulvgl_last_error());
        return 0;
    }
    return 1;
}

int main(void) {
    int ok = 1;

    printf("eu-lvgl %s | LVGL %s | SDL3 %d\n",
           eulvgl_version(), eulvgl_lvgl_version(), eulvgl_sdl_version());

    /* RISK-061: wake before init is a safe no-op. */
    ok &= check(eulvgl_wake() == 0, "wake before init");
    ok &= check(eulvgl_is_running() == 0, "not running before init");

    ok &= check(eulvgl_init("eu-lvgl smoke", 800, 600, 1) == 0, "eulvgl_init");
    if (!ok) return 1;

    ok &= check(eulvgl_is_running() == 1, "running after init");
    ok &= check(eulvgl_window_width() == 800 && eulvgl_window_height() == 600, "window size");
    eulvgl_set_window_title("eu-lvgl smoke (updated)");

    uintptr_t scr = eulvgl_screen_active();
    ok &= check(scr != 0, "screen handle");

    /* Flex container */
    uintptr_t col = eulvgl_panel_create(scr);
    ok &= check(col != 0, "panel create");
    eulvgl_obj_set_size(col, eulvgl_size_percent(100), eulvgl_size_percent(100));
    eulvgl_obj_set_flex_flow(col, EULVGL_FLEX_COLUMN);
    eulvgl_obj_set_flex_align(col, EULVGL_FLEX_ALIGN_START, EULVGL_FLEX_ALIGN_START, EULVGL_FLEX_ALIGN_START);
    eulvgl_obj_set_pad_all(col, 12);
    eulvgl_obj_set_pad_gap(col, 8, 8);
    eulvgl_obj_set_bg_color(col, 0x1E222A, 255);
    eulvgl_obj_set_border(col, 1, 0x3E4451, 255);
    eulvgl_obj_set_radius(col, 8);

    /* Label */
    uintptr_t lbl = eulvgl_label_create(col, "Hello from eu-lvgl (UTF-8: ação, é, 漢字)");
    ok &= check(lbl != 0, "label create");
    eulvgl_obj_set_font_size(lbl, 18);
    eulvgl_obj_set_text_color(lbl, 0xECEFF4);
    eulvgl_label_set_long_mode(lbl, EULVGL_LABEL_LONG_WRAP);
    ok &= check(strstr(eulvgl_label_get_text(lbl), "eu-lvgl") != NULL, "label get_text");

    /* Button + callback + event queue */
    uintptr_t btn = eulvgl_button_create(col, "Click me");
    ok &= check(btn != 0, "button create");
    eulvgl_button_set_text(btn, "Press me");
    ok &= check(strcmp(eulvgl_button_get_text(btn), "Press me") == 0, "button get_text");
    int reg = eulvgl_on_event(btn, EULVGL_EVENT_DELETE, on_test_event, 0x1234U);
    ok &= check(reg > 0, "eulvgl_on_event");
    int qreg = eulvgl_bind_event(btn, EULVGL_EVENT_DELETE, 0x5678U);
    ok &= check(qreg > 0, "eulvgl_bind_event");
    eulvgl_group_add(btn);

    /* TextArea */
    uintptr_t ta = eulvgl_textarea_create(col, "Type here...", 1);
    ok &= check(ta != 0, "textarea create");
    eulvgl_textarea_set_text(ta, "Threaded Euphoria");
    ok &= check(strcmp(eulvgl_textarea_get_text(ta), "Threaded Euphoria") == 0, "textarea get_text");
    eulvgl_textarea_set_password_mode(ta, 1);
    eulvgl_textarea_set_max_length(ta, 64);

    /* Code Editor (line-numbered monospace text box) */
    uintptr_t ced = eulvgl_code_editor_create(col, "line 1\nline 2\nline 3");
    ok &= check(ced != 0, "code_editor create");
    ok &= check(eulvgl_code_editor_get_line_count(ced) == 3, "code_editor initial lines");
    ok &= check(eulvgl_code_editor_get_textarea(ced) != 0, "code_editor textarea");
    eulvgl_code_editor_set_text(ced, "a\nb\nc\nd\ne");
    ok &= check(eulvgl_code_editor_get_line_count(ced) == 5, "code_editor updated lines");
    ok &= check(strcmp(eulvgl_code_editor_get_text(ced), "a\nb\nc\nd\ne") == 0, "code_editor get_text");
    eulvgl_code_editor_set_readonly(ced, 1);
    eulvgl_code_editor_set_readonly(ced, 0);
    eulvgl_code_editor_set_font_size(ced, 16);

    /* Auto version macro should not be hardcoded 0.1.0-dev */
    ok &= check(strcmp(eulvgl_version(), "0.1.0-dev") != 0, "version derived from git/cmake");

    /* Checkbox & Switch */
    uintptr_t cb = eulvgl_checkbox_create(col, "Enable option");
    eulvgl_checkbox_set_checked(cb, 1);
    ok &= check(eulvgl_checkbox_is_checked(cb) == 1, "checkbox checked");

    uintptr_t sw = eulvgl_switch_create(col);
    eulvgl_switch_set_checked(sw, 1);
    ok &= check(eulvgl_switch_is_checked(sw) == 1, "switch checked");

    /* Slider & Bar */
    uintptr_t sl = eulvgl_slider_create(col, 0, 100, 42);
    ok &= check(eulvgl_slider_get_value(sl) == 42, "slider initial value");
    eulvgl_slider_set_value(sl, 77, 0);
    ok &= check(eulvgl_slider_get_value(sl) == 77, "slider updated value");

    uintptr_t bar = eulvgl_bar_create(col, 0, 100, 55);
    ok &= check(eulvgl_bar_get_value(bar) == 55, "bar value");

    /* Dropdown */
    uintptr_t dd = eulvgl_dropdown_create(col, "Alpha\nBeta\nGamma");
    eulvgl_dropdown_set_selected(dd, 1);
    ok &= check(eulvgl_dropdown_get_selected(dd) == 1, "dropdown selected index");
    ok &= check(strcmp(eulvgl_dropdown_get_selected_text(dd), "Beta") == 0, "dropdown selected text");

    /* List */
    uintptr_t lst = eulvgl_list_create(col);
    eulvgl_list_add_text(lst, "Header");
    uintptr_t lbtn = eulvgl_list_add_button(lst, "Item 1");
    ok &= check(strcmp(eulvgl_list_get_button_text(lst, lbtn), "Item 1") == 0, "list button text");

    /* Table */
    uintptr_t tbl = eulvgl_table_create(col, 2, 2);
    eulvgl_table_set_cell(tbl, 0, 0, "Key");
    eulvgl_table_set_cell(tbl, 0, 1, "Val");
    eulvgl_table_set_cell(tbl, 1, 0, "FPS");
    eulvgl_table_set_cell(tbl, 1, 1, "60");
    eulvgl_table_set_col_width(tbl, 0, 100);
    ok &= check(strcmp(eulvgl_table_get_cell(tbl, 1, 1), "60") == 0, "table cell");

    /* Chart */
    uintptr_t chart = eulvgl_chart_create(col, EULVGL_CHART_TYPE_LINE, 8);
    eulvgl_chart_set_range(chart, 0, 100);
    uintptr_t ser = eulvgl_chart_add_series(chart, 0x88C0D0);
    ok &= check(ser != 0, "chart series");
    eulvgl_chart_set_next_value(chart, ser, 20);
    eulvgl_chart_set_next_value(chart, ser, 65);
    eulvgl_chart_refresh(chart);

    /* TabView */
    uintptr_t tv = eulvgl_tabview_create(col);
    uintptr_t t1 = eulvgl_tabview_add_tab(tv, "One");
    uintptr_t t2 = eulvgl_tabview_add_tab(tv, "Two");
    ok &= check(t1 != 0 && t2 != 0, "tabview tabs");
    eulvgl_tabview_set_active(tv, 1, 0);
    ok &= check(eulvgl_tabview_get_active(tv) == 1, "tabview active");

    /* Grid */
    uintptr_t grid = eulvgl_panel_create(t1);
    int32_t cols[2] = { eulvgl_grid_fr(1), eulvgl_grid_fr(1) };
    int32_t rows[2] = { eulvgl_grid_content(), eulvgl_grid_content() };
    ok &= check(eulvgl_obj_set_grid(grid, cols, 2, rows, 2) == 0, "grid set");
    uintptr_t glbl = eulvgl_label_create(grid, "Cell 0,0");
    eulvgl_obj_set_grid_cell(glbl, EULVGL_GRID_ALIGN_START, 0, 1, EULVGL_GRID_ALIGN_CENTER, 0, 1);

    /* Spinner, Arc & MsgBox */
    uintptr_t sp = eulvgl_spinner_create(t2, 1000, 60);
    uintptr_t arc = eulvgl_arc_create(t2, 0, 100, 33);
    ok &= check(sp != 0 && eulvgl_arc_get_value(arc) == 33, "spinner & arc");
    uintptr_t mb = eulvgl_msgbox_create("Notice", "All widgets ready", 1);
    ok &= check(mb != 0 && eulvgl_msgbox_add_button(mb, "OK") != 0, "msgbox");
    eulvgl_msgbox_close(mb);

    /* Theme switch, presets, token override & resize modes */
    ok &= check(eulvgl_get_resize_mode() == EULVGL_RESIZE_REALTIME, "default resize mode realtime");
    eulvgl_set_resize_mode(EULVGL_RESIZE_DEFERRED);
    ok &= check(eulvgl_get_resize_mode() == EULVGL_RESIZE_DEFERRED, "set resize mode deferred");
    eulvgl_set_resize_mode(EULVGL_RESIZE_REALTIME);
    ok &= check(eulvgl_get_resize_mode() == EULVGL_RESIZE_REALTIME, "set resize mode realtime");

    eulvgl_theme_set_preset(EULVGL_THEME_FLUENT, 1);
    eulvgl_theme_set_preset(EULVGL_THEME_ADWAITA, 0);
    eulvgl_theme_set_preset(EULVGL_THEME_NORD, 1);
    eulvgl_theme_set_preset(EULVGL_THEME_DRACULA, 1);
    eulvgl_theme_set_preset(EULVGL_THEME_AUTO, 1);
    eulvgl_theme_set_token(EULVGL_THEME_TOK_PRIMARY, 0xF59E0BU);
    eulvgl_theme_set_token(EULVGL_THEME_TOK_RADIUS, 10U);
    eulvgl_theme_apply();

    eulvgl_set_theme(0, 0x3B82F6, 0x10B981);
    eulvgl_set_theme(1, 0x3B82F6, 0x10B981);
    eulvgl_focus_next();
    eulvgl_focus_prev();

    /* Pump several headless ticks */
    ok &= check(eulvgl_wake() == 0, "wake while running");
    for (int i = 0; i < 5; i++) {
        ok &= check(eulvgl_step(16) == 1, "eulvgl_step running");
    }

    /* Regression test: partial dirty-rect redraw in DIRECT mode must NOT self-copy
     * sheared/black pixels from (0,0) over the updated widget! */
    uintptr_t pscr = eulvgl_screen_create();
    eulvgl_obj_set_bg_color(pscr, 0x000000, 255);
    uintptr_t swatch = eulvgl_obj_create(pscr);
    eulvgl_obj_set_pos(swatch, 300, 200);
    eulvgl_obj_set_size(swatch, 120, 80);
    eulvgl_obj_set_radius(swatch, 0);
    eulvgl_obj_set_border(swatch, 0, 0x000000, 0);
    eulvgl_obj_set_bg_color(swatch, 0xFF0000, 255);
    eulvgl_screen_load(pscr);
    for (int i = 0; i < 4; i++) {
        ok &= check(eulvgl_step(20) == 1, "partial redraw full frame");
    }
    uint32_t px_red = eulvgl_pixel(360, 240) & 0x00FFFFFFU;
    ok &= check(px_red == 0xFF0000U, "swatch initial red pixel");

    eulvgl_obj_set_bg_color(swatch, 0x00FF00, 255);
    for (int i = 0; i < 4; i++) {
        ok &= check(eulvgl_step(20) == 1, "partial redraw update frame");
    }
    uint32_t px_green = eulvgl_pixel(360, 240) & 0x00FFFFFFU;
    if (px_green != 0x00FF00U) {
        fprintf(stderr, "FAIL: partial redraw corrupted pixel: got 0x%06X expected 0x00FF00\n", px_green);
        ok = 0;
    }
    uint32_t px_corner = eulvgl_pixel(10, 10) & 0x00FFFFFFU;
    ok &= check(px_corner == 0x000000U, "background corner stays black");
    eulvgl_screen_load(scr);
    eulvgl_obj_delete(pscr);

    /* Trigger delete callback + queued delete event */
    eulvgl_obj_delete(btn);
    ok &= check(g_cb_count == 1 && g_cb_last_tag == 0x1234U, "raw delete callback fired");
    ok &= check(eulvgl_poll_event() == 1 && eulvgl_event_code() == EULVGL_EVENT_DELETE
                && eulvgl_event_tag() == 0x5678U, "queued delete event fired");
    ok &= check(eulvgl_poll_event() == 0, "event queue drained");

    /* Shutdown & RISK-061 post-shutdown safety */
    eulvgl_request_quit();
    ok &= check(eulvgl_is_running() == 0, "request_quit clears running");
    eulvgl_shutdown();
    ok &= check(eulvgl_wake() == 0, "wake after shutdown safe no-op");
    eulvgl_shutdown();

    if (ok) {
        printf("PASS: test_smoke\n");
        return 0;
    }
    return 1;
}
