#ifndef EULVGL_EXPORTS
#define EULVGL_EXPORTS
#endif
#include "eulvgl.h"

#include <stdatomic.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <SDL3/SDL.h>
#include "lvgl.h"

#if defined(_WIN32)
  #ifndef WIN32_LEAN_AND_MEAN
    #define WIN32_LEAN_AND_MEAN
  #endif
  #include <windows.h>
#else
  #include <pthread.h>
#endif

#ifndef EULVGL_VERSION_STR
#define EULVGL_VERSION_STR  "0.0.0-dev"
#endif
#define EULVGL_FONT_SLOT_CNT 6
#define EULVGL_MAX_FONT_BYTES (64U * 1024U * 1024U)
#define EULVGL_ERR_BUF_SIZE 256
#define EULVGL_STR_BUF_SIZE 1024
#define EULVGL_KEY_Q_SIZE   64
#define EULVGL_EV_Q_SIZE    256

/* ============================================================================
 * Thread-local buffers (Win32 native TLS avoids libwinpthread-1.dll;
 * see [EINS-013]).
 * ============================================================================ */

typedef struct {
    char err[EULVGL_ERR_BUF_SIZE];
    char str[EULVGL_STR_BUF_SIZE];
} eulvgl_tls_t;

#if defined(_WIN32)
static DWORD g_tls_index = TLS_OUT_OF_INDEXES;
static INIT_ONCE g_tls_once = INIT_ONCE_STATIC_INIT;

static BOOL CALLBACK eulvgl_init_tls(PINIT_ONCE once, PVOID param, PVOID *ctx) {
    (void)once;
    (void)param;
    (void)ctx;
    g_tls_index = TlsAlloc();
    return g_tls_index != TLS_OUT_OF_INDEXES;
}

static eulvgl_tls_t *eulvgl_tls(void) {
    if (!InitOnceExecuteOnce(&g_tls_once, eulvgl_init_tls, NULL, NULL)) {
        return NULL;
    }
    eulvgl_tls_t *t = (eulvgl_tls_t *)TlsGetValue(g_tls_index);
    if (!t) {
        t = (eulvgl_tls_t *)calloc(1, sizeof(eulvgl_tls_t));
        if (!t) {
            return NULL;
        }
        TlsSetValue(g_tls_index, t);
    }
    return t;
}

BOOL WINAPI DllMain(HINSTANCE hinst, DWORD reason, LPVOID reserved) {
    (void)hinst;
    (void)reserved;
    if (reason == DLL_THREAD_DETACH && g_tls_index != TLS_OUT_OF_INDEXES) {
        eulvgl_tls_t *t = (eulvgl_tls_t *)TlsGetValue(g_tls_index);
        if (t) {
            free(t);
            TlsSetValue(g_tls_index, NULL);
        }
    } else if (reason == DLL_PROCESS_DETACH && g_tls_index != TLS_OUT_OF_INDEXES) {
        eulvgl_tls_t *t = (eulvgl_tls_t *)TlsGetValue(g_tls_index);
        if (t) {
            free(t);
        }
        TlsFree(g_tls_index);
        g_tls_index = TLS_OUT_OF_INDEXES;
    }
    return TRUE;
}

/* Stubs for SDL3's GameInput C++ file (excluded in our pure-C Windows build). */
bool WIN_InitGameInput(void *video_device) {
    (void)video_device;
    return false;
}

bool WIN_UpdateGameInputEnabled(void *video_device) {
    (void)video_device;
    return false;
}

void WIN_UpdateGameInput(void *video_device) {
    (void)video_device;
}

void WIN_QuitGameInput(void *video_device) {
    (void)video_device;
}
#else
static pthread_key_t g_tls_key;
static pthread_once_t g_tls_once = PTHREAD_ONCE_INIT;

static void eulvgl_init_tls(void) {
    (void)pthread_key_create(&g_tls_key, free);
}

static eulvgl_tls_t *eulvgl_tls(void) {
    (void)pthread_once(&g_tls_once, eulvgl_init_tls);
    eulvgl_tls_t *t = (eulvgl_tls_t *)pthread_getspecific(g_tls_key);
    if (!t) {
        t = (eulvgl_tls_t *)calloc(1, sizeof(eulvgl_tls_t));
        if (!t) {
            return NULL;
        }
        (void)pthread_setspecific(g_tls_key, t);
    }
    return t;
}
#endif

static void eulvgl_set_error(const char *fmt, ...) {
    eulvgl_tls_t *t = eulvgl_tls();
    if (!t) {
        return;
    }
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(t->err, sizeof(t->err), fmt, ap);
    va_end(ap);
}

static void eulvgl_clear_error(void) {
    eulvgl_tls_t *t = eulvgl_tls();
    if (t) {
        t->err[0] = '\0';
    }
}

/* ============================================================================
 * Thread-safe wake lock & runtime state (RISK-061)
 * ============================================================================ */

#if defined(_WIN32)
static SRWLOCK g_wake_lock = SRWLOCK_INIT;
#define WAKE_LOCK()   AcquireSRWLockExclusive(&g_wake_lock)
#define WAKE_UNLOCK() ReleaseSRWLockExclusive(&g_wake_lock)
#else
static pthread_mutex_t g_wake_lock = PTHREAD_MUTEX_INITIALIZER;
#define WAKE_LOCK()   pthread_mutex_lock(&g_wake_lock)
#define WAKE_UNLOCK() pthread_mutex_unlock(&g_wake_lock)
#endif

static atomic_int g_running = 0;
static uint32_t   g_wake_event_type = 0;

/* ============================================================================
 * Event bindings & polled event queue (main thread only)
 * ============================================================================ */

typedef struct eulvgl_ev_reg {
    int                   id;
    lv_obj_t             *obj;
    lv_event_dsc_t       *dsc;
    int                   event_code;
    eulvgl_event_cb       cb;
    uintptr_t             user_data;
    bool                  use_queue;
    bool                  active;
    struct eulvgl_ev_reg *next;
} eulvgl_ev_reg_t;

typedef struct {
    uintptr_t obj;
    int       code;
    uintptr_t tag;
} eulvgl_queued_ev_t;

typedef struct {
    int32_t *col_dsc;
    int32_t *row_dsc;
} eulvgl_grid_data_t;

typedef struct {
    uint32_t key;
    bool     pressed;
} eulvgl_key_ev_t;

/* ============================================================================
 * Main-thread SDL3 + LVGL state
 * ============================================================================ */

typedef struct {
    uint32_t dark;
    uint32_t bg;
    uint32_t surface;
    uint32_t surface_alt;
    uint32_t hover;
    uint32_t pressed;
    uint32_t border;
    uint32_t text;
    uint32_t muted;
    uint32_t primary;
    uint32_t primary_hover;
    uint32_t secondary;
    uint32_t primary_text;
    uint32_t radius;
    uint32_t border_width;
    uint32_t pad;
    uint32_t font_size;
} eulvgl_theme_cfg_t;

typedef struct eulvgl_code_ed {
    lv_obj_t              *root;
    lv_obj_t              *gutter;
    lv_obj_t              *gutter_lbl;
    lv_obj_t              *ta;
    int                    line_count;
    int                    font_size;
    int                    readonly;
    struct eulvgl_code_ed *next;
} eulvgl_code_ed_t;

typedef struct {
    SDL_Window         *window;
    SDL_Renderer       *renderer;
    SDL_Texture        *texture;
    SDL_WindowID        window_id;
    SDL_ThreadID        main_thread_id;
    lv_display_t       *disp;
    lv_indev_t         *mouse_indev;
    lv_indev_t         *keypad_indev;
    lv_group_t         *default_group;
    uint32_t           *fb;
    int                 width;
    int                 height;
    int                 resize_mode;
    bool                in_resize;
    bool                watch_registered;
    int32_t             mouse_x;
    int32_t             mouse_y;
    int16_t             wheel_diff;
    bool                mouse_pressed;
    bool                lvgl_inited;
    bool                sdl_inited;
    bool                dirty;

    /* Reusable desktop theme & styles (updated in-place — zero leaks on theme switch). */
    eulvgl_theme_cfg_t  theme_cfg;
    lv_theme_t         *custom_theme;
    bool                styles_inited;
    lv_style_t          st_scr;
    lv_style_t          st_btn;
    lv_style_t          st_btn_hover;
    lv_style_t          st_btn_pressed;
    lv_style_t          st_btn_focused;
    lv_style_t          st_btn_disabled;
    lv_style_t          st_input;
    lv_style_t          st_input_focused;
    lv_style_t          st_label;
    lv_style_t          st_bar_bg;
    lv_style_t          st_indicator;
    lv_style_t          st_knob;
    lv_style_t          st_cb_ind;
    lv_style_t          st_cb_checked;
    lv_style_t          st_table_cell;

    /* Native OS Unicode / CJK / Monospace TinyTTF fonts (shared byte buffers). */
    uint8_t            *font_ui_buf;
    size_t              font_ui_size;
    uint8_t            *font_cjk_buf;
    size_t              font_cjk_size;
    uint8_t            *font_mono_buf;
    size_t              font_mono_size;
    lv_font_t          *font_ui[EULVGL_FONT_SLOT_CNT];
    lv_font_t          *font_cjk[EULVGL_FONT_SLOT_CNT];
    lv_font_t          *font_mono[EULVGL_FONT_SLOT_CNT];

    eulvgl_code_ed_t   *code_eds;

    eulvgl_key_ev_t     key_q[EULVGL_KEY_Q_SIZE];
    int                 key_q_head;
    int                 key_q_tail;

    eulvgl_ev_reg_t    *ev_regs;
    int                 next_ev_reg_id;

    eulvgl_queued_ev_t  ev_q[EULVGL_EV_Q_SIZE];
    int                 ev_q_head;
    int                 ev_q_tail;
    eulvgl_queued_ev_t  last_ev;
} eulvgl_state_t;

static eulvgl_state_t g_state;
static char g_lvgl_ver_buf[32];

/* ============================================================================
 * Mapping helpers
 * ============================================================================ */

static lv_event_code_t map_event_to_lv(int code) {
    switch (code) {
        case EULVGL_EVENT_PRESSED:       return LV_EVENT_PRESSED;
        case EULVGL_EVENT_RELEASED:      return LV_EVENT_RELEASED;
        case EULVGL_EVENT_CLICKED:       return LV_EVENT_CLICKED;
        case EULVGL_EVENT_LONG_PRESSED:  return LV_EVENT_LONG_PRESSED;
        case EULVGL_EVENT_VALUE_CHANGED: return LV_EVENT_VALUE_CHANGED;
        case EULVGL_EVENT_READY:         return LV_EVENT_READY;
        case EULVGL_EVENT_CANCEL:        return LV_EVENT_CANCEL;
        case EULVGL_EVENT_FOCUSED:       return LV_EVENT_FOCUSED;
        case EULVGL_EVENT_DEFOCUSED:     return LV_EVENT_DEFOCUSED;
        case EULVGL_EVENT_DELETE:        return LV_EVENT_DELETE;
        default:                         return LV_EVENT_ALL;
    }
}

static int map_event_from_lv(lv_event_code_t code) {
    switch (code) {
        case LV_EVENT_PRESSED:       return EULVGL_EVENT_PRESSED;
        case LV_EVENT_RELEASED:      return EULVGL_EVENT_RELEASED;
        case LV_EVENT_CLICKED:       return EULVGL_EVENT_CLICKED;
        case LV_EVENT_LONG_PRESSED:  return EULVGL_EVENT_LONG_PRESSED;
        case LV_EVENT_VALUE_CHANGED: return EULVGL_EVENT_VALUE_CHANGED;
        case LV_EVENT_READY:         return EULVGL_EVENT_READY;
        case LV_EVENT_CANCEL:        return EULVGL_EVENT_CANCEL;
        case LV_EVENT_FOCUSED:       return EULVGL_EVENT_FOCUSED;
        case LV_EVENT_DEFOCUSED:     return EULVGL_EVENT_DEFOCUSED;
        case LV_EVENT_DELETE:        return EULVGL_EVENT_DELETE;
        default:                     return -1;
    }
}

static lv_flex_align_t map_flex_align(int a) {
    switch (a) {
        case EULVGL_FLEX_ALIGN_END:           return LV_FLEX_ALIGN_END;
        case EULVGL_FLEX_ALIGN_CENTER:        return LV_FLEX_ALIGN_CENTER;
        case EULVGL_FLEX_ALIGN_SPACE_EVENLY:  return LV_FLEX_ALIGN_SPACE_EVENLY;
        case EULVGL_FLEX_ALIGN_SPACE_AROUND:  return LV_FLEX_ALIGN_SPACE_AROUND;
        case EULVGL_FLEX_ALIGN_SPACE_BETWEEN: return LV_FLEX_ALIGN_SPACE_BETWEEN;
        default:                              return LV_FLEX_ALIGN_START;
    }
}

static lv_grid_align_t map_grid_align(int a) {
    switch (a) {
        case EULVGL_GRID_ALIGN_CENTER:        return LV_GRID_ALIGN_CENTER;
        case EULVGL_GRID_ALIGN_END:           return LV_GRID_ALIGN_END;
        case EULVGL_GRID_ALIGN_STRETCH:       return LV_GRID_ALIGN_STRETCH;
        case EULVGL_GRID_ALIGN_SPACE_EVENLY:  return LV_GRID_ALIGN_SPACE_EVENLY;
        case EULVGL_GRID_ALIGN_SPACE_AROUND:  return LV_GRID_ALIGN_SPACE_AROUND;
        case EULVGL_GRID_ALIGN_SPACE_BETWEEN: return LV_GRID_ALIGN_SPACE_BETWEEN;
        default:                              return LV_GRID_ALIGN_START;
    }
}

static lv_align_t map_align(int a) {
    switch (a) {
        case EULVGL_ALIGN_TOP_LEFT:     return LV_ALIGN_TOP_LEFT;
        case EULVGL_ALIGN_TOP_MID:      return LV_ALIGN_TOP_MID;
        case EULVGL_ALIGN_TOP_RIGHT:    return LV_ALIGN_TOP_RIGHT;
        case EULVGL_ALIGN_BOTTOM_LEFT:  return LV_ALIGN_BOTTOM_LEFT;
        case EULVGL_ALIGN_BOTTOM_MID:   return LV_ALIGN_BOTTOM_MID;
        case EULVGL_ALIGN_BOTTOM_RIGHT: return LV_ALIGN_BOTTOM_RIGHT;
        case EULVGL_ALIGN_LEFT_MID:     return LV_ALIGN_LEFT_MID;
        case EULVGL_ALIGN_RIGHT_MID:    return LV_ALIGN_RIGHT_MID;
        case EULVGL_ALIGN_CENTER:       return LV_ALIGN_CENTER;
        default:                        return LV_ALIGN_DEFAULT;
    }
}

