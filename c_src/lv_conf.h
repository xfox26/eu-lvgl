/**
 * @file lv_conf.h
 * @brief LVGL 9.6.1 configuration for eu-lvgl (Threaded Euphoria GUI extension)
 */

#ifndef LV_CONF_H
#define LV_CONF_H

/*============================================================================
 * MEMORY AND STANDARD LIBRARY
 *============================================================================*/

#define LV_USE_STDLIB_MALLOC    LV_STDLIB_CLIB
#define LV_USE_STDLIB_STRING    LV_STDLIB_CLIB
#define LV_USE_STDLIB_SPRINTF   LV_STDLIB_CLIB

#define LV_STDINT_INCLUDE       <stdint.h>
#define LV_STDDEF_INCLUDE       <stddef.h>
#define LV_STDBOOL_INCLUDE      <stdbool.h>
#define LV_INTTYPES_INCLUDE     <inttypes.h>
#define LV_LIMITS_INCLUDE       <limits.h>
#define LV_STDARG_INCLUDE       <stdarg.h>

/*============================================================================
 * OPERATING SYSTEM
 *============================================================================*/

/* Main thread owns LVGL exclusively; workers communicate via channels + wake. */
#define LV_USE_OS               LV_OS_NONE

/*============================================================================
 * DISPLAY / RENDERING
 *============================================================================*/

/* 32-bit true color for SDL3 desktop texture upload. */
#define LV_COLOR_FORMAT_DEFAULT LV_COLOR_FORMAT_XRGB8888
#define LV_DEF_REFR_PERIOD      16
#define LV_DPI_DEF              130

#define LV_USE_THORVG           0
#define LV_USE_THORVG_INTERNAL  0
#define LV_DRAW_SW_DRAW_UNIT_CNT 1
#define LV_DRAW_SW_COMPLEX      1
#define LV_DRAW_SW_CIRCLE_CACHE_SIZE 4

/*============================================================================
 * TEXT / ENCODING / FONTS
 *============================================================================*/

#define LV_TXT_ENC              LV_TXT_ENC_UTF8

#define LV_FONT_MONTSERRAT_12   1
#define LV_FONT_MONTSERRAT_14   1
#define LV_FONT_MONTSERRAT_16   1
#define LV_FONT_MONTSERRAT_18   1
#define LV_FONT_MONTSERRAT_20   1
#define LV_FONT_MONTSERRAT_24   1
#define LV_FONT_UNSCII_16       1
#define LV_FONT_DEFAULT         LV_FONT_DEFAULT_MONTSERRAT_14
#define LV_USE_FONT_PLACEHOLDER 1

/* Pure-C99 TrueType loader (stb_truetype) for native OS Unicode & CJK fonts */
#define LV_USE_TINY_TTF             1
#define LV_TINY_TTF_FILE_SUPPORT    0
#define LV_TINY_TTF_CACHE_GLYPH_CNT 256
#define LV_TINY_TTF_CACHE_KERNING_CNT 256

/*============================================================================
 * LAYOUTS & THEMES
 *============================================================================*/

#define LV_USE_FLEX             1
#define LV_USE_GRID             1

#define LV_USE_THEME_DEFAULT    1
#define LV_THEME_DEFAULT_DARK   1
#define LV_THEME_DEFAULT_GROW   1
#define LV_THEME_DEFAULT_TRANSITION_TIME 80
#define LV_USE_THEME_SIMPLE     1
#define LV_USE_THEME_MONO       0

/*============================================================================
 * WIDGETS
 *============================================================================*/

#define LV_USE_ARC              1
#define LV_USE_BAR              1
#define LV_USE_BUTTON           1
#define LV_USE_BUTTONMATRIX     1
#define LV_USE_CALENDAR         1
#define LV_USE_CANVAS           1
#define LV_USE_CHART            1
#define LV_USE_CHECKBOX         1
#define LV_USE_DROPDOWN         1
#define LV_USE_IMAGE            1
#define LV_USE_IMAGEBUTTON      1
#define LV_USE_KEYBOARD         1
#define LV_USE_LABEL            1
#define LV_USE_LED              1
#define LV_USE_LINE             1
#define LV_USE_LIST             1
#define LV_USE_MENU             1
#define LV_USE_MSGBOX           1
#define LV_USE_ROLLER           1
#define LV_USE_SCALE            1
#define LV_USE_SLIDER           1
#define LV_USE_SPAN             1
#define LV_USE_SPINBOX          1
#define LV_USE_SPINNER          1
#define LV_USE_SWITCH           1
#define LV_USE_TABLE            1
#define LV_USE_TABVIEW          1
#define LV_USE_TEXTAREA         1
#define LV_USE_TILEVIEW         1
#define LV_USE_WIN              1

/*============================================================================
 * DRIVERS & EXTRAS (disabled — eu-lvgl uses its own slim SDL3 bridge)
 *============================================================================*/

#define LV_USE_SDL              0
#define LV_USE_WAYLAND          0
#define LV_USE_X11              0
#define LV_USE_WINDOWS          0
#define LV_USE_BARCODE          0
#define LV_USE_QRCODE           0
#define LV_USE_LOG              0
#define LV_USE_SYSMON           0
#define LV_USE_PERF_MONITOR     0
#define LV_USE_MEM_MONITOR      0
#define LV_USE_OBSERVER         1

/*============================================================================
 * ASSERTS / EXAMPLES / DEMOS
 *============================================================================*/

#define LV_USE_ASSERT_MALLOC    0
#define LV_USE_ASSERT_NULL      0
#define LV_USE_ASSERT_STYLE     0
#define LV_USE_ASSERT_MEM_INTEGRITY 0
#define LV_USE_ASSERT_OBJ       0

#define LV_BUILD_EXAMPLES       0
#define LV_BUILD_DEMOS          0

#endif /* LV_CONF_H */
