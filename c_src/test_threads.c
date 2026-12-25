#include "eulvgl.h"

#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>

#if defined(_WIN32)
  #ifndef WIN32_LEAN_AND_MEAN
    #define WIN32_LEAN_AND_MEAN
  #endif
  #include <windows.h>
  typedef HANDLE thread_t;
  #define THREAD_FN DWORD WINAPI
  static int thread_start(thread_t *t, LPTHREAD_START_ROUTINE fn, void *arg) {
      *t = CreateThread(NULL, 0, fn, arg, 0, NULL);
      return (*t != NULL) ? 0 : -1;
  }
  static void thread_join(thread_t t) {
      WaitForSingleObject(t, INFINITE);
      CloseHandle(t);
  }
#else
  #include <pthread.h>
  typedef pthread_t thread_t;
  #define THREAD_FN void *
  static int thread_start(thread_t *t, void *(*fn)(void *), void *arg) {
      return pthread_create(t, NULL, fn, arg);
  }
  static void thread_join(thread_t t) {
      pthread_join(t, NULL);
  }
#endif

#define NUM_WORKERS 4
#define WAKE_ITERS  150
#define CYCLES      3

static atomic_int g_stop_workers = 0;
static atomic_int g_errors = 0;

static THREAD_FN wake_worker(void *arg) {
    (void)arg;
    for (int i = 0; i < WAKE_ITERS; i++) {
        if (atomic_load_explicit(&g_stop_workers, memory_order_acquire)) {
            break;
        }
        /* RISK-061: eulvgl_wake() must be safe before, during, and after shutdown. */
        if (eulvgl_wake() != 0) {
            atomic_fetch_add(&g_errors, 1);
        }
    }
    return 0;
}

int main(void) {
    for (int cycle = 0; cycle < CYCLES; cycle++) {
        atomic_store_explicit(&g_stop_workers, 0, memory_order_release);

        if (eulvgl_init("eu-lvgl thread stress", 320, 240, 1) != 0) {
            fprintf(stderr, "FAIL: eulvgl_init cycle %d: %s\n", cycle, eulvgl_last_error());
            return 1;
        }

        uintptr_t scr = eulvgl_screen_active();
        uintptr_t lbl = eulvgl_label_create(scr, "Stressing eulvgl_wake()");
        eulvgl_obj_center(lbl);

        thread_t workers[NUM_WORKERS];
        for (int w = 0; w < NUM_WORKERS; w++) {
            if (thread_start(&workers[w], wake_worker, NULL) != 0) {
                fprintf(stderr, "FAIL: thread_start %d\n", w);
                eulvgl_shutdown();
                return 1;
            }
        }

        /* Pump UI while workers push concurrent wakes. */
        for (int i = 0; i < 15; i++) {
            if (eulvgl_step(10) != 1) {
                break;
            }
        }

        /* Shut down while workers may still be calling eulvgl_wake()! */
        eulvgl_shutdown();

        for (int w = 0; w < NUM_WORKERS; w++) {
            thread_join(workers[w]);
        }

        /* Confirm wake after shutdown remains a safe no-op. */
        if (eulvgl_wake() != 0) {
            atomic_fetch_add(&g_errors, 1);
        }
    }

    int errs = atomic_load(&g_errors);
    if (errs != 0) {
        fprintf(stderr, "FAIL: test_threads saw %d errors\n", errs);
        return 1;
    }

    printf("PASS: test_threads (%d cycles x %d workers x %d wakes)\n",
           CYCLES, NUM_WORKERS, WAKE_ITERS);
    return 0;
}