static const int k_font_sizes[EULVGL_FONT_SLOT_CNT] = {12, 14, 16, 18, 20, 24};

static int font_slot_for_px(int px) {
    if (px <= 12) return 0;
    if (px <= 14) return 1;
    if (px <= 16) return 2;
    if (px <= 18) return 3;
    if (px <= 20) return 4;
    return 5;
}

static const lv_font_t *montserrat_for_slot(int slot) {
    switch (slot) {
        case 0:  return &lv_font_montserrat_12;
        case 1:  return &lv_font_montserrat_14;
        case 2:  return &lv_font_montserrat_16;
        case 3:  return &lv_font_montserrat_18;
        case 4:  return &lv_font_montserrat_20;
        default: return &lv_font_montserrat_24;
    }
}

static uint8_t *load_file_capped(const char *path, size_t *out_size, size_t max_bytes) {
    if (!path || path[0] == '\0' || !out_size) {
        return NULL;
    }
    *out_size = 0;
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        return NULL;
    }
    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return NULL;
    }
    long len = ftell(fp);
    if (len <= 0 || (size_t)len > max_bytes) {
        fclose(fp);
        return NULL;
    }
    if (fseek(fp, 0, SEEK_SET) != 0) {
        fclose(fp);
        return NULL;
    }
    uint8_t *buf = (uint8_t *)malloc((size_t)len);
    if (!buf) {
        fclose(fp);
        return NULL;
    }
    size_t got = fread(buf, 1, (size_t)len, fp);
    fclose(fp);
    if (got != (size_t)len) {
        free(buf);
        return NULL;
    }
    *out_size = got;
    return buf;
}

static uint8_t *load_first_font_file(const char *env_name,
                                     const char *const *candidates,
                                     size_t count,
                                     size_t *out_size) {
    if (env_name) {
        const char *env = getenv(env_name);
        if (env && env[0] != '\0') {
            uint8_t *b = load_file_capped(env, out_size, EULVGL_MAX_FONT_BYTES);
            if (b) {
                return b;
            }
        }
    }
#if defined(_WIN32)
    char win_dir[MAX_PATH];
    UINT n = GetWindowsDirectoryA(win_dir, MAX_PATH);
    if (n > 0 && n < MAX_PATH - 40) {
        for (size_t i = 0; i < count; i++) {
            char full[MAX_PATH];
            int w = snprintf(full, sizeof(full), "%s\\Fonts\\%s", win_dir, candidates[i]);
            if (w > 0 && (size_t)w < sizeof(full)) {
                uint8_t *b = load_file_capped(full, out_size, EULVGL_MAX_FONT_BYTES);
                if (b) {
                    return b;
                }
            }
        }
    }
#else
    for (size_t i = 0; i < count; i++) {
        uint8_t *b = load_file_capped(candidates[i], out_size, EULVGL_MAX_FONT_BYTES);
        if (b) {
            return b;
        }
    }
#endif
    return NULL;
}

static void eulvgl_fonts_init(void) {
#if LV_USE_TINY_TTF
#if defined(_WIN32)
    static const char *const k_ui_candidates[] = {
        "segoeui.ttf", "arial.ttf", "calibri.ttf", "tahoma.ttf", "verdana.ttf"
    };
    static const char *const k_cjk_candidates[] = {
        "msyh.ttc", "msgothic.ttc", "meiryo.ttc", "malgun.ttf", "simhei.ttf", "simsun.ttc"
    };
    static const char *const k_mono_candidates[] = {
        "consola.ttf", "lucon.ttf", "cour.ttf"
    };
#else
    static const char *const k_ui_candidates[] = {
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
        "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
        "/usr/share/fonts/truetype/ubuntu/Ubuntu-R.ttf",
        "/usr/share/fonts/TTF/DejaVuSans.ttf",
        "/usr/share/fonts/dejavu/DejaVuSans.ttf"
    };
    static const char *const k_cjk_candidates[] = {
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
        "/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc",
        "/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf",
        "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"
    };
    static const char *const k_mono_candidates[] = {
        "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf",
        "/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf",
        "/usr/share/fonts/TTF/DejaVuSansMono.ttf",
        "/usr/share/fonts/dejavu/DejaVuSansMono.ttf"
    };
#endif

    g_state.font_ui_buf = load_first_font_file(
        "EULVGL_FONT_PATH", k_ui_candidates,
        sizeof(k_ui_candidates) / sizeof(k_ui_candidates[0]),
        &g_state.font_ui_size
    );
    g_state.font_cjk_buf = load_first_font_file(
        "EULVGL_CJK_FONT_PATH", k_cjk_candidates,
        sizeof(k_cjk_candidates) / sizeof(k_cjk_candidates[0]),
        &g_state.font_cjk_size
    );
    g_state.font_mono_buf = load_first_font_file(
        "EULVGL_MONO_FONT_PATH", k_mono_candidates,
        sizeof(k_mono_candidates) / sizeof(k_mono_candidates[0]),
        &g_state.font_mono_size
    );

    for (int i = 0; i < EULVGL_FONT_SLOT_CNT; i++) {
        const lv_font_t *mont = montserrat_for_slot(i);
        const lv_font_t *fb = mont;

        if (g_state.font_cjk_buf) {
            lv_font_t *fc = lv_tiny_ttf_create_data(
                g_state.font_cjk_buf, g_state.font_cjk_size, k_font_sizes[i]
            );
            if (fc) {
                fc->fallback = mont;
                g_state.font_cjk[i] = fc;
                fb = fc;
            }
        }
        if (g_state.font_ui_buf) {
            lv_font_t *fu = lv_tiny_ttf_create_data(
                g_state.font_ui_buf, g_state.font_ui_size, k_font_sizes[i]
            );
            if (fu) {
                fu->fallback = fb;
                g_state.font_ui[i] = fu;
            }
        }
        if (g_state.font_mono_buf) {
            lv_font_t *fm = lv_tiny_ttf_create_data(
                g_state.font_mono_buf, g_state.font_mono_size, k_font_sizes[i]
            );
            if (fm) {
                fm->fallback = fb;
                g_state.font_mono[i] = fm;
            }
        }
    }
#endif
}

static void eulvgl_fonts_destroy_lvgl(void) {
#if LV_USE_TINY_TTF
    for (int i = 0; i < EULVGL_FONT_SLOT_CNT; i++) {
        if (g_state.font_ui[i]) {
            lv_tiny_ttf_destroy(g_state.font_ui[i]);
            g_state.font_ui[i] = NULL;
        }
        if (g_state.font_cjk[i]) {
            lv_tiny_ttf_destroy(g_state.font_cjk[i]);
            g_state.font_cjk[i] = NULL;
        }
        if (g_state.font_mono[i]) {
            lv_tiny_ttf_destroy(g_state.font_mono[i]);
            g_state.font_mono[i] = NULL;
        }
    }
#endif
}

static void eulvgl_fonts_free_buffers(void) {
    free(g_state.font_ui_buf);
    g_state.font_ui_buf = NULL;
    g_state.font_ui_size = 0;
    free(g_state.font_cjk_buf);
    g_state.font_cjk_buf = NULL;
    g_state.font_cjk_size = 0;
    free(g_state.font_mono_buf);
    g_state.font_mono_buf = NULL;
    g_state.font_mono_size = 0;
}

static const lv_font_t *pick_font(int px) {
    int slot = font_slot_for_px(px);
    if (g_state.font_ui[slot]) {
        return g_state.font_ui[slot];
    }
    return montserrat_for_slot(slot);
}

static const lv_font_t *pick_mono_font(int px) {
    int slot = font_slot_for_px(px);
    if (g_state.font_mono[slot]) {
        return g_state.font_mono[slot];
    }
#if defined(LV_FONT_UNSCII_16) && LV_FONT_UNSCII_16
    if (px <= 16) {
        return &lv_font_unscii_16;
    }
#endif
    return pick_font(px);
}

static lv_obj_t *resolve_parent(uintptr_t parent) {
    return parent ? (lv_obj_t *)parent : lv_screen_active();
}

static lv_obj_t *find_button_label(lv_obj_t *btn) {
    if (!btn) {
        return NULL;
    }
    uint32_t cnt = lv_obj_get_child_count(btn);
    for (uint32_t i = 0; i < cnt; i++) {
        lv_obj_t *child = lv_obj_get_child(btn, (int32_t)i);
        if (child && lv_obj_check_type(child, &lv_label_class)) {
            return child;
        }
    }
    return NULL;
}

static void key_q_push(uint32_t key, bool pressed) {
    int next = (g_state.key_q_head + 1) % EULVGL_KEY_Q_SIZE;
    if (next == g_state.key_q_tail) {
        return; /* queue full, drop oldest-safe */
    }
    g_state.key_q[g_state.key_q_head].key = key;
    g_state.key_q[g_state.key_q_head].pressed = pressed;
    g_state.key_q_head = next;
}

static void ev_q_push(uintptr_t obj, int code, uintptr_t tag) {
    int next = (g_state.ev_q_head + 1) % EULVGL_EV_Q_SIZE;
    if (next == g_state.ev_q_tail) {
        /* Drop oldest event to keep newest UI interactions responsive. */
        g_state.ev_q_tail = (g_state.ev_q_tail + 1) % EULVGL_EV_Q_SIZE;
    }
    g_state.ev_q[g_state.ev_q_head].obj = obj;
    g_state.ev_q[g_state.ev_q_head].code = code;
    g_state.ev_q[g_state.ev_q_head].tag = tag;
    g_state.ev_q_head = next;
}

/* ============================================================================
 * LVGL callbacks (main thread only)
 * ============================================================================ */

static uint32_t eulvgl_tick_get(void) {
    return (uint32_t)SDL_GetTicks();
}

static void eulvgl_flush_cb(lv_display_t *disp, const lv_area_t *area, uint8_t *px_map) {
    if (!g_state.fb || !area || !px_map) {
        lv_display_flush_ready(disp);
        return;
    }

    /*
     * In LV_DISPLAY_RENDER_MODE_DIRECT, LVGL renders directly into g_state.fb
     * at screen coordinates (area->x1, area->y1) with stride g_state.width.
     * Never self-copy px_map using area width as stride — that overwrites
     * dirty sub-rectangles with sheared/black pixels from the top-left corner.
     */
    if (px_map != (uint8_t *)g_state.fb) {
        const int32_t w = lv_area_get_width(area);
        const int32_t h = lv_area_get_height(area);
        const uint32_t *src = (const uint32_t *)px_map;

        for (int32_t y = 0; y < h; y++) {
            int32_t dy = area->y1 + y;
            if (dy < 0 || dy >= g_state.height) {
                continue;
            }
            int32_t x0 = area->x1 < 0 ? 0 : area->x1;
            int32_t x1 = area->x2 >= g_state.width ? g_state.width - 1 : area->x2;
            if (x1 < x0) {
                continue;
            }
            int32_t copy_w = x1 - x0 + 1;
            int32_t src_off = x0 - area->x1;
            memcpy(&g_state.fb[(size_t)dy * (size_t)g_state.width + (size_t)x0],
                   &src[(size_t)y * (size_t)w + (size_t)src_off],
                   (size_t)copy_w * sizeof(uint32_t));
        }
    }

    if (lv_display_flush_is_last(disp)) {
        g_state.dirty = true;
    }
    lv_display_flush_ready(disp);
}

static void eulvgl_mouse_read_cb(lv_indev_t *indev, lv_indev_data_t *data) {
    (void)indev;
    data->point.x = g_state.mouse_x;
    data->point.y = g_state.mouse_y;
    data->enc_diff = g_state.wheel_diff;
    g_state.wheel_diff = 0;
    data->state = g_state.mouse_pressed ? LV_INDEV_STATE_PRESSED : LV_INDEV_STATE_RELEASED;
}

static void eulvgl_keypad_read_cb(lv_indev_t *indev, lv_indev_data_t *data) {
    (void)indev;
    if (g_state.key_q_tail != g_state.key_q_head) {
        eulvgl_key_ev_t ev = g_state.key_q[g_state.key_q_tail];
        g_state.key_q_tail = (g_state.key_q_tail + 1) % EULVGL_KEY_Q_SIZE;
        data->key = ev.key;
        data->state = ev.pressed ? LV_INDEV_STATE_PRESSED : LV_INDEV_STATE_RELEASED;
        data->continue_reading = (g_state.key_q_tail != g_state.key_q_head);
    } else {
        data->state = LV_INDEV_STATE_RELEASED;
        data->continue_reading = false;
    }
}

static void eulvgl_grid_delete_cb(lv_event_t *e) {
    eulvgl_grid_data_t *gd = (eulvgl_grid_data_t *)lv_event_get_user_data(e);
    if (gd) {
        free(gd->col_dsc);
        free(gd->row_dsc);
        free(gd);
    }
}

static void eulvgl_remove_ev_reg_node(eulvgl_ev_reg_t *target) {
    eulvgl_ev_reg_t **cur = &g_state.ev_regs;
    while (*cur) {
        if (*cur == target) {
            *cur = target->next;
            free(target);
            return;
        }
        cur = &(*cur)->next;
    }
}

static void eulvgl_event_trampoline(lv_event_t *e) {
    eulvgl_ev_reg_t *reg = (eulvgl_ev_reg_t *)lv_event_get_user_data(e);
    if (!reg || !reg->active) {
        return;
    }
    lv_event_code_t lv_code = lv_event_get_code(e);
    int mapped = map_event_from_lv(lv_code);

    if (reg->event_code == EULVGL_EVENT_ALL || map_event_to_lv(reg->event_code) == lv_code) {
        int out_code = (mapped >= 0) ? mapped : (int)lv_code;
        if (reg->use_queue) {
            ev_q_push((uintptr_t)reg->obj, out_code, reg->user_data);
        } else if (reg->cb) {
            reg->cb((uintptr_t)reg->obj, out_code, reg->user_data);
        }
    }

    if (lv_code == LV_EVENT_DELETE) {
        reg->active = false;
        eulvgl_remove_ev_reg_node(reg);
    }
}

