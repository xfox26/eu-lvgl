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
 * Version & Diagnostics
 * ============================================================================ */

EULVGL_API const char *eulvgl_version(void);
EULVGL_API const char *eulvgl_lvgl_version(void);
EULVGL_API int         eulvgl_sdl_version(void);
EULVGL_API const char *eulvgl_last_error(void);

/* ============================================================================
 * Lifecycle & Event-Driven Loop (Phase 1 core)
 * ============================================================================ */

/**
 * Initialize SDL3 video, register the custom wake event before any workers
 * can run, create window/renderer (or headless dummy surface), and initialize
 * LVGL 9.x with the requested theme.
 *
 * Returns 0 on success, negative on error (details in eulvgl_last_error()).
 */
EULVGL_API int  eulvgl_init(const char *title, int width, int height, int dark_mode);

/**
 * Process LVGL timers/rendering and wait up to `max_wait_ms` for SDL events.
 * Respects LVGL's next timer deadline to stay near 0% CPU when idle.
 *
 * Returns 1 while running, 0 after quit request or shutdown.
 */
EULVGL_API int  eulvgl_step(int max_wait_ms);

/**
 * Thread-safe wake signal to break out of eulvgl_step()'s wait immediately.
 * Guarded by atomic running state + lock so calls during/after shutdown are
 * safe no-ops (RISK-061).
 *
 * Returns 0 if wake event was posted (or safely skipped when not running),
 * negative on SDL push error.
 */
EULVGL_API int  eulvgl_wake(void);

/**
 * Mark runtime stopped, tear down LVGL display/core, destroy SDL resources,
 * and call SDL_Quit(). Safe to call multiple times.
 */
EULVGL_API void eulvgl_shutdown(void);

/* ============================================================================
 * Minimal Widget Primitives (Phase 1 smoke; full shim added in Phase 2)
 * ============================================================================ */

EULVGL_API uintptr_t eulvgl_screen_active(void);
EULVGL_API uintptr_t eulvgl_label_create(uintptr_t parent, const char *text);
EULVGL_API uintptr_t eulvgl_button_create(uintptr_t parent, const char *text);
EULVGL_API void      eulvgl_obj_center(uintptr_t obj);
EULVGL_API void      eulvgl_obj_set_pos(uintptr_t obj, int x, int y);

#ifdef __cplusplus
}
#endif

#endif /* EULVGL_H */
