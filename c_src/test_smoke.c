#include "eulvgl.h"

#include <stdio.h>
#include <stdlib.h>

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

    /* Ensure wake before init is a safe no-op (RISK-061). */
    ok &= check(eulvgl_wake() == 0, "wake before init must be a safe no-op");

    ok &= check(eulvgl_init("eu-lvgl smoke", 640, 480, 1) == 0, "eulvgl_init");
    if (!ok) {
        return 1;
    }

    uintptr_t scr = eulvgl_screen_active();
    ok &= check(scr != 0, "screen handle non-zero");

    uintptr_t lbl = eulvgl_label_create(scr, "Hello from eu-lvgl (LVGL 9.x + SDL3)!");
    ok &= check(lbl != 0, "label handle non-zero");
    eulvgl_obj_set_pos(lbl, 24, 24);

    uintptr_t btn = eulvgl_button_create(scr, "Click me");
    ok &= check(btn != 0, "button handle non-zero");
    eulvgl_obj_center(btn);

    ok &= check(eulvgl_wake() == 0, "wake while running");

    for (int i = 0; i < 5; i++) {
        ok &= check(eulvgl_step(16) == 1, "eulvgl_step running");
    }

    eulvgl_shutdown();

    /* Ensure wake and repeated shutdown after quit are safe no-ops (RISK-061). */
    ok &= check(eulvgl_wake() == 0, "wake after shutdown must be a safe no-op");
    eulvgl_shutdown();

    if (ok) {
        printf("PASS: test_smoke\n");
        return 0;
    }
    return 1;
}