static void eulvgl_present(void) {
    if (!g_state.dirty || !g_state.fb) {
        return;
    }
    g_state.dirty = false;
    if (g_state.renderer && g_state.texture) {
        SDL_UpdateTexture(g_state.texture, NULL, g_state.fb, g_state.width * (int)sizeof(uint32_t));
        SDL_RenderClear(g_state.renderer);
        SDL_RenderTexture(g_state.renderer, g_state.texture, NULL, NULL);
        SDL_RenderPresent(g_state.renderer);
    }
}

static int eulvgl_recreate_framebuffer(int width, int height) {
    if (width <= 0 || height <= 0) {
        return -1;
    }
    uint32_t *new_fb = (uint32_t *)calloc((size_t)width * (size_t)height, sizeof(uint32_t));
    if (!new_fb) {
        eulvgl_set_error("out of memory allocating %dx%d framebuffer", width, height);
        return -1;
    }
    SDL_Texture *new_tex = NULL;
    if (g_state.renderer) {
        new_tex = SDL_CreateTexture(
            g_state.renderer,
            SDL_PIXELFORMAT_XRGB8888,
            SDL_TEXTUREACCESS_STREAMING,
            width,
            height
        );
        if (!new_tex) {
            free(new_fb);
            eulvgl_set_error("SDL_CreateTexture failed: %s", SDL_GetError());
            return -1;
        }
    }
    if (g_state.texture) {
        SDL_DestroyTexture(g_state.texture);
    }
    free(g_state.fb);
    g_state.texture = new_tex;
    g_state.fb = new_fb;
    g_state.width = width;
    g_state.height = height;
    g_state.dirty = true;
    return 0;
}

static uint32_t map_sdl_key(SDL_Keycode key) {
    switch (key) {
        case SDLK_RETURN:
        case SDLK_KP_ENTER: return LV_KEY_ENTER;
        case SDLK_BACKSPACE: return LV_KEY_BACKSPACE;
        case SDLK_DELETE:    return LV_KEY_DEL;
        case SDLK_ESCAPE:    return LV_KEY_ESC;
        case SDLK_LEFT:      return LV_KEY_LEFT;
        case SDLK_RIGHT:     return LV_KEY_RIGHT;
        case SDLK_UP:        return LV_KEY_UP;
        case SDLK_DOWN:      return LV_KEY_DOWN;
        case SDLK_HOME:      return LV_KEY_HOME;
        case SDLK_END:       return LV_KEY_END;
        case SDLK_TAB:       return LV_KEY_NEXT;
        default:             return 0;
    }
}

static void eulvgl_handle_event(const SDL_Event *ev) {
    switch (ev->type) {
        case SDL_EVENT_QUIT:
        case SDL_EVENT_WINDOW_CLOSE_REQUESTED:
            WAKE_LOCK();
            atomic_store_explicit(&g_running, 0, memory_order_release);
            WAKE_UNLOCK();
            break;

        case SDL_EVENT_MOUSE_MOTION:
            g_state.mouse_x = (int32_t)ev->motion.x;
            g_state.mouse_y = (int32_t)ev->motion.y;
            break;

        case SDL_EVENT_MOUSE_BUTTON_DOWN:
            if (ev->button.button == SDL_BUTTON_LEFT) {
                g_state.mouse_x = (int32_t)ev->button.x;
                g_state.mouse_y = (int32_t)ev->button.y;
                g_state.mouse_pressed = true;
            }
            break;

        case SDL_EVENT_MOUSE_BUTTON_UP:
            if (ev->button.button == SDL_BUTTON_LEFT) {
                g_state.mouse_x = (int32_t)ev->button.x;
                g_state.mouse_y = (int32_t)ev->button.y;
                g_state.mouse_pressed = false;
            }
            break;

        case SDL_EVENT_MOUSE_WHEEL:
            if (ev->wheel.y > 0.0f) {
                g_state.wheel_diff -= 1;
            } else if (ev->wheel.y < 0.0f) {
                g_state.wheel_diff += 1;
            }
            break;

        case SDL_EVENT_KEY_DOWN: {
            if (ev->key.key == SDLK_TAB && (ev->key.mod & SDL_KMOD_SHIFT)) {
                key_q_push(LV_KEY_PREV, true);
                key_q_push(LV_KEY_PREV, false);
                break;
            }
            uint32_t lk = map_sdl_key(ev->key.key);
            if (lk != 0) {
                key_q_push(lk, true);
            }
            break;
        }

        case SDL_EVENT_KEY_UP: {
            uint32_t lk = map_sdl_key(ev->key.key);
            if (lk != 0) {
                key_q_push(lk, false);
            }
            break;
        }

        case SDL_EVENT_TEXT_INPUT:
            if (ev->text.text) {
                const unsigned char *p = (const unsigned char *)ev->text.text;
                while (*p) {
                    /* LVGL lv_textarea_add_char() treats the uint32_t as raw UTF-8 bytes
                     * in memory (null-terminated), NOT a decoded Unicode scalar value. */
                    uint32_t utf8_key = 0;
                    unsigned char b0 = p[0];
                    if (b0 < 0x80U) {
                        if (b0 < 0x20U || b0 == 0x7FU) {
                            p += 1;
                            continue;
                        }
                        utf8_key = (uint32_t)b0;
                        p += 1;
                    } else if ((b0 & 0xE0U) == 0xC0U && (p[1] & 0xC0U) == 0x80U) {
                        utf8_key = (uint32_t)b0 | ((uint32_t)p[1] << 8);
                        p += 2;
                    } else if ((b0 & 0xF0U) == 0xE0U && (p[1] & 0xC0U) == 0x80U && (p[2] & 0xC0U) == 0x80U) {
                        utf8_key = (uint32_t)b0 | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16);
                        p += 3;
                    } else if ((b0 & 0xF8U) == 0xF0U && (p[1] & 0xC0U) == 0x80U
                               && (p[2] & 0xC0U) == 0x80U && (p[3] & 0xC0U) == 0x80U) {
                        utf8_key = (uint32_t)b0 | ((uint32_t)p[1] << 8)
                                 | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
                        p += 4;
                    } else {
                        p += 1;
                        continue;
                    }
                    key_q_push(utf8_key, true);
                    key_q_push(utf8_key, false);
                }
            }
            break;

        case SDL_EVENT_WINDOW_RESIZED:
        case SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED: {
            int nw = ev->window.data1;
            int nh = ev->window.data2;
            if (nw > 0 && nh > 0 && (nw != g_state.width || nh != g_state.height)) {
                if (eulvgl_recreate_framebuffer(nw, nh) == 0 && g_state.disp) {
                    lv_display_set_resolution(g_state.disp, nw, nh);
                    lv_display_set_buffers(
                        g_state.disp,
                        g_state.fb,
                        NULL,
                        (uint32_t)((size_t)nw * (size_t)nh * sizeof(uint32_t)),
                        LV_DISPLAY_RENDER_MODE_DIRECT
                    );
                    lv_obj_invalidate(lv_screen_active());
                }
            }
            break;
        }

        default:
            break;
    }
}

/* ============================================================================
 * Live resize event watch (runs during Windows modal WM_SIZING loop)
 * ============================================================================ */

static bool SDLCALL eulvgl_event_watch(void *userdata, SDL_Event *ev) {
    (void)userdata;
    if (!ev || g_state.resize_mode != EULVGL_RESIZE_REALTIME) {
        return true;
    }
    if (!atomic_load_explicit(&g_running, memory_order_acquire) || g_state.in_resize) {
        return true;
    }
    if (!g_state.window || !g_state.disp || SDL_GetCurrentThreadID() != g_state.main_thread_id) {
        return true;
    }
    if (ev->type == SDL_EVENT_WINDOW_RESIZED || ev->type == SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED) {
        if (ev->window.windowID != g_state.window_id) {
            return true;
        }
        int nw = ev->window.data1;
        int nh = ev->window.data2;
        if (nw > 0 && nh > 0 && (nw != g_state.width || nh != g_state.height)) {
            g_state.in_resize = true;
            if (eulvgl_recreate_framebuffer(nw, nh) == 0) {
                lv_display_set_resolution(g_state.disp, nw, nh);
                lv_display_set_buffers(
                    g_state.disp,
                    g_state.fb,
                    NULL,
                    (uint32_t)((size_t)nw * (size_t)nh * sizeof(uint32_t)),
                    LV_DISPLAY_RENDER_MODE_DIRECT
                );
                lv_obj_invalidate(lv_screen_active());
                lv_refr_now(g_state.disp);
                eulvgl_present();
            }
            g_state.in_resize = false;
        }
    } else if (ev->type == SDL_EVENT_WINDOW_EXPOSED) {
        if (ev->window.windowID == g_state.window_id && g_state.fb) {
            g_state.in_resize = true;
            g_state.dirty = true;
            eulvgl_present();
            g_state.in_resize = false;
        }
    }
    return true;
}

/* ============================================================================
 * Desktop theme engine (built-in presets + token overrides, zero allocations)
 * ============================================================================ */

static void eulvgl_load_preset_cfg(int preset_id, int dark_mode) {
    int p = preset_id;
    if (p == EULVGL_THEME_AUTO) {
#if defined(_WIN32)
        p = EULVGL_THEME_FLUENT;
#else
        p = EULVGL_THEME_ADWAITA;
#endif
    }
    bool d = (dark_mode != 0);
    eulvgl_theme_cfg_t *c = &g_state.theme_cfg;
    c->dark = d ? 1U : 0U;
    c->font_size = 14U;
    c->border_width = 1U;
    c->pad = 10U;

    switch (p) {
        case EULVGL_THEME_FLUENT:
            c->radius = 6U;
            if (d) {
                c->bg = 0x202020U; c->surface = 0x2C2C2CU; c->surface_alt = 0x323232U;
                c->hover = 0x3A3A3AU; c->pressed = 0x282828U; c->border = 0x454545U;
                c->text = 0xFFFFFFU; c->muted = 0xA0A0A0U;
                c->primary = 0x60CDFFU; c->primary_hover = 0x4CC2FFU;
                c->secondary = 0x60CDFFU; c->primary_text = 0x000000U;
            } else {
                c->bg = 0xF3F3F3U; c->surface = 0xFFFFFFU; c->surface_alt = 0xFBFBFBU;
                c->hover = 0xEDEDEDU; c->pressed = 0xE2E2E2U; c->border = 0xDCDCDCU;
                c->text = 0x1A1A1AU; c->muted = 0x616161U;
                c->primary = 0x0067C0U; c->primary_hover = 0x1975C5U;
                c->secondary = 0x0067C0U; c->primary_text = 0xFFFFFFU;
            }
            break;

        case EULVGL_THEME_ADWAITA:
            c->radius = 8U;
            if (d) {
                c->bg = 0x242424U; c->surface = 0x303030U; c->surface_alt = 0x383838U;
                c->hover = 0x454545U; c->pressed = 0x2A2A2AU; c->border = 0x4A4A4AU;
                c->text = 0xFFFFFFU; c->muted = 0x9A9996U;
                c->primary = 0x3584E4U; c->primary_hover = 0x4A90E8U;
                c->secondary = 0x26A269U; c->primary_text = 0xFFFFFFU;
            } else {
                c->bg = 0xFAFAFAU; c->surface = 0xFFFFFFU; c->surface_alt = 0xEBEBEBU;
                c->hover = 0xE0E0E0U; c->pressed = 0xD0D0D0U; c->border = 0xD6D6D6U;
                c->text = 0x241F31U; c->muted = 0x5E5C64U;
                c->primary = 0x3584E4U; c->primary_hover = 0x2B74CFU;
                c->secondary = 0x26A269U; c->primary_text = 0xFFFFFFU;
            }
            break;

        case EULVGL_THEME_NORD:
            c->radius = 6U;
            if (d) {
                c->bg = 0x2E3440U; c->surface = 0x3B4252U; c->surface_alt = 0x434C5EU;
                c->hover = 0x4C566AU; c->pressed = 0x2E3440U; c->border = 0x4C566AU;
                c->text = 0xECEFF4U; c->muted = 0x9BA6B8U;
                c->primary = 0x88C0D0U; c->primary_hover = 0x8FBCBBU;
                c->secondary = 0xA3BE8CU; c->primary_text = 0x2E3440U;
            } else {
                c->bg = 0xECEFF4U; c->surface = 0xFFFFFFU; c->surface_alt = 0xE5E9F0U;
                c->hover = 0xD8DEE9U; c->pressed = 0xC9D1DFU; c->border = 0xD0D7E2U;
                c->text = 0x2E3440U; c->muted = 0x4C566AU;
                c->primary = 0x5E81ACU; c->primary_hover = 0x4C709BU;
                c->secondary = 0x81A1C1U; c->primary_text = 0xFFFFFFU;
            }
            break;

        case EULVGL_THEME_DRACULA:
            c->radius = 8U;
            if (d) {
                c->bg = 0x282A36U; c->surface = 0x343746U; c->surface_alt = 0x44475AU;
                c->hover = 0x50546BU; c->pressed = 0x21222CU; c->border = 0x6272A4U;
                c->text = 0xF8F8F2U; c->muted = 0xA6ACCDU;
                c->primary = 0xBD93F9U; c->primary_hover = 0xCAA9FAU;
                c->secondary = 0x50FA7BU; c->primary_text = 0x282A36U;
            } else {
                c->bg = 0xF8F8F2U; c->surface = 0xFFFFFFU; c->surface_alt = 0xECEBE4U;
                c->hover = 0xE0DFD6U; c->pressed = 0xD2D1C6U; c->border = 0xBDBCC7U;
                c->text = 0x282A36U; c->muted = 0x6272A4U;
                c->primary = 0x7C4DFFU; c->primary_hover = 0x6938F5U;
                c->secondary = 0x2E9E5BU; c->primary_text = 0xFFFFFFU;
            }
            break;

        default: /* EULVGL_THEME_DEFAULT */
            c->radius = 8U;
            if (d) {
                c->bg = 0x181B22U; c->surface = 0x232833U; c->surface_alt = 0x2B3240U;
                c->hover = 0x353E50U; c->pressed = 0x1E232DU; c->border = 0x343B4AU;
                c->text = 0xE6EAF2U; c->muted = 0x9AA4B8U;
                c->primary = 0x3B82F6U; c->primary_hover = 0x60A5FAU;
                c->secondary = 0x10B981U; c->primary_text = 0xFFFFFFU;
            } else {
                c->bg = 0xF4F6FAU; c->surface = 0xFFFFFFU; c->surface_alt = 0xE8ECF4U;
                c->hover = 0xDCE3F0U; c->pressed = 0xCFD8E8U; c->border = 0xCBD5E1U;
                c->text = 0x0F172AU; c->muted = 0x64748BU;
                c->primary = 0x2563EBU; c->primary_hover = 0x1D4ED8U;
                c->secondary = 0x059669U; c->primary_text = 0xFFFFFFU;
            }
            break;
    }
}

