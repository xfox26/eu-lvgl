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

#define EULVGL_VERSION_STR "0.1.0-dev"
#define EULVGL_ERR_BUF_SIZE 256

/* ============================================================================
 * Thread-local error buffer (Win32 native TLS avoids libwinpthread-1.dll;
 * see [EINS-013]).
 * ============================================================================ */

#if defined(_WIN32)
static DWORD g_err_tls_index = TLS_OUT_OF_INDEXES;
static INIT_ONCE g_err_tls_once = INIT_ONCE_STATIC_INIT;

static BOOL CALLBACK eulvgl_init_err_tls(PINIT_ONCE once, PVOID param, PVOID *ctx) {
    (void)once;
    (void)param;
    (void)ctx;
    g_err_tls_index = TlsAlloc();
    return g_err_tls_index != TLS_OUT_OF_INDEXES;
}

static char *eulvgl_err_buf(void) {
    if (!InitOnceExecuteOnce(&g_err_tls_once, eulvgl_init_err_tls, NULL, NULL)) {
        return NULL;
    }
    char *buf = (char *)TlsGetValue(g_err_tls_index);
    if (!buf) {
        buf = (char *)calloc(1, EULVGL_ERR_BUF_SIZE);
        if (!buf) {
            return NULL;
        }
        TlsSetValue(g_err_tls_index, buf);
    }
    return buf;
}

BOOL WINAPI DllMain(HINSTANCE hinst, DWORD reason, LPVOID reserved) {
    (void)hinst;
    (void)reserved;
    if (reason == DLL_THREAD_DETACH && g_err_tls_index != TLS_OUT_OF_INDEXES) {
        char *buf = (char *)TlsGetValue(g_err_tls_index);
        if (buf) {
            free(buf);
            TlsSetValue(g_err_tls_index, NULL);
        }
    } else if (reason == DLL_PROCESS_DETACH && g_err_tls_index != TLS_OUT_OF_INDEXES) {
        char *buf = (char *)TlsGetValue(g_err_tls_index);
        if (buf) {
            free(buf);
        }
        TlsFree(g_err_tls_index);
        g_err_tls_index = TLS_OUT_OF_INDEXES;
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
static pthread_key_t g_err_tls_key;
static pthread_once_t g_err_tls_once = PTHREAD_ONCE_INIT;

static void eulvgl_init_err_tls(void) {
    (void)pthread_key_create(&g_err_tls_key, free);
}

static char *eulvgl_err_buf(void) {
    (void)pthread_once(&g_err_tls_once, eulvgl_init_err_tls);
    char *buf = (char *)pthread_getspecific(g_err_tls_key);
    if (!buf) {
        buf = (char *)calloc(1, EULVGL_ERR_BUF_SIZE);
        if (!buf) {
            return NULL;
        }
        (void)pthread_setspecific(g_err_tls_key, buf);
    }
    return buf;
}
#endif

static void eulvgl_set_error(const char *fmt, ...) {
    char *buf = eulvgl_err_buf();
    if (!buf) {
        return;
    }
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, EULVGL_ERR_BUF_SIZE, fmt, ap);
    va_end(ap);
}

static void eulvgl_clear_error(void) {
    char *buf = eulvgl_err_buf();
    if (buf) {
        buf[0] = '\0';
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
 * Main-thread SDL3 + LVGL state
 * ============================================================================ */

typedef struct {
    SDL_Window   *window;
    SDL_Renderer *renderer;
    SDL_Texture  *texture;
    lv_display_t *disp;
    lv_indev_t   *mouse_indev;
    uint32_t     *fb;
    int           width;
    int           height;
    int32_t       mouse_x;
    int32_t       mouse_y;
    bool          mouse_pressed;
    bool          lvgl_inited;
    bool          sdl_inited;
    bool          dirty;
} eulvgl_state_t;

static eulvgl_state_t g_state;
static char g_lvgl_ver_buf[32];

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

    g_state.dirty = true;
    lv_display_flush_ready(disp);
}

static void eulvgl_mouse_read_cb(lv_indev_t *indev, lv_indev_data_t *data) {
    (void)indev;
    data->point.x = g_state.mouse_x;
    data->point.y = g_state.mouse_y;
    data->state = g_state.mouse_pressed ? LV_INDEV_STATE_PRESSED : LV_INDEV_STATE_RELEASED;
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

        case SDL_EVENT_WINDOW_RESIZED: {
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
                }
            }
            break;
        }

        default:
            break;
    }
}

/* ============================================================================
 * Public API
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
    const char *buf = eulvgl_err_buf();
    return buf ? buf : "";
}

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

    /* Renderer may be unavailable under some headless drivers; keep working with fb only. */
    g_state.renderer = SDL_CreateRenderer(g_state.window, NULL);
    if (eulvgl_recreate_framebuffer(width, height) != 0) {
        eulvgl_shutdown();
        return -1;
    }

    lv_init();
    g_state.lvgl_inited = true;
    lv_tick_set_cb(eulvgl_tick_get);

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

    lv_theme_t *theme = lv_theme_default_init(
        g_state.disp,
        lv_palette_main(LV_PALETTE_BLUE),
        lv_palette_main(LV_PALETTE_TEAL),
        dark_mode != 0,
        LV_FONT_DEFAULT
    );
    lv_display_set_theme(g_state.disp, theme);

    g_state.mouse_indev = lv_indev_create();
    if (g_state.mouse_indev) {
        lv_indev_set_type(g_state.mouse_indev, LV_INDEV_TYPE_POINTER);
        lv_indev_set_read_cb(g_state.mouse_indev, eulvgl_mouse_read_cb);
        lv_indev_set_display(g_state.mouse_indev, g_state.disp);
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

EULVGL_API void eulvgl_shutdown(void) {
    /* RISK-061: stop accepting wake pushes BEFORE SDL_Quit(). */
    WAKE_LOCK();
    atomic_store_explicit(&g_running, 0, memory_order_release);
    g_wake_event_type = 0;
    WAKE_UNLOCK();

    if (g_state.lvgl_inited) {
        lv_deinit();
        g_state.lvgl_inited = false;
        g_state.disp = NULL;
        g_state.mouse_indev = NULL;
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
}

/* ============================================================================
 * Minimal Widget Primitives (Phase 1)
 * ============================================================================ */

EULVGL_API uintptr_t eulvgl_screen_active(void) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    return (uintptr_t)lv_screen_active();
}

EULVGL_API uintptr_t eulvgl_label_create(uintptr_t parent, const char *text) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *p = parent ? (lv_obj_t *)parent : lv_screen_active();
    lv_obj_t *lbl = lv_label_create(p);
    if (!lbl) {
        return 0;
    }
    if (text) {
        lv_label_set_text(lbl, text);
    }
    return (uintptr_t)lbl;
}

EULVGL_API uintptr_t eulvgl_button_create(uintptr_t parent, const char *text) {
    if (!g_state.lvgl_inited) {
        return 0;
    }
    lv_obj_t *p = parent ? (lv_obj_t *)parent : lv_screen_active();
    lv_obj_t *btn = lv_button_create(p);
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

EULVGL_API void eulvgl_obj_center(uintptr_t obj) {
    if (obj) {
        lv_obj_center((lv_obj_t *)obj);
    }
}

EULVGL_API void eulvgl_obj_set_pos(uintptr_t obj, int x, int y) {
    if (obj) {
        lv_obj_set_pos((lv_obj_t *)obj, (int32_t)x, (int32_t)y);
    }
}