static void eulvgl_styles_init(void) {
    if (g_state.styles_inited) {
        return;
    }
    lv_style_init(&g_state.st_scr);
    lv_style_init(&g_state.st_btn);
    lv_style_init(&g_state.st_btn_hover);
    lv_style_init(&g_state.st_btn_pressed);
    lv_style_init(&g_state.st_btn_focused);
    lv_style_init(&g_state.st_btn_disabled);
    lv_style_init(&g_state.st_input);
    lv_style_init(&g_state.st_input_focused);
    lv_style_init(&g_state.st_label);
    lv_style_init(&g_state.st_bar_bg);
    lv_style_init(&g_state.st_indicator);
    lv_style_init(&g_state.st_knob);
    lv_style_init(&g_state.st_cb_ind);
    lv_style_init(&g_state.st_cb_checked);
    lv_style_init(&g_state.st_table_cell);
    g_state.styles_inited = true;
}

static void eulvgl_styles_reset(void) {
    if (!g_state.styles_inited) {
        return;
    }
    lv_style_reset(&g_state.st_scr);
    lv_style_reset(&g_state.st_btn);
    lv_style_reset(&g_state.st_btn_hover);
    lv_style_reset(&g_state.st_btn_pressed);
    lv_style_reset(&g_state.st_btn_focused);
    lv_style_reset(&g_state.st_btn_disabled);
    lv_style_reset(&g_state.st_input);
    lv_style_reset(&g_state.st_input_focused);
    lv_style_reset(&g_state.st_label);
    lv_style_reset(&g_state.st_bar_bg);
    lv_style_reset(&g_state.st_indicator);
    lv_style_reset(&g_state.st_knob);
    lv_style_reset(&g_state.st_cb_ind);
    lv_style_reset(&g_state.st_cb_checked);
    lv_style_reset(&g_state.st_table_cell);
    g_state.styles_inited = false;
}

static void eulvgl_styles_populate(void) {
    const eulvgl_theme_cfg_t *c = &g_state.theme_cfg;
    const lv_font_t *font = pick_font((int)c->font_size);
    int32_t r = (int32_t)c->radius;
    int32_t bw = (int32_t)c->border_width;
    int32_t pad = (int32_t)c->pad;

    eulvgl_styles_init();

    lv_style_set_bg_color(&g_state.st_scr, lv_color_hex(c->bg));
    lv_style_set_bg_opa(&g_state.st_scr, LV_OPA_COVER);
    lv_style_set_text_color(&g_state.st_scr, lv_color_hex(c->text));
    lv_style_set_text_font(&g_state.st_scr, font);

    lv_style_set_text_color(&g_state.st_label, lv_color_hex(c->text));

    lv_style_set_bg_color(&g_state.st_btn, lv_color_hex(c->primary));
    lv_style_set_bg_opa(&g_state.st_btn, LV_OPA_COVER);
    lv_style_set_text_color(&g_state.st_btn, lv_color_hex(c->primary_text));
    lv_style_set_radius(&g_state.st_btn, r);
    lv_style_set_border_width(&g_state.st_btn, bw);
    lv_style_set_border_color(&g_state.st_btn, lv_color_hex(c->border));
    lv_style_set_border_opa(&g_state.st_btn, LV_OPA_30);
    lv_style_set_pad_hor(&g_state.st_btn, pad + 6);
    lv_style_set_pad_ver(&g_state.st_btn, pad - 2 > 4 ? pad - 2 : 4);
    lv_style_set_shadow_width(&g_state.st_btn, 0);

    lv_style_set_bg_color(&g_state.st_btn_hover, lv_color_hex(c->primary_hover));
    lv_style_set_bg_color(&g_state.st_btn_pressed, lv_color_hex(c->pressed));
    lv_style_set_text_color(&g_state.st_btn_pressed, lv_color_hex(c->text));

    lv_style_set_outline_width(&g_state.st_btn_focused, 2);
    lv_style_set_outline_color(&g_state.st_btn_focused, lv_color_hex(c->primary));
    lv_style_set_outline_pad(&g_state.st_btn_focused, 2);
    lv_style_set_outline_opa(&g_state.st_btn_focused, LV_OPA_80);

    lv_style_set_bg_color(&g_state.st_btn_disabled, lv_color_hex(c->surface_alt));
    lv_style_set_text_color(&g_state.st_btn_disabled, lv_color_hex(c->muted));

    lv_style_set_bg_color(&g_state.st_input, lv_color_hex(c->surface));
    lv_style_set_bg_opa(&g_state.st_input, LV_OPA_COVER);
    lv_style_set_text_color(&g_state.st_input, lv_color_hex(c->text));
    lv_style_set_border_width(&g_state.st_input, bw > 0 ? bw : 1);
    lv_style_set_border_color(&g_state.st_input, lv_color_hex(c->border));
    lv_style_set_border_opa(&g_state.st_input, LV_OPA_COVER);
    lv_style_set_radius(&g_state.st_input, r);

    /* Keep border_width identical to st_input so focus never shifts layout! */
    lv_style_set_border_color(&g_state.st_input_focused, lv_color_hex(c->primary));
    lv_style_set_outline_width(&g_state.st_input_focused, 2);
    lv_style_set_outline_color(&g_state.st_input_focused, lv_color_hex(c->primary));
    lv_style_set_outline_pad(&g_state.st_input_focused, 0);
    lv_style_set_outline_opa(&g_state.st_input_focused, LV_OPA_70);

    lv_style_set_bg_color(&g_state.st_bar_bg, lv_color_hex(c->surface_alt));
    lv_style_set_bg_opa(&g_state.st_bar_bg, LV_OPA_COVER);
    lv_style_set_radius(&g_state.st_bar_bg, r > 4 ? r : 4);

    lv_style_set_bg_color(&g_state.st_indicator, lv_color_hex(c->primary));
    lv_style_set_bg_opa(&g_state.st_indicator, LV_OPA_COVER);
    lv_style_set_radius(&g_state.st_indicator, r > 4 ? r : 4);

    lv_style_set_bg_color(&g_state.st_knob, lv_color_hex(c->primary));
    lv_style_set_border_color(&g_state.st_knob, lv_color_hex(c->surface));
    lv_style_set_border_width(&g_state.st_knob, 2);

    lv_style_set_bg_color(&g_state.st_cb_ind, lv_color_hex(c->surface));
    lv_style_set_border_color(&g_state.st_cb_ind, lv_color_hex(c->border));
    lv_style_set_border_width(&g_state.st_cb_ind, bw > 0 ? bw : 1);
    lv_style_set_radius(&g_state.st_cb_ind, r > 4 ? 4 : r);

    lv_style_set_bg_color(&g_state.st_cb_checked, lv_color_hex(c->primary));
    lv_style_set_border_color(&g_state.st_cb_checked, lv_color_hex(c->primary));

    lv_style_set_bg_color(&g_state.st_table_cell, lv_color_hex(c->surface));
    lv_style_set_text_color(&g_state.st_table_cell, lv_color_hex(c->text));
    lv_style_set_border_color(&g_state.st_table_cell, lv_color_hex(c->border));
}

static void eulvgl_theme_apply_cb(lv_theme_t *th, lv_obj_t *obj) {
    (void)th;
    if (!obj || !g_state.styles_inited) {
        return;
    }

    if (lv_obj_get_parent(obj) == NULL) {
        lv_obj_add_style(obj, &g_state.st_scr, 0);
        return;
    }
    if (lv_obj_check_type(obj, &lv_button_class)) {
        lv_obj_add_style(obj, &g_state.st_btn, 0);
        lv_obj_add_style(obj, &g_state.st_btn_hover, LV_STATE_HOVERED);
        lv_obj_add_style(obj, &g_state.st_btn_pressed, LV_STATE_PRESSED);
        lv_obj_add_style(obj, &g_state.st_btn_focused, LV_STATE_FOCUSED);
        lv_obj_add_style(obj, &g_state.st_btn_disabled, LV_STATE_DISABLED);
        return;
    }
    if (lv_obj_check_type(obj, &lv_textarea_class) || lv_obj_check_type(obj, &lv_dropdown_class)) {
        lv_obj_add_style(obj, &g_state.st_input, 0);
        lv_obj_add_style(obj, &g_state.st_input_focused, LV_STATE_FOCUSED);
        return;
    }
    if (lv_obj_check_type(obj, &lv_slider_class)) {
        lv_obj_add_style(obj, &g_state.st_bar_bg, LV_PART_MAIN);
        lv_obj_add_style(obj, &g_state.st_indicator, LV_PART_INDICATOR);
        lv_obj_add_style(obj, &g_state.st_knob, LV_PART_KNOB);
        return;
    }
    if (lv_obj_check_type(obj, &lv_bar_class)) {
        lv_obj_add_style(obj, &g_state.st_bar_bg, LV_PART_MAIN);
        lv_obj_add_style(obj, &g_state.st_indicator, LV_PART_INDICATOR);
        return;
    }
    if (lv_obj_check_type(obj, &lv_checkbox_class)) {
        lv_obj_add_style(obj, &g_state.st_label, LV_PART_MAIN);
        lv_obj_add_style(obj, &g_state.st_cb_ind, LV_PART_INDICATOR);
        lv_obj_add_style(obj, &g_state.st_cb_checked, LV_PART_INDICATOR | LV_STATE_CHECKED);
        return;
    }
    if (lv_obj_check_type(obj, &lv_switch_class)) {
        lv_obj_add_style(obj, &g_state.st_bar_bg, LV_PART_MAIN);
        lv_obj_add_style(obj, &g_state.st_cb_checked, LV_PART_INDICATOR | LV_STATE_CHECKED);
        return;
    }
    if (lv_obj_check_type(obj, &lv_table_class)) {
        lv_obj_add_style(obj, &g_state.st_table_cell, LV_PART_ITEMS);
        lv_obj_add_style(obj, &g_state.st_input, LV_PART_MAIN);
        return;
    }
    if (lv_obj_check_type(obj, &lv_label_class)) {
        /* Only color top-level labels; buttons inherit primary_text. */
        lv_obj_t *parent = lv_obj_get_parent(obj);
        if (!parent || !lv_obj_check_type(parent, &lv_button_class)) {
            lv_obj_add_style(obj, &g_state.st_label, 0);
        }
        return;
    }
}

static void eulvgl_reapply_recursive(lv_obj_t *obj) {
    if (!obj) {
        return;
    }
    /* Remove stale references before re-applying so style slots never duplicate. */
    lv_obj_remove_style(obj, &g_state.st_scr, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_btn, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_btn_hover, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_btn_pressed, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_btn_focused, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_btn_disabled, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_input, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_input_focused, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_label, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_bar_bg, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_indicator, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_knob, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_cb_ind, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_cb_checked, LV_PART_ANY | LV_STATE_ANY);
    lv_obj_remove_style(obj, &g_state.st_table_cell, LV_PART_ANY | LV_STATE_ANY);

    eulvgl_theme_apply_cb(g_state.custom_theme, obj);

    uint32_t cnt = lv_obj_get_child_count(obj);
    for (uint32_t i = 0; i < cnt; i++) {
        eulvgl_reapply_recursive(lv_obj_get_child(obj, (int32_t)i));
    }
}

static void eulvgl_code_ed_apply_theme(eulvgl_code_ed_t *ed);

static void eulvgl_commit_theme(bool walk_existing) {
    if (!g_state.lvgl_inited || !g_state.disp) {
        return;
    }
    const eulvgl_theme_cfg_t *c = &g_state.theme_cfg;
    lv_theme_t *base = lv_theme_default_init(
        g_state.disp,
        lv_color_hex(c->primary),
        lv_color_hex(c->secondary),
        c->dark != 0,
        pick_font((int)c->font_size)
    );
    if (!g_state.custom_theme) {
        g_state.custom_theme = lv_theme_create();
        if (!g_state.custom_theme) {
            return;
        }
    }
    eulvgl_styles_populate();
    lv_theme_set_parent(g_state.custom_theme, base);
    lv_theme_set_apply_cb(g_state.custom_theme, eulvgl_theme_apply_cb);
    lv_display_set_theme(g_state.disp, g_state.custom_theme);

    if (walk_existing) {
        lv_obj_t *scr = lv_screen_active();
        if (scr) {
            eulvgl_reapply_recursive(scr);
            for (eulvgl_code_ed_t *ed = g_state.code_eds; ed; ed = ed->next) {
                eulvgl_code_ed_apply_theme(ed);
            }
            lv_obj_report_style_change(NULL);
            lv_obj_invalidate(scr);
        }
    }
    g_state.dirty = true;
}

/* ============================================================================
 * Public API — Version & Diagnostics
 * ============================================================================ */

EULVGL_API const char *eulvgl_version(void) {
    return EULVGL_VERSION_STR;
}

EULVGL_API const char *eulvgl_lvgl_version(void) {
    snprintf(g_lvgl_ver_buf, sizeof(g_lvgl_ver_buf), "%d.%d.%d",
             LVGL_VERSION_MAJOR, LVGL_VERSION_MINOR, LVGL_VERSION_PATCH);
    return g_lvgl_ver_buf;
}

EULVGL_API int eulvgl_sdl_version(void) {
    return SDL_GetVersion();
}

EULVGL_API const char *eulvgl_last_error(void) {
    eulvgl_tls_t *t = eulvgl_tls();
    return t ? t->err : "";
}

/* ============================================================================
 * Public API — Lifecycle & Event-Driven Loop
 * ============================================================================ */

EULVGL_API int eulvgl_init(const char *title, int width, int height, int dark_mode) {
    eulvgl_clear_error();
    if (atomic_load_explicit(&g_running, memory_order_acquire)) {
        eulvgl_set_error("eulvgl is already initialized");
        return -1;
    }
    if (width <= 0 || height <= 0) {
        eulvgl_set_error("invalid window size: %dx%d", width, height);
        return -1;
    }

    memset(&g_state, 0, sizeof(g_state));
    g_state.next_ev_reg_id = 1;
    g_state.resize_mode = EULVGL_RESIZE_REALTIME;
    g_state.main_thread_id = SDL_GetCurrentThreadID();
    eulvgl_load_preset_cfg(EULVGL_THEME_DEFAULT, dark_mode);

    if (!SDL_Init(SDL_INIT_VIDEO)) {
        eulvgl_set_error("SDL_Init(SDL_INIT_VIDEO) failed: %s", SDL_GetError());
        return -1;
    }
    g_state.sdl_inited = true;

    /* RISK-061: register custom wake event BEFORE any worker threads exist. */
    g_wake_event_type = SDL_RegisterEvents(1);
    if (g_wake_event_type == (uint32_t)-1) {
        eulvgl_set_error("SDL_RegisterEvents(1) failed");
        eulvgl_shutdown();
        return -1;
    }

    const char *win_title = (title && title[0] != '\0') ? title : "eu-lvgl";
    g_state.window = SDL_CreateWindow(win_title, width, height, SDL_WINDOW_RESIZABLE);
    if (!g_state.window) {
        eulvgl_set_error("SDL_CreateWindow failed: %s", SDL_GetError());
        eulvgl_shutdown();
        return -1;
    }

    SDL_StartTextInput(g_state.window);
    g_state.window_id = SDL_GetWindowID(g_state.window);
    if (SDL_AddEventWatch(eulvgl_event_watch, NULL)) {
        g_state.watch_registered = true;
    }

    /* Renderer may be unavailable under some headless drivers; keep working with fb only. */
    g_state.renderer = SDL_CreateRenderer(g_state.window, NULL);
    if (eulvgl_recreate_framebuffer(width, height) != 0) {
        eulvgl_shutdown();
        return -1;
    }

    lv_init();
    g_state.lvgl_inited = true;
    lv_tick_set_cb(eulvgl_tick_get);
    eulvgl_fonts_init();

    g_state.disp = lv_display_create(width, height);
    if (!g_state.disp) {
        eulvgl_set_error("lv_display_create failed");
        eulvgl_shutdown();
        return -1;
    }

    lv_display_set_color_format(g_state.disp, LV_COLOR_FORMAT_XRGB8888);
    lv_display_set_flush_cb(g_state.disp, eulvgl_flush_cb);
    lv_display_set_buffers(
        g_state.disp,
        g_state.fb,
        NULL,
        (uint32_t)((size_t)width * (size_t)height * sizeof(uint32_t)),
        LV_DISPLAY_RENDER_MODE_DIRECT
    );

    eulvgl_commit_theme(true);

    g_state.default_group = lv_group_create();
    if (g_state.default_group) {
        lv_group_set_default(g_state.default_group);
    }

    g_state.mouse_indev = lv_indev_create();
    if (g_state.mouse_indev) {
        lv_indev_set_type(g_state.mouse_indev, LV_INDEV_TYPE_POINTER);
        lv_indev_set_read_cb(g_state.mouse_indev, eulvgl_mouse_read_cb);
        lv_indev_set_display(g_state.mouse_indev, g_state.disp);
    }

    g_state.keypad_indev = lv_indev_create();
    if (g_state.keypad_indev) {
        lv_indev_set_type(g_state.keypad_indev, LV_INDEV_TYPE_KEYPAD);
        lv_indev_set_read_cb(g_state.keypad_indev, eulvgl_keypad_read_cb);
        lv_indev_set_display(g_state.keypad_indev, g_state.disp);
        if (g_state.default_group) {
            lv_indev_set_group(g_state.keypad_indev, g_state.default_group);
        }
    }

    WAKE_LOCK();
    atomic_store_explicit(&g_running, 1, memory_order_release);
    WAKE_UNLOCK();
    return 0;
}

EULVGL_API int eulvgl_step(int max_wait_ms) {
    if (!atomic_load_explicit(&g_running, memory_order_acquire)) {
        return 0;
    }

    uint32_t next_ms = lv_timer_handler();
    eulvgl_present();

    int wait_ms = max_wait_ms;
    if (wait_ms < 0) {
        wait_ms = (next_ms > 500U) ? 500 : (int)next_ms;
    } else if (next_ms < (uint32_t)wait_ms) {
        wait_ms = (int)next_ms;
    }

    SDL_Event ev;
    if (wait_ms > 0) {
        if (SDL_WaitEventTimeout(&ev, wait_ms)) {
            eulvgl_handle_event(&ev);
        }
    }
    while (SDL_PollEvent(&ev)) {
        eulvgl_handle_event(&ev);
    }

    return atomic_load_explicit(&g_running, memory_order_acquire) ? 1 : 0;
}

EULVGL_API int eulvgl_wake(void) {
    WAKE_LOCK();
    if (!atomic_load_explicit(&g_running, memory_order_acquire) || g_wake_event_type == 0) {
        WAKE_UNLOCK();
        return 0;
    }
    SDL_Event ev;
    SDL_zero(ev);
    ev.type = g_wake_event_type;
    bool ok = SDL_PushEvent(&ev);
    WAKE_UNLOCK();
    if (!ok) {
        eulvgl_set_error("SDL_PushEvent failed: %s", SDL_GetError());
        return -1;
    }
    return 0;
}

EULVGL_API void eulvgl_request_quit(void) {
    WAKE_LOCK();
    atomic_store_explicit(&g_running, 0, memory_order_release);
    WAKE_UNLOCK();
}

EULVGL_API int eulvgl_is_running(void) {
    return atomic_load_explicit(&g_running, memory_order_acquire) ? 1 : 0;
}

EULVGL_API int eulvgl_window_width(void) {
    return g_state.width;
}

EULVGL_API int eulvgl_window_height(void) {
    return g_state.height;
}

EULVGL_API uint32_t eulvgl_pixel(int x, int y) {
    if (!g_state.fb || x < 0 || y < 0 || x >= g_state.width || y >= g_state.height) {
        return 0;
    }
    return g_state.fb[(size_t)y * (size_t)g_state.width + (size_t)x];
}

EULVGL_API void eulvgl_set_window_title(const char *title) {
    if (g_state.window && title) {
        SDL_SetWindowTitle(g_state.window, title);
    }
}

EULVGL_API void eulvgl_set_resize_mode(int mode) {
    g_state.resize_mode = (mode == EULVGL_RESIZE_DEFERRED)
        ? EULVGL_RESIZE_DEFERRED
        : EULVGL_RESIZE_REALTIME;
}

EULVGL_API int eulvgl_get_resize_mode(void) {
    return g_state.resize_mode;
}

EULVGL_API void eulvgl_set_theme(int dark_mode, uint32_t primary_rgb, uint32_t secondary_rgb) {
    if (!g_state.lvgl_inited || !g_state.disp) {
        return;
    }
    eulvgl_load_preset_cfg(EULVGL_THEME_DEFAULT, dark_mode);
    if (primary_rgb) {
        g_state.theme_cfg.primary = primary_rgb;
        g_state.theme_cfg.primary_hover = primary_rgb;
    }
    if (secondary_rgb) {
        g_state.theme_cfg.secondary = secondary_rgb;
    }
    eulvgl_commit_theme(true);
}

EULVGL_API void eulvgl_theme_set_preset(int preset_id, int dark_mode) {
    eulvgl_load_preset_cfg(preset_id, dark_mode);
    eulvgl_commit_theme(true);
}

EULVGL_API void eulvgl_theme_set_token(int token_id, uint32_t value) {
    eulvgl_theme_cfg_t *c = &g_state.theme_cfg;
    switch (token_id) {
        case EULVGL_THEME_TOK_DARK:          c->dark = value ? 1U : 0U; break;
        case EULVGL_THEME_TOK_BG:            c->bg = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_SURFACE:       c->surface = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_SURFACE_ALT:   c->surface_alt = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_HOVER:         c->hover = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_PRESSED:       c->pressed = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_BORDER:        c->border = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_TEXT:          c->text = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_MUTED:         c->muted = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_PRIMARY:       c->primary = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_PRIMARY_HOVER: c->primary_hover = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_SECONDARY:     c->secondary = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_PRIMARY_TEXT:  c->primary_text = value & 0xFFFFFFU; break;
        case EULVGL_THEME_TOK_RADIUS:        c->radius = value > 48U ? 48U : value; break;
        case EULVGL_THEME_TOK_BORDER_WIDTH:  c->border_width = value > 8U ? 8U : value; break;
        case EULVGL_THEME_TOK_PAD:           c->pad = value > 40U ? 40U : value; break;
        case EULVGL_THEME_TOK_FONT_SIZE:     c->font_size = value; break;
        default: break;
    }
}

EULVGL_API void eulvgl_theme_apply(void) {
    eulvgl_commit_theme(true);
}

EULVGL_API void eulvgl_shutdown(void) {
    /* RISK-061: stop accepting wake pushes BEFORE SDL_Quit(). */
    WAKE_LOCK();
    atomic_store_explicit(&g_running, 0, memory_order_release);
    g_wake_event_type = 0;
    WAKE_UNLOCK();

    if (g_state.watch_registered) {
        SDL_RemoveEventWatch(eulvgl_event_watch, NULL);
        g_state.watch_registered = false;
    }

    /* Free any remaining event registrations before lv_deinit(). */
    while (g_state.ev_regs) {
        eulvgl_ev_reg_t *next = g_state.ev_regs->next;
        free(g_state.ev_regs);
        g_state.ev_regs = next;
    }

    if (g_state.lvgl_inited) {
        lv_obj_t *scr = lv_screen_active();
        if (scr) {
            lv_obj_clean(scr);
        }
        eulvgl_styles_reset();
        if (g_state.custom_theme) {
            if (g_state.disp) {
                lv_display_set_theme(g_state.disp, NULL);
            }
            lv_theme_delete(g_state.custom_theme);
            g_state.custom_theme = NULL;
        }
        eulvgl_fonts_destroy_lvgl();
        lv_deinit();
        eulvgl_fonts_free_buffers();
        g_state.lvgl_inited = false;
        g_state.disp = NULL;
        g_state.mouse_indev = NULL;
        g_state.keypad_indev = NULL;
        g_state.default_group = NULL;
        g_state.code_eds = NULL;
    }
    if (g_state.texture) {
        SDL_DestroyTexture(g_state.texture);
        g_state.texture = NULL;
    }
    if (g_state.renderer) {
        SDL_DestroyRenderer(g_state.renderer);
        g_state.renderer = NULL;
    }
    if (g_state.window) {
        SDL_StopTextInput(g_state.window);
        SDL_DestroyWindow(g_state.window);
        g_state.window = NULL;
    }
    if (g_state.fb) {
        free(g_state.fb);
        g_state.fb = NULL;
    }
    if (g_state.sdl_inited) {
        SDL_Quit();
        g_state.sdl_inited = false;
    }
    g_state.width = 0;
    g_state.height = 0;
    g_state.dirty = false;
    g_state.ev_q_head = 0;
    g_state.ev_q_tail = 0;
    g_state.key_q_head = 0;
    g_state.key_q_tail = 0;
}

/* ============================================================================
 * Public API — Screens, Containers & Generic Object Ops
 * ============================================================================ */

EULVGL_API uintptr_t eulvgl_screen_active(void) {
    return g_state.lvgl_inited ? (uintptr_t)lv_screen_active() : 0;
}

EULVGL_API uintptr_t eulvgl_screen_create(void) {
    return g_state.lvgl_inited ? (uintptr_t)lv_obj_create(NULL) : 0;
}

EULVGL_API void eulvgl_screen_load(uintptr_t scr) {
    if (g_state.lvgl_inited && scr) {
        lv_screen_load((lv_obj_t *)scr);
    }
}

EULVGL_API uintptr_t eulvgl_obj_create(uintptr_t parent) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    return (uintptr_t)lv_obj_create(resolve_parent(parent));
}

EULVGL_API uintptr_t eulvgl_panel_create(uintptr_t parent) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *panel = lv_obj_create(resolve_parent(parent));
    if (!panel) {
        return 0;
    }
    lv_obj_set_style_bg_opa(panel, LV_OPA_TRANSP, 0);
    lv_obj_set_style_border_width(panel, 0, 0);
    lv_obj_set_style_pad_all(panel, 0, 0);
    lv_obj_set_style_radius(panel, 0, 0);
    return (uintptr_t)panel;
}

EULVGL_API void eulvgl_obj_delete(uintptr_t obj) {
    if (obj) {
        lv_obj_delete((lv_obj_t *)obj);
    }
}

EULVGL_API void eulvgl_obj_clean(uintptr_t obj) {
    if (obj) {
        lv_obj_clean((lv_obj_t *)obj);
    }
}

EULVGL_API void eulvgl_obj_set_enabled(uintptr_t obj, int enabled) {
    if (!obj) {
        return;
    }
    if (enabled) {
        lv_obj_remove_state((lv_obj_t *)obj, LV_STATE_DISABLED);
    } else {
        lv_obj_add_state((lv_obj_t *)obj, LV_STATE_DISABLED);
    }
}

EULVGL_API int eulvgl_obj_is_enabled(uintptr_t obj) {
    return (obj && !lv_obj_has_state((lv_obj_t *)obj, LV_STATE_DISABLED)) ? 1 : 0;
}

EULVGL_API void eulvgl_obj_set_visible(uintptr_t obj, int visible) {
    if (obj) {
        lv_obj_set_hidden((lv_obj_t *)obj, visible == 0);
    }
}

EULVGL_API int eulvgl_obj_is_visible(uintptr_t obj) {
    return (obj && !lv_obj_is_hidden((lv_obj_t *)obj)) ? 1 : 0;
}

EULVGL_API void eulvgl_obj_set_checked(uintptr_t obj, int checked) {
    if (!obj) {
        return;
    }
    if (checked) {
        lv_obj_add_state((lv_obj_t *)obj, LV_STATE_CHECKED);
    } else {
        lv_obj_remove_state((lv_obj_t *)obj, LV_STATE_CHECKED);
    }
}

EULVGL_API int eulvgl_obj_is_checked(uintptr_t obj) {
    return (obj && lv_obj_has_state((lv_obj_t *)obj, LV_STATE_CHECKED)) ? 1 : 0;
}

EULVGL_API void eulvgl_obj_set_clickable(uintptr_t obj, int clickable) {
    if (obj) {
        lv_obj_set_clickable((lv_obj_t *)obj, clickable != 0);
    }
}

EULVGL_API void eulvgl_obj_set_scrollable(uintptr_t obj, int scrollable) {
    if (obj) {
        lv_obj_set_scrollable((lv_obj_t *)obj, scrollable != 0);
    }
}

EULVGL_API uint32_t eulvgl_obj_get_child_count(uintptr_t obj) {
    return obj ? lv_obj_get_child_count((lv_obj_t *)obj) : 0;
}

EULVGL_API uintptr_t eulvgl_obj_get_child(uintptr_t obj, int index) {
    return obj ? (uintptr_t)lv_obj_get_child((lv_obj_t *)obj, (int32_t)index) : 0;
}

EULVGL_API void eulvgl_group_add(uintptr_t obj) {
    if (obj && g_state.default_group) {
        lv_group_add_obj(g_state.default_group, (lv_obj_t *)obj);
    }
}

EULVGL_API void eulvgl_focus_next(void) {
    if (g_state.default_group) {
        lv_group_focus_next(g_state.default_group);
    }
}

EULVGL_API void eulvgl_focus_prev(void) {
    if (g_state.default_group) {
        lv_group_focus_prev(g_state.default_group);
    }
}

/* ============================================================================
 * Public API — Widgets
 * ============================================================================ */

/* Label */
EULVGL_API uintptr_t eulvgl_label_create(uintptr_t parent, const char *text) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *lbl = lv_label_create(resolve_parent(parent));
    if (lbl && text) {
        lv_label_set_text(lbl, text);
    }
    return (uintptr_t)lbl;
}

EULVGL_API void eulvgl_label_set_text(uintptr_t label, const char *text) {
    if (label && text) {
        lv_label_set_text((lv_obj_t *)label, text);
    }
}

EULVGL_API const char *eulvgl_label_get_text(uintptr_t label) {
    if (!label) {
        return "";
    }
    const char *s = lv_label_get_text((lv_obj_t *)label);
    return s ? s : "";
}

EULVGL_API void eulvgl_label_set_long_mode(uintptr_t label, int mode) {
    if (!label) {
        return;
    }
    lv_label_long_mode_t lm = LV_LABEL_LONG_MODE_WRAP;
    switch (mode) {
        case EULVGL_LABEL_LONG_DOTS:        lm = LV_LABEL_LONG_MODE_DOTS; break;
        case EULVGL_LABEL_LONG_SCROLL:      lm = LV_LABEL_LONG_MODE_SCROLL; break;
        case EULVGL_LABEL_LONG_SCROLL_CIRC: lm = LV_LABEL_LONG_MODE_SCROLL_CIRCULAR; break;
        case EULVGL_LABEL_LONG_CLIP:        lm = LV_LABEL_LONG_MODE_CLIP; break;
        default:                            lm = LV_LABEL_LONG_MODE_WRAP; break;
    }
    lv_label_set_long_mode((lv_obj_t *)label, lm);
}

/* Button */
EULVGL_API uintptr_t eulvgl_button_create(uintptr_t parent, const char *text) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *btn = lv_button_create(resolve_parent(parent));
    if (!btn) {
        return 0;
    }
    if (text && text[0] != '\0') {
        lv_obj_t *lbl = lv_label_create(btn);
        if (lbl) {
            lv_label_set_text(lbl, text);
            lv_obj_center(lbl);
        }
    }
    return (uintptr_t)btn;
}

EULVGL_API void eulvgl_button_set_text(uintptr_t btn, const char *text) {
    if (!btn || !text) {
        return;
    }
    lv_obj_t *lbl = find_button_label((lv_obj_t *)btn);
    if (!lbl) {
        lbl = lv_label_create((lv_obj_t *)btn);
        if (!lbl) {
            return;
        }
        lv_obj_center(lbl);
    }
    lv_label_set_text(lbl, text);
}

EULVGL_API const char *eulvgl_button_get_text(uintptr_t btn) {
    lv_obj_t *lbl = find_button_label((lv_obj_t *)btn);
    if (!lbl) {
        return "";
    }
    const char *s = lv_label_get_text(lbl);
    return s ? s : "";
}

/* TextArea */
EULVGL_API uintptr_t eulvgl_textarea_create(uintptr_t parent, const char *placeholder, int one_line) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *ta = lv_textarea_create(resolve_parent(parent));
    if (!ta) {
        return 0;
    }
    lv_textarea_set_one_line(ta, one_line != 0);
    if (placeholder) {
        lv_textarea_set_placeholder_text(ta, placeholder);
    }
    return (uintptr_t)ta;
}

EULVGL_API void eulvgl_textarea_set_text(uintptr_t ta, const char *text) {
    if (ta && text) {
        lv_textarea_set_text((lv_obj_t *)ta, text);
    }
}

EULVGL_API const char *eulvgl_textarea_get_text(uintptr_t ta) {
    if (!ta) {
        return "";
    }
    const char *s = lv_textarea_get_text((lv_obj_t *)ta);
    return s ? s : "";
}

EULVGL_API void eulvgl_textarea_set_placeholder(uintptr_t ta, const char *placeholder) {
    if (ta && placeholder) {
        lv_textarea_set_placeholder_text((lv_obj_t *)ta, placeholder);
    }
}

EULVGL_API void eulvgl_textarea_set_password_mode(uintptr_t ta, int enabled) {
    if (ta) {
        lv_textarea_set_password_mode((lv_obj_t *)ta, enabled != 0);
    }
}

EULVGL_API void eulvgl_textarea_set_max_length(uintptr_t ta, uint32_t max_len) {
    if (ta) {
        lv_textarea_set_max_length((lv_obj_t *)ta, max_len);
    }
}

EULVGL_API void eulvgl_textarea_set_accepted_chars(uintptr_t ta, const char *chars) {
    if (ta && chars) {
        lv_textarea_set_accepted_chars((lv_obj_t *)ta, chars);
    }
}

/* Code Editor (line-numbered monospace text box) */
static eulvgl_code_ed_t *eulvgl_find_code_ed(uintptr_t obj) {
    if (!obj) {
        return NULL;
    }
    lv_obj_t *p = (lv_obj_t *)obj;
    for (eulvgl_code_ed_t *ed = g_state.code_eds; ed; ed = ed->next) {
        if (ed->root == p || ed->ta == p) {
            return ed;
        }
    }
    return NULL;
}

static int count_text_lines(const char *s) {
    if (!s || s[0] == '\0') {
        return 1;
    }
    int lines = 1;
    for (const char *p = s; *p; p++) {
        if (*p == '\n') {
            lines++;
        }
    }
    return lines;
}

static void eulvgl_code_ed_apply_theme(eulvgl_code_ed_t *ed) {
    if (!ed || !ed->root || !ed->gutter || !ed->gutter_lbl || !ed->ta) {
        return;
    }
    const eulvgl_theme_cfg_t *c = &g_state.theme_cfg;
    const lv_font_t *mono = pick_mono_font(ed->font_size);

    lv_obj_set_style_bg_color(ed->root, lv_color_hex(c->surface), 0);
    lv_obj_set_style_bg_opa(ed->root, LV_OPA_COVER, 0);
    lv_obj_set_style_border_color(ed->root, lv_color_hex(c->border), 0);
    lv_obj_set_style_border_width(ed->root, c->border_width > 0 ? (int32_t)c->border_width : 1, 0);
    lv_obj_set_style_radius(ed->root, (int32_t)c->radius, 0);

    lv_obj_set_style_bg_color(ed->gutter, lv_color_hex(c->surface_alt), 0);
    lv_obj_set_style_bg_opa(ed->gutter, LV_OPA_COVER, 0);
    lv_obj_set_style_border_color(ed->gutter, lv_color_hex(c->border), 0);
    lv_obj_set_style_border_width(ed->gutter, 1, 0);
    lv_obj_set_style_border_side(ed->gutter, LV_BORDER_SIDE_RIGHT, 0);
    lv_obj_set_style_radius(ed->gutter, 0, 0);

    lv_obj_set_style_text_font(ed->gutter_lbl, mono, 0);
    lv_obj_set_style_text_color(ed->gutter_lbl, lv_color_hex(c->muted), 0);
    lv_obj_set_style_text_line_space(ed->gutter_lbl, 2, 0);

    lv_obj_set_style_bg_color(ed->ta, lv_color_hex(c->surface), 0);
    lv_obj_set_style_bg_opa(ed->ta, LV_OPA_COVER, 0);
    lv_obj_set_style_border_width(ed->ta, 0, 0);
    lv_obj_set_style_radius(ed->ta, 0, 0);
    lv_obj_set_style_text_font(ed->ta, mono, 0);
    lv_obj_set_style_text_color(ed->ta, lv_color_hex(c->text), 0);
    lv_obj_set_style_text_line_space(ed->ta, 2, 0);

    lv_obj_t *ta_lbl = lv_textarea_get_label(ed->ta);
    if (ta_lbl) {
        lv_obj_set_style_text_font(ta_lbl, mono, 0);
        lv_obj_set_style_text_color(ta_lbl, lv_color_hex(c->text), 0);
        lv_obj_set_style_text_line_space(ta_lbl, 2, 0);
    }
}

static void eulvgl_code_ed_sync(eulvgl_code_ed_t *ed) {
    if (!ed || !ed->ta || !ed->gutter || !ed->gutter_lbl) {
        return;
    }
    const char *txt = lv_textarea_get_text(ed->ta);
    int lines = count_text_lines(txt);
    if (lines != ed->line_count) {
        ed->line_count = lines;
        int digits = 1;
        for (int tmp = lines; tmp >= 10; tmp /= 10) {
            digits++;
        }
        int col_w = (digits < 3 ? 3 : digits) * (ed->font_size * 6 / 10 + 2) + 14;
        lv_obj_set_width(ed->gutter, col_w);

        size_t cap = (size_t)lines * ((size_t)digits + 1U) + 1U;
        char *buf = (char *)malloc(cap);
        if (buf) {
            size_t pos = 0;
            for (int i = 1; i <= lines; i++) {
                int w = snprintf(buf + pos, cap - pos, (i < lines) ? "%d\n" : "%d", i);
                if (w > 0 && (size_t)w < cap - pos) {
                    pos += (size_t)w;
                }
            }
            buf[pos] = '\0';
            lv_label_set_text(ed->gutter_lbl, buf);
            free(buf);
        }
    }
    int32_t sy = lv_obj_get_scroll_y(ed->ta);
    lv_obj_set_y(ed->gutter_lbl, -sy);
}

static void eulvgl_code_ed_ta_event_cb(lv_event_t *e) {
    eulvgl_code_ed_t *ed = (eulvgl_code_ed_t *)lv_event_get_user_data(e);
    if (!ed) {
        return;
    }
    lv_event_code_t code = lv_event_get_code(e);
    if (code == LV_EVENT_VALUE_CHANGED || code == LV_EVENT_SCROLL || code == LV_EVENT_SIZE_CHANGED) {
        eulvgl_code_ed_sync(ed);
    }
}

static void eulvgl_code_ed_delete_cb(lv_event_t *e) {
    eulvgl_code_ed_t *ed = (eulvgl_code_ed_t *)lv_event_get_user_data(e);
    if (!ed) {
        return;
    }
    eulvgl_code_ed_t **pp = &g_state.code_eds;
    while (*pp) {
        if (*pp == ed) {
            *pp = ed->next;
            break;
        }
        pp = &(*pp)->next;
    }
    free(ed);
}

EULVGL_API uintptr_t eulvgl_code_editor_create(uintptr_t parent, const char *initial_text) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    eulvgl_code_ed_t *ed = (eulvgl_code_ed_t *)calloc(1, sizeof(eulvgl_code_ed_t));
    if (!ed) {
        return 0;
    }
    ed->font_size = 14;
    ed->line_count = 0;

    lv_obj_t *root = lv_obj_create(resolve_parent(parent));
    if (!root) {
        free(ed);
        return 0;
    }
    lv_obj_set_layout(root, LV_LAYOUT_FLEX);
    lv_obj_set_flex_flow(root, LV_FLEX_FLOW_ROW);
    lv_obj_set_flex_align(root, LV_FLEX_ALIGN_START, LV_FLEX_ALIGN_START, LV_FLEX_ALIGN_START);
    lv_obj_set_style_pad_all(root, 0, 0);
    lv_obj_set_style_pad_gap(root, 0, 0);
    lv_obj_set_scrollable(root, false);
    lv_obj_set_size(root, LV_PCT(100), 200);

    lv_obj_t *gutter = lv_obj_create(root);
    lv_obj_set_size(gutter, 46, LV_PCT(100));
    lv_obj_set_style_pad_ver(gutter, 8, 0);
    lv_obj_set_style_pad_hor(gutter, 6, 0);
    lv_obj_set_scrollable(gutter, false);
    lv_obj_set_clickable(gutter, false);

    lv_obj_t *gutter_lbl = lv_label_create(gutter);
    lv_obj_set_width(gutter_lbl, LV_PCT(100));
    lv_obj_set_style_text_align(gutter_lbl, LV_TEXT_ALIGN_RIGHT, 0);
    lv_obj_set_pos(gutter_lbl, 0, 0);
    lv_label_set_text(gutter_lbl, "1");

    lv_obj_t *ta = lv_textarea_create(root);
    lv_textarea_set_one_line(ta, false);
    lv_obj_set_height(ta, LV_PCT(100));
    lv_obj_set_flex_grow(ta, 1);
    lv_obj_set_style_pad_ver(ta, 8, 0);
    lv_obj_set_style_pad_hor(ta, 10, 0);
    if (initial_text) {
        lv_textarea_set_text(ta, initial_text);
    }

    ed->root = root;
    ed->gutter = gutter;
    ed->gutter_lbl = gutter_lbl;
    ed->ta = ta;
    ed->next = g_state.code_eds;
    g_state.code_eds = ed;

    lv_obj_add_event_cb(ta, eulvgl_code_ed_ta_event_cb, LV_EVENT_ALL, ed);
    lv_obj_add_event_cb(root, eulvgl_code_ed_delete_cb, LV_EVENT_DELETE, ed);

    eulvgl_code_ed_apply_theme(ed);
    eulvgl_code_ed_sync(ed);
    return (uintptr_t)root;
}

EULVGL_API void eulvgl_code_editor_set_text(uintptr_t ed_h, const char *text) {
    eulvgl_code_ed_t *ed = eulvgl_find_code_ed(ed_h);
    if (ed && ed->ta && text) {
        lv_textarea_set_text(ed->ta, text);
        eulvgl_code_ed_sync(ed);
    }
}

EULVGL_API const char *eulvgl_code_editor_get_text(uintptr_t ed_h) {
    eulvgl_code_ed_t *ed = eulvgl_find_code_ed(ed_h);
    if (!ed || !ed->ta) {
        return "";
    }
    const char *s = lv_textarea_get_text(ed->ta);
    return s ? s : "";
}

EULVGL_API void eulvgl_code_editor_set_readonly(uintptr_t ed_h, int readonly) {
    eulvgl_code_ed_t *ed = eulvgl_find_code_ed(ed_h);
    if (!ed || !ed->ta) {
        return;
    }
    ed->readonly = (readonly != 0) ? 1 : 0;
    if (ed->readonly) {
        lv_textarea_set_accepted_chars(ed->ta, "");
        lv_obj_set_style_opa(ed->ta, LV_OPA_0, LV_PART_CURSOR);
        if (g_state.default_group) {
            lv_group_remove_obj(ed->ta);
        }
    } else {
        lv_textarea_set_accepted_chars(ed->ta, NULL);
        lv_obj_set_style_opa(ed->ta, LV_OPA_COVER, LV_PART_CURSOR);
        if (g_state.default_group) {
            lv_group_add_obj(g_state.default_group, ed->ta);
        }
    }
}

EULVGL_API int eulvgl_code_editor_get_line_count(uintptr_t ed_h) {
    eulvgl_code_ed_t *ed = eulvgl_find_code_ed(ed_h);
    if (!ed) {
        return 0;
    }
    return ed->line_count > 0 ? ed->line_count : 1;
}

EULVGL_API void eulvgl_code_editor_set_font_size(uintptr_t ed_h, int px) {
    eulvgl_code_ed_t *ed = eulvgl_find_code_ed(ed_h);
    if (!ed) {
        return;
    }
    ed->font_size = px > 0 ? px : 14;
    ed->line_count = 0; /* force gutter width recalculation */
    eulvgl_code_ed_apply_theme(ed);
    eulvgl_code_ed_sync(ed);
}

EULVGL_API uintptr_t eulvgl_code_editor_get_textarea(uintptr_t ed_h) {
    eulvgl_code_ed_t *ed = eulvgl_find_code_ed(ed_h);
    return (ed && ed->ta) ? (uintptr_t)ed->ta : 0;
}

/* Checkbox */
EULVGL_API uintptr_t eulvgl_checkbox_create(uintptr_t parent, const char *text) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *cb = lv_checkbox_create(resolve_parent(parent));
    if (cb && text) {
        lv_checkbox_set_text(cb, text);
    }
    return (uintptr_t)cb;
}

EULVGL_API void eulvgl_checkbox_set_text(uintptr_t cb, const char *text) {
    if (cb && text) {
        lv_checkbox_set_text((lv_obj_t *)cb, text);
    }
}

EULVGL_API int eulvgl_checkbox_is_checked(uintptr_t cb) {
    return eulvgl_obj_is_checked(cb);
}

EULVGL_API void eulvgl_checkbox_set_checked(uintptr_t cb, int checked) {
    eulvgl_obj_set_checked(cb, checked);
}

/* Switch */
EULVGL_API uintptr_t eulvgl_switch_create(uintptr_t parent) {
    return g_state.lvgl_inited ? (uintptr_t)lv_switch_create(resolve_parent(parent)) : 0;
}

EULVGL_API int eulvgl_switch_is_checked(uintptr_t sw) {
    return eulvgl_obj_is_checked(sw);
}

EULVGL_API void eulvgl_switch_set_checked(uintptr_t sw, int checked) {
    eulvgl_obj_set_checked(sw, checked);
}

/* Slider */
EULVGL_API uintptr_t eulvgl_slider_create(uintptr_t parent, int min_val, int max_val, int val) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *sl = lv_slider_create(resolve_parent(parent));
    if (!sl) {
        return 0;
    }
    lv_slider_set_range(sl, (int32_t)min_val, (int32_t)max_val);
    lv_slider_set_value(sl, (int32_t)val, LV_ANIM_OFF);
    return (uintptr_t)sl;
}

EULVGL_API void eulvgl_slider_set_value(uintptr_t slider, int val, int anim) {
    if (slider) {
        lv_slider_set_value((lv_obj_t *)slider, (int32_t)val, anim ? LV_ANIM_ON : LV_ANIM_OFF);
    }
}

EULVGL_API int eulvgl_slider_get_value(uintptr_t slider) {
    return slider ? (int)lv_slider_get_value((lv_obj_t *)slider) : 0;
}

EULVGL_API void eulvgl_slider_set_range(uintptr_t slider, int min_val, int max_val) {
    if (slider) {
        lv_slider_set_range((lv_obj_t *)slider, (int32_t)min_val, (int32_t)max_val);
    }
}

/* Bar */
EULVGL_API uintptr_t eulvgl_bar_create(uintptr_t parent, int min_val, int max_val, int val) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *bar = lv_bar_create(resolve_parent(parent));
    if (!bar) {
        return 0;
    }
    lv_bar_set_range(bar, (int32_t)min_val, (int32_t)max_val);
    lv_bar_set_value(bar, (int32_t)val, LV_ANIM_OFF);
    return (uintptr_t)bar;
}

EULVGL_API void eulvgl_bar_set_value(uintptr_t bar, int val, int anim) {
    if (bar) {
        lv_bar_set_value((lv_obj_t *)bar, (int32_t)val, anim ? LV_ANIM_ON : LV_ANIM_OFF);
    }
}

EULVGL_API int eulvgl_bar_get_value(uintptr_t bar) {
    return bar ? (int)lv_bar_get_value((lv_obj_t *)bar) : 0;
}

EULVGL_API void eulvgl_bar_set_range(uintptr_t bar, int min_val, int max_val) {
    if (bar) {
        lv_bar_set_range((lv_obj_t *)bar, (int32_t)min_val, (int32_t)max_val);
    }
}

/* Dropdown */
EULVGL_API uintptr_t eulvgl_dropdown_create(uintptr_t parent, const char *options_newline) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *dd = lv_dropdown_create(resolve_parent(parent));
    if (dd && options_newline) {
        lv_dropdown_set_options(dd, options_newline);
    }
    return (uintptr_t)dd;
}

EULVGL_API void eulvgl_dropdown_set_options(uintptr_t dd, const char *options_newline) {
    if (dd && options_newline) {
        lv_dropdown_set_options((lv_obj_t *)dd, options_newline);
    }
}

EULVGL_API void eulvgl_dropdown_set_selected(uintptr_t dd, uint32_t index) {
    if (dd) {
        lv_dropdown_set_selected((lv_obj_t *)dd, index);
    }
}

EULVGL_API uint32_t eulvgl_dropdown_get_selected(uintptr_t dd) {
    return dd ? lv_dropdown_get_selected((lv_obj_t *)dd) : 0;
}

EULVGL_API const char *eulvgl_dropdown_get_selected_text(uintptr_t dd) {
    eulvgl_tls_t *t = eulvgl_tls();
    if (!dd || !t) {
        return "";
    }
    t->str[0] = '\0';
    lv_dropdown_get_selected_str((lv_obj_t *)dd, t->str, sizeof(t->str));
    return t->str;
}

/* List (implemented on a scrollable flex column; lv_list is deprecated in LVGL 9.6) */
EULVGL_API uintptr_t eulvgl_list_create(uintptr_t parent) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *list = lv_obj_create(resolve_parent(parent));
    if (!list) {
        return 0;
    }
    lv_obj_set_flex_flow(list, LV_FLEX_FLOW_COLUMN);
    lv_obj_set_flex_align(list, LV_FLEX_ALIGN_START, LV_FLEX_ALIGN_START, LV_FLEX_ALIGN_START);
    lv_obj_set_style_pad_all(list, 6, 0);
    lv_obj_set_style_pad_row(list, 4, 0);
    lv_obj_set_scrollable(list, true);
    return (uintptr_t)list;
}

EULVGL_API uintptr_t eulvgl_list_add_text(uintptr_t list, const char *text) {
    if (!list || !text) {
        return 0;
    }
    lv_obj_t *lbl = lv_label_create((lv_obj_t *)list);
    if (!lbl) {
        return 0;
    }
    lv_obj_set_width(lbl, LV_PCT(100));
    lv_obj_set_style_pad_top(lbl, 6, 0);
    lv_obj_set_style_pad_bottom(lbl, 2, 0);
    lv_obj_set_style_pad_left(lbl, 6, 0);
    lv_label_set_text(lbl, text);
    return (uintptr_t)lbl;
}

EULVGL_API uintptr_t eulvgl_list_add_button(uintptr_t list, const char *text) {
    if (!list || !text) {
        return 0;
    }
    lv_obj_t *btn = lv_button_create((lv_obj_t *)list);
    if (!btn) {
        return 0;
    }
    lv_obj_set_width(btn, LV_PCT(100));
    lv_obj_set_style_pad_all(btn, 8, 0);
    lv_obj_t *lbl = lv_label_create(btn);
    if (lbl) {
        lv_label_set_text(lbl, text);
        lv_obj_align(lbl, LV_ALIGN_LEFT_MID, 0, 0);
    }
    return (uintptr_t)btn;
}

EULVGL_API const char *eulvgl_list_get_button_text(uintptr_t list, uintptr_t btn) {
    (void)list;
    return eulvgl_button_get_text(btn);
}

/* Table */
EULVGL_API uintptr_t eulvgl_table_create(uintptr_t parent, uint32_t rows, uint32_t cols) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *tbl = lv_table_create(resolve_parent(parent));
    if (!tbl) {
        return 0;
    }
    if (rows > 0) lv_table_set_row_count(tbl, rows);
    if (cols > 0) lv_table_set_column_count(tbl, cols);
    return (uintptr_t)tbl;
}

EULVGL_API void eulvgl_table_set_size(uintptr_t table, uint32_t rows, uint32_t cols) {
    if (!table) {
        return;
    }
    lv_table_set_row_count((lv_obj_t *)table, rows);
    lv_table_set_column_count((lv_obj_t *)table, cols);
}

EULVGL_API void eulvgl_table_set_cell(uintptr_t table, uint32_t row, uint32_t col, const char *text) {
    if (table && text) {
        lv_table_set_cell_value((lv_obj_t *)table, row, col, text);
    }
}

EULVGL_API const char *eulvgl_table_get_cell(uintptr_t table, uint32_t row, uint32_t col) {
    if (!table) {
        return "";
    }
    const char *s = lv_table_get_cell_value((lv_obj_t *)table, row, col);
    return s ? s : "";
}

EULVGL_API void eulvgl_table_set_col_width(uintptr_t table, uint32_t col, int width) {
    if (table) {
        lv_table_set_column_width((lv_obj_t *)table, col, (int32_t)width);
    }
}

/* Chart */
EULVGL_API uintptr_t eulvgl_chart_create(uintptr_t parent, int chart_type, uint32_t point_count) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *chart = lv_chart_create(resolve_parent(parent));
    if (!chart) {
        return 0;
    }
    lv_chart_type_t lt = LV_CHART_TYPE_LINE;
    switch (chart_type) {
        case EULVGL_CHART_TYPE_NONE:    lt = LV_CHART_TYPE_NONE; break;
        case EULVGL_CHART_TYPE_BAR:     lt = LV_CHART_TYPE_BAR; break;
        case EULVGL_CHART_TYPE_SCATTER: lt = LV_CHART_TYPE_SCATTER; break;
        default:                        lt = LV_CHART_TYPE_LINE; break;
    }
    lv_chart_set_type(chart, lt);
    if (point_count > 0) {
        lv_chart_set_point_count(chart, point_count);
    }
    return (uintptr_t)chart;
}

EULVGL_API void eulvgl_chart_set_range(uintptr_t chart, int min_val, int max_val) {
    if (chart) {
        lv_chart_set_axis_range((lv_obj_t *)chart, LV_CHART_AXIS_PRIMARY_Y, (int32_t)min_val, (int32_t)max_val);
    }
}

EULVGL_API uintptr_t eulvgl_chart_add_series(uintptr_t chart, uint32_t color_rgb) {
    if (!chart) {
        return 0;
    }
    return (uintptr_t)lv_chart_add_series((lv_obj_t *)chart, lv_color_hex(color_rgb), LV_CHART_AXIS_PRIMARY_Y);
}

EULVGL_API void eulvgl_chart_set_next_value(uintptr_t chart, uintptr_t series, int value) {
    if (chart && series) {
        lv_chart_set_next_value((lv_obj_t *)chart, (lv_chart_series_t *)series, (int32_t)value);
    }
}

EULVGL_API void eulvgl_chart_refresh(uintptr_t chart) {
    if (chart) {
        lv_chart_refresh((lv_obj_t *)chart);
    }
}

/* TabView */
EULVGL_API uintptr_t eulvgl_tabview_create(uintptr_t parent) {
    return g_state.lvgl_inited ? (uintptr_t)lv_tabview_create(resolve_parent(parent)) : 0;
}

EULVGL_API uintptr_t eulvgl_tabview_add_tab(uintptr_t tv, const char *name) {
    return (tv && name) ? (uintptr_t)lv_tabview_add_tab((lv_obj_t *)tv, name) : 0;
}

EULVGL_API void eulvgl_tabview_set_active(uintptr_t tv, uint32_t index, int anim) {
    if (tv) {
        lv_tabview_set_active((lv_obj_t *)tv, index, anim ? LV_ANIM_ON : LV_ANIM_OFF);
    }
}

EULVGL_API uint32_t eulvgl_tabview_get_active(uintptr_t tv) {
    return tv ? lv_tabview_get_tab_active((lv_obj_t *)tv) : 0;
}

/* MsgBox */
EULVGL_API uintptr_t eulvgl_msgbox_create(const char *title, const char *body, int add_close_btn) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *mb = lv_msgbox_create(NULL);
    if (!mb) {
        return 0;
    }
    if (title) {
        lv_msgbox_add_title(mb, title);
    }
    if (body) {
        lv_msgbox_add_text(mb, body);
    }
    if (add_close_btn) {
        lv_obj_t *cb = lv_msgbox_add_close_button(mb);
        /* Avoid triggering lv_group_refocus() on close, which jumps hidden TabViews. */
        if (cb) {
            lv_group_remove_obj(cb);
        }
    }
    return (uintptr_t)mb;
}

EULVGL_API uintptr_t eulvgl_msgbox_add_button(uintptr_t mbox, const char *text) {
    if (!mbox || !text) {
        return 0;
    }
    lv_obj_t *btn = lv_msgbox_add_footer_button((lv_obj_t *)mbox, text);
    if (btn) {
        lv_group_remove_obj(btn);
    }
    return (uintptr_t)btn;
}

EULVGL_API void eulvgl_msgbox_close(uintptr_t mbox) {
    if (mbox) {
        lv_msgbox_close((lv_obj_t *)mbox);
    }
}

/* Spinner & Arc */
EULVGL_API uintptr_t eulvgl_spinner_create(uintptr_t parent, uint32_t spin_time_ms, uint32_t arc_deg) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *sp = lv_spinner_create(resolve_parent(parent));
    if (sp && spin_time_ms > 0) {
        lv_spinner_set_anim_params(sp, spin_time_ms, arc_deg > 0 ? arc_deg : 60U);
    }
    return (uintptr_t)sp;
}

EULVGL_API uintptr_t eulvgl_arc_create(uintptr_t parent, int min_val, int max_val, int val) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *arc = lv_arc_create(resolve_parent(parent));
    if (!arc) {
        return 0;
    }
    lv_arc_set_range(arc, (int32_t)min_val, (int32_t)max_val);
    lv_arc_set_value(arc, (int32_t)val);
    return (uintptr_t)arc;
}

EULVGL_API void eulvgl_arc_set_value(uintptr_t arc, int val) {
    if (arc) {
        lv_arc_set_value((lv_obj_t *)arc, (int32_t)val);
    }
}

EULVGL_API int eulvgl_arc_get_value(uintptr_t arc) {
    return arc ? (int)lv_arc_get_value((lv_obj_t *)arc) : 0;
}

/* ============================================================================
 * Public API — Geometry, Flexbox & Grid Layout
 * ============================================================================ */

EULVGL_API int eulvgl_size_percent(int pct) {
    return (int)LV_PCT(pct);
}

EULVGL_API int eulvgl_size_content(void) {
    return (int)LV_SIZE_CONTENT;
}

EULVGL_API int eulvgl_grid_fr(int weight) {
    return (int)LV_GRID_FR(weight);
}

EULVGL_API int eulvgl_grid_content(void) {
    return (int)LV_GRID_CONTENT;
}

EULVGL_API void eulvgl_obj_set_size(uintptr_t obj, int w, int h) {
    if (obj) {
        lv_obj_set_size((lv_obj_t *)obj, (int32_t)w, (int32_t)h);
    }
}

EULVGL_API void eulvgl_obj_set_width(uintptr_t obj, int w) {
    if (obj) {
        lv_obj_set_width((lv_obj_t *)obj, (int32_t)w);
    }
}

EULVGL_API void eulvgl_obj_set_height(uintptr_t obj, int h) {
    if (obj) {
        lv_obj_set_height((lv_obj_t *)obj, (int32_t)h);
    }
}

EULVGL_API int eulvgl_obj_get_width(uintptr_t obj) {
    return obj ? (int)lv_obj_get_width((lv_obj_t *)obj) : 0;
}

EULVGL_API int eulvgl_obj_get_height(uintptr_t obj) {
    return obj ? (int)lv_obj_get_height((lv_obj_t *)obj) : 0;
}

EULVGL_API int eulvgl_obj_get_x(uintptr_t obj) {
    return obj ? (int)lv_obj_get_x((lv_obj_t *)obj) : 0;
}

EULVGL_API int eulvgl_obj_get_y(uintptr_t obj) {
    return obj ? (int)lv_obj_get_y((lv_obj_t *)obj) : 0;
}

EULVGL_API void eulvgl_obj_set_pos(uintptr_t obj, int x, int y) {
    if (obj) {
        lv_obj_set_pos((lv_obj_t *)obj, (int32_t)x, (int32_t)y);
    }
}

EULVGL_API void eulvgl_obj_center(uintptr_t obj) {
    if (obj) {
        lv_obj_center((lv_obj_t *)obj);
    }
}

EULVGL_API void eulvgl_obj_align(uintptr_t obj, int align, int x_ofs, int y_ofs) {
    if (obj) {
        lv_obj_align((lv_obj_t *)obj, map_align(align), (int32_t)x_ofs, (int32_t)y_ofs);
    }
}

EULVGL_API void eulvgl_obj_set_flex_flow(uintptr_t obj, int flow) {
    if (!obj) {
        return;
    }
    lv_flex_flow_t ff = LV_FLEX_FLOW_ROW;
    switch (flow) {
        case EULVGL_FLEX_COLUMN:      ff = LV_FLEX_FLOW_COLUMN; break;
        case EULVGL_FLEX_ROW_WRAP:    ff = LV_FLEX_FLOW_ROW_WRAP; break;
        case EULVGL_FLEX_COLUMN_WRAP: ff = LV_FLEX_FLOW_COLUMN_WRAP; break;
        default:                      ff = LV_FLEX_FLOW_ROW; break;
    }
    lv_obj_set_flex_flow((lv_obj_t *)obj, ff);
}

EULVGL_API void eulvgl_obj_set_flex_align(uintptr_t obj, int main_place, int cross_place, int track_cross) {
    if (obj) {
        lv_obj_set_flex_align((lv_obj_t *)obj,
                              map_flex_align(main_place),
                              map_flex_align(cross_place),
                              map_flex_align(track_cross));
    }
}

EULVGL_API void eulvgl_obj_set_flex_grow(uintptr_t obj, int grow) {
    if (obj) {
        lv_obj_set_flex_grow((lv_obj_t *)obj, (uint8_t)(grow < 0 ? 0 : (grow > 255 ? 255 : grow)));
    }
}

EULVGL_API int eulvgl_obj_set_grid(uintptr_t obj, const int32_t *col_dsc, int col_count,
                                   const int32_t *row_dsc, int row_count) {
    if (!obj || !col_dsc || col_count <= 0 || !row_dsc || row_count <= 0) {
        return -1;
    }
    eulvgl_grid_data_t *gd = (eulvgl_grid_data_t *)calloc(1, sizeof(eulvgl_grid_data_t));
    if (!gd) {
        return -1;
    }
    gd->col_dsc = (int32_t *)malloc(((size_t)col_count + 1U) * sizeof(int32_t));
    gd->row_dsc = (int32_t *)malloc(((size_t)row_count + 1U) * sizeof(int32_t));
    if (!gd->col_dsc || !gd->row_dsc) {
        free(gd->col_dsc);
        free(gd->row_dsc);
        free(gd);
        return -1;
    }
    memcpy(gd->col_dsc, col_dsc, (size_t)col_count * sizeof(int32_t));
    gd->col_dsc[col_count] = LV_GRID_TEMPLATE_LAST;
    memcpy(gd->row_dsc, row_dsc, (size_t)row_count * sizeof(int32_t));
    gd->row_dsc[row_count] = LV_GRID_TEMPLATE_LAST;

    lv_obj_set_grid_dsc_array((lv_obj_t *)obj, gd->col_dsc, gd->row_dsc);
    lv_obj_add_event_cb((lv_obj_t *)obj, eulvgl_grid_delete_cb, LV_EVENT_DELETE, gd);
    return 0;
}

EULVGL_API void eulvgl_obj_set_grid_cell(uintptr_t obj, int col_align, int col_pos, int col_span,
                                         int row_align, int row_pos, int row_span) {
    if (obj) {
        lv_obj_set_grid_cell((lv_obj_t *)obj,
                             map_grid_align(col_align), (int32_t)col_pos, (int32_t)col_span,
                             map_grid_align(row_align), (int32_t)row_pos, (int32_t)row_span);
    }
}

/* ============================================================================
 * Public API — Styling
 * ============================================================================ */

EULVGL_API void eulvgl_obj_set_pad_all(uintptr_t obj, int pad) {
    if (obj) {
        lv_obj_set_style_pad_all((lv_obj_t *)obj, (int32_t)pad, 0);
    }
}

EULVGL_API void eulvgl_obj_set_pad(uintptr_t obj, int top, int right, int bottom, int left) {
    if (obj) {
        lv_obj_set_style_pad_top((lv_obj_t *)obj, (int32_t)top, 0);
        lv_obj_set_style_pad_right((lv_obj_t *)obj, (int32_t)right, 0);
        lv_obj_set_style_pad_bottom((lv_obj_t *)obj, (int32_t)bottom, 0);
        lv_obj_set_style_pad_left((lv_obj_t *)obj, (int32_t)left, 0);
    }
}

EULVGL_API void eulvgl_obj_set_pad_gap(uintptr_t obj, int row_gap, int col_gap) {
    if (obj) {
        lv_obj_set_style_pad_row((lv_obj_t *)obj, (int32_t)row_gap, 0);
        lv_obj_set_style_pad_column((lv_obj_t *)obj, (int32_t)col_gap, 0);
    }
}

EULVGL_API void eulvgl_obj_set_margin_all(uintptr_t obj, int margin) {
    if (obj) {
        lv_obj_set_style_margin_all((lv_obj_t *)obj, (int32_t)margin, 0);
    }
}

EULVGL_API void eulvgl_obj_set_margin(uintptr_t obj, int top, int right, int bottom, int left) {
    if (obj) {
        lv_obj_set_style_margin_top((lv_obj_t *)obj, (int32_t)top, 0);
        lv_obj_set_style_margin_right((lv_obj_t *)obj, (int32_t)right, 0);
        lv_obj_set_style_margin_bottom((lv_obj_t *)obj, (int32_t)bottom, 0);
        lv_obj_set_style_margin_left((lv_obj_t *)obj, (int32_t)left, 0);
    }
}

EULVGL_API void eulvgl_obj_set_bg_color(uintptr_t obj, uint32_t rgb, int opa) {
    if (obj) {
        lv_obj_set_style_bg_color((lv_obj_t *)obj, lv_color_hex(rgb), 0);
        lv_obj_set_style_bg_opa((lv_obj_t *)obj, (lv_opa_t)(opa < 0 ? 0 : (opa > 255 ? 255 : opa)), 0);
    }
}

EULVGL_API void eulvgl_obj_set_text_color(uintptr_t obj, uint32_t rgb) {
    if (obj) {
        lv_obj_set_style_text_color((lv_obj_t *)obj, lv_color_hex(rgb), 0);
    }
}

EULVGL_API void eulvgl_obj_set_border(uintptr_t obj, int width, uint32_t rgb, int opa) {
    if (obj) {
        lv_obj_set_style_border_width((lv_obj_t *)obj, (int32_t)width, 0);
        lv_obj_set_style_border_color((lv_obj_t *)obj, lv_color_hex(rgb), 0);
        lv_obj_set_style_border_opa((lv_obj_t *)obj, (lv_opa_t)(opa < 0 ? 0 : (opa > 255 ? 255 : opa)), 0);
    }
}

EULVGL_API void eulvgl_obj_set_radius(uintptr_t obj, int radius) {
    if (obj) {
        lv_obj_set_style_radius((lv_obj_t *)obj, (int32_t)radius, 0);
    }
}

EULVGL_API void eulvgl_obj_set_opa(uintptr_t obj, int opa) {
    if (obj) {
        lv_obj_set_style_opa((lv_obj_t *)obj, (lv_opa_t)(opa < 0 ? 0 : (opa > 255 ? 255 : opa)), 0);
    }
}

EULVGL_API void eulvgl_obj_set_font_size(uintptr_t obj, int px) {
    if (obj) {
        lv_obj_set_style_text_font((lv_obj_t *)obj, pick_font(px), 0);
    }
}

EULVGL_API void eulvgl_obj_set_shadow(uintptr_t obj, int width, int ofs_x, int ofs_y, uint32_t rgb, int opa) {
    if (obj) {
        lv_obj_set_style_shadow_width((lv_obj_t *)obj, (int32_t)width, 0);
        lv_obj_set_style_shadow_offset_x((lv_obj_t *)obj, (int32_t)ofs_x, 0);
        lv_obj_set_style_shadow_offset_y((lv_obj_t *)obj, (int32_t)ofs_y, 0);
        lv_obj_set_style_shadow_color((lv_obj_t *)obj, lv_color_hex(rgb), 0);
        lv_obj_set_style_shadow_opa((lv_obj_t *)obj, (lv_opa_t)(opa < 0 ? 0 : (opa > 255 ? 255 : opa)), 0);
    }
}

/* ============================================================================
 * Public API — Events (C callback + zero-callback queue)
 * ============================================================================ */

static int register_event_internal(uintptr_t obj, int event_code, eulvgl_event_cb cb,
                                   uintptr_t user_data, bool use_queue) {
    if (!g_state.lvgl_inited || !obj) {
        return 0;
    }
    if (!use_queue && !cb) {
        return 0;
    }
    eulvgl_ev_reg_t *reg = (eulvgl_ev_reg_t *)calloc(1, sizeof(eulvgl_ev_reg_t));
    if (!reg) {
        return 0;
    }
    reg->id = g_state.next_ev_reg_id++;
    reg->obj = (lv_obj_t *)obj;
    reg->event_code = event_code;
    reg->cb = cb;
    reg->user_data = user_data;
    reg->use_queue = use_queue;
    reg->active = true;
    /* Subscribe to LV_EVENT_ALL so we also receive LV_EVENT_DELETE for cleanup. */
    reg->dsc = lv_obj_add_event_cb((lv_obj_t *)obj, eulvgl_event_trampoline, LV_EVENT_ALL, reg);
    if (!reg->dsc) {
        free(reg);
        return 0;
    }
    reg->next = g_state.ev_regs;
    g_state.ev_regs = reg;
    return reg->id;
}

EULVGL_API int eulvgl_on_event(uintptr_t obj, int event_code, eulvgl_event_cb cb, uintptr_t user_data) {
    return register_event_internal(obj, event_code, cb, user_data, false);
}

EULVGL_API void eulvgl_off_event(int reg_id) {
    if (reg_id <= 0) {
        return;
    }
    eulvgl_ev_reg_t *reg = g_state.ev_regs;
    while (reg) {
        if (reg->id == reg_id) {
            reg->active = false;
            if (reg->obj && reg->dsc) {
                lv_obj_remove_event_dsc(reg->obj, reg->dsc);
            }
            eulvgl_remove_ev_reg_node(reg);
            return;
        }
        reg = reg->next;
    }
}

EULVGL_API int eulvgl_bind_event(uintptr_t obj, int event_code, uintptr_t tag) {
    return register_event_internal(obj, event_code, NULL, tag, true);
}

EULVGL_API int eulvgl_poll_event(void) {
    if (g_state.ev_q_tail == g_state.ev_q_head) {
        return 0;
    }
    g_state.last_ev = g_state.ev_q[g_state.ev_q_tail];
    g_state.ev_q_tail = (g_state.ev_q_tail + 1) % EULVGL_EV_Q_SIZE;
    return 1;
}

EULVGL_API uintptr_t eulvgl_event_obj(void) {
    return g_state.last_ev.obj;
}

EULVGL_API int eulvgl_event_code(void) {
    return g_state.last_ev.code;
}

EULVGL_API uintptr_t eulvgl_event_tag(void) {
    return g_state.last_ev.tag;
}
