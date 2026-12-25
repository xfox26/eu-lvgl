cmake_minimum_required(VERSION 3.16)

# Derive version string automatically from Git tag (or -DEULVGL_VERSION=...)
if(NOT DEFINED EULVGL_VERSION OR EULVGL_VERSION STREQUAL "")
    find_package(Git QUIET)
    if(GIT_FOUND)
        execute_process(
            COMMAND "${GIT_EXECUTABLE}" describe --tags --always --dirty
            WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
            OUTPUT_VARIABLE EULVGL_GIT_VERSION
            OUTPUT_STRIP_TRAILING_WHITESPACE
            ERROR_QUIET
        )
    endif()
    if(EULVGL_GIT_VERSION)
        string(REGEX REPLACE "^v" "" EULVGL_VERSION "${EULVGL_GIT_VERSION}")
    else()
        set(EULVGL_VERSION "0.0.0-dev")
    endif()
endif()

if(EULVGL_VERSION MATCHES "^([0-9]+\\.[0-9]+\\.[0-9]+)")
    set(EULVGL_SEMVER "${CMAKE_MATCH_1}")
else()
    set(EULVGL_SEMVER "0.0.0")
endif()

project(eulvgl
    VERSION "${EULVGL_SEMVER}"
    LANGUAGES C
)
message(STATUS "eu-lvgl version: ${EULVGL_VERSION} (semver ${EULVGL_SEMVER})")

set(CMAKE_C_STANDARD 99)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# Pinned upstream versions (see THIRD_PARTY_NOTICES.txt)
# SDL3 release-3.4.22 (4efb4a0d95e8187a77f2574d197e6843e483c5bf, zlib)
set(EULVGL_SDL3_VERSION "3.4.22")
set(EULVGL_SDL3_URL "https://github.com/libsdl-org/SDL/releases/download/release-3.4.22/SDL3-3.4.22.tar.gz")
set(EULVGL_SDL3_SHA256 "60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427")

# LVGL v9.6.1 (a57f5f6880774798fed780267f0c7f7ed28e4973, MIT)
set(EULVGL_LVGL_VERSION "9.6.1")
set(EULVGL_LVGL_URL "https://github.com/lvgl/lvgl/archive/refs/tags/v9.6.1.tar.gz")
set(EULVGL_LVGL_SHA256 "5ceff62b9d773b9c7b6e4f5ff062433c38283a5cc902ebff31dcc8ff19d9d7b8")

option(EULVGL_BUILD_TESTS "Build C smoke tests" ON)
option(EULVGL_HEADLESS_ONLY "Allow Linux build without X11/Wayland dev headers (CI/dev smoke only)" OFF)
option(EULVGL_ENABLE_ASAN "Enable AddressSanitizer and UndefinedBehaviorSanitizer" OFF)
option(EULVGL_ENABLE_TSAN "Enable ThreadSanitizer" OFF)

if(EULVGL_ENABLE_ASAN AND EULVGL_ENABLE_TSAN)
    message(FATAL_ERROR "EULVGL_ENABLE_ASAN and EULVGL_ENABLE_TSAN cannot be enabled simultaneously.")
endif()

set(EULVGL_SAN_FLAGS "")
if(EULVGL_ENABLE_ASAN)
    list(APPEND EULVGL_SAN_FLAGS -fsanitize=address,undefined -fno-omit-frame-pointer -g -O1)
elseif(EULVGL_ENABLE_TSAN)
    list(APPEND EULVGL_SAN_FLAGS -fsanitize=thread -fno-omit-frame-pointer -g -O1)
endif()

include(FetchContent)

# ============================================================================
# Slim static SDL3 (RISK-060: audio belongs to eu-audio; disable unused subs)
# ============================================================================
set(SDL_SHARED        OFF CACHE BOOL "" FORCE)
set(SDL_STATIC        ON  CACHE BOOL "" FORCE)
set(SDL_TEST_LIBRARY  OFF CACHE BOOL "" FORCE)
set(SDL_TEST          OFF CACHE BOOL "" FORCE)
set(SDL_TESTS         OFF CACHE BOOL "" FORCE)
set(SDL_EXAMPLES      OFF CACHE BOOL "" FORCE)
set(SDL_INSTALL       OFF CACHE BOOL "" FORCE)

set(SDL_AUDIO         OFF CACHE BOOL "" FORCE)
set(SDL_CAMERA        OFF CACHE BOOL "" FORCE)
set(SDL_HAPTIC        OFF CACHE BOOL "" FORCE)
set(SDL_SENSOR        OFF CACHE BOOL "" FORCE)
set(SDL_JOYSTICK      OFF CACHE BOOL "" FORCE)
set(SDL_GAMEPAD       OFF CACHE BOOL "" FORCE)
set(SDL_HIDAPI        OFF CACHE BOOL "" FORCE)
set(SDL_POWER         OFF CACHE BOOL "" FORCE)
set(SDL_DIALOG        OFF CACHE BOOL "" FORCE)
set(SDL_GPU           OFF CACHE BOOL "" FORCE)
set(SDL_RENDER_GPU    OFF CACHE BOOL "" FORCE)
set(SDL_VULKAN        OFF CACHE BOOL "" FORCE)
set(SDL_RENDER_VULKAN OFF CACHE BOOL "" FORCE)
set(SDL_TRAY          OFF CACHE BOOL "" FORCE)
set(SDL_X11_XTEST     OFF CACHE BOOL "" FORCE)
set(SDL_UNIX_CONSOLE_BUILD ${EULVGL_HEADLESS_ONLY} CACHE BOOL "" FORCE)

set(SDL_VIDEO         ON  CACHE BOOL "" FORCE)
set(SDL_RENDER        ON  CACHE BOOL "" FORCE)
set(SDL_EVENTS        ON  CACHE BOOL "" FORCE)
set(SDL_SHARED_DEFAULT OFF)
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

FetchContent_Declare(
    sdl3
    URL "${EULVGL_SDL3_URL}"
    URL_HASH "SHA256=${EULVGL_SDL3_SHA256}"
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
    PATCH_COMMAND "${CMAKE_COMMAND}" "-DSDL3_SRC_DIR=<SOURCE_DIR>" -P "${CMAKE_CURRENT_SOURCE_DIR}/patch_sdl3.cmake"
)

# ============================================================================
# Static LVGL 9.x — pure C99 build using c_src/lv_conf.h (no C++ / ThorVG)
# ============================================================================
FetchContent_Declare(
    lvgl
    URL "${EULVGL_LVGL_URL}"
    URL_HASH "SHA256=${EULVGL_LVGL_SHA256}"
    DOWNLOAD_EXTRACT_TIMESTAMP TRUE
    SOURCE_SUBDIR eulvgl_skip_upstream_cmake
)

FetchContent_MakeAvailable(sdl3 lvgl)

file(GLOB_RECURSE EULVGL_LVGL_SOURCES "${lvgl_SOURCE_DIR}/src/*.c")
add_library(lvgl_static STATIC ${EULVGL_LVGL_SOURCES})
target_include_directories(lvgl_static
    PUBLIC "${lvgl_SOURCE_DIR}"
    PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}"
)
target_compile_definitions(lvgl_static PUBLIC
    LV_CONF_INCLUDE_SIMPLE
)
set_target_properties(lvgl_static PROPERTIES
    C_STANDARD 99
    C_STANDARD_REQUIRED ON
    C_VISIBILITY_PRESET hidden
    POSITION_INDEPENDENT_CODE ON
)
if(NOT MSVC)
    target_compile_options(lvgl_static PRIVATE -w)
endif()
if(EULVGL_SAN_FLAGS)
    target_compile_options(lvgl_static PRIVATE ${EULVGL_SAN_FLAGS})
endif()

# Keep third-party build output clean and apply sanitizers consistently
if(TARGET SDL3-static)
    set_target_properties(SDL3-static PROPERTIES
        C_VISIBILITY_PRESET hidden
        POSITION_INDEPENDENT_CODE ON
    )
    if(EULVGL_SAN_FLAGS)
        target_compile_options(SDL3-static PRIVATE ${EULVGL_SAN_FLAGS})
    endif()
    if(MINGW)
        target_compile_definitions(SDL3-static PRIVATE _WIN32_WINNT=0x0600)
    endif()
endif()

# ============================================================================
# Self-contained shared library: libeulvgl.so (Linux) / eulvgl.dll (Windows)
# ============================================================================
add_library(eulvgl SHARED
    eulvgl.c
)
target_include_directories(eulvgl
    PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}"
)
target_compile_definitions(eulvgl PRIVATE
    EULVGL_EXPORTS
    LV_CONF_INCLUDE_SIMPLE
    EULVGL_VERSION_STR="${EULVGL_VERSION}"
)
target_link_libraries(eulvgl PRIVATE
    lvgl_static
    SDL3::SDL3-static
)

set_target_properties(eulvgl PROPERTIES
    OUTPUT_NAME "eulvgl"
    PREFIX "${CMAKE_SHARED_LIBRARY_PREFIX}"
    C_STANDARD 99
    C_STANDARD_REQUIRED ON
    C_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON
    VERSION "${PROJECT_VERSION}"
    SOVERSION "${PROJECT_VERSION_MAJOR}"
)

if(MSVC)
    target_compile_options(eulvgl PRIVATE /W4)
else()
    target_compile_options(eulvgl PRIVATE -Wall -Wextra -Wpedantic)
endif()

if(WIN32)
    set_target_properties(eulvgl PROPERTIES PREFIX "")
    if(MINGW)
        target_compile_definitions(eulvgl PRIVATE _WIN32_WINNT=0x0600)
        target_link_options(eulvgl PRIVATE -static-libgcc -Wl,--kill-at -Wl,--exclude-libs,ALL)
    endif()
else()
    target_compile_options(eulvgl PRIVATE -pthread)
    target_link_options(eulvgl PRIVATE -pthread -Wl,--exclude-libs,ALL)
    target_link_libraries(eulvgl PRIVATE m dl)
endif()

if(EULVGL_SAN_FLAGS)
    target_compile_options(eulvgl PRIVATE ${EULVGL_SAN_FLAGS})
    target_link_options(eulvgl PRIVATE ${EULVGL_SAN_FLAGS})
endif()

# ============================================================================
# Headless smoke test (SDL_VIDEODRIVER=dummy)
# ============================================================================
if(EULVGL_BUILD_TESTS)
    enable_testing()
    add_executable(test_smoke test_smoke.c)
    target_include_directories(test_smoke PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
    target_link_libraries(test_smoke PRIVATE eulvgl)
    if(NOT MSVC)
        target_compile_options(test_smoke PRIVATE -Wall -Wextra -Wpedantic)
    endif()
    if(WIN32 AND MINGW)
        target_link_options(test_smoke PRIVATE -static-libgcc)
    elseif(NOT WIN32)
        target_compile_options(test_smoke PRIVATE -pthread)
        target_link_options(test_smoke PRIVATE -pthread)
    endif()
    if(EULVGL_SAN_FLAGS)
        target_compile_options(test_smoke PRIVATE ${EULVGL_SAN_FLAGS})
        target_link_options(test_smoke PRIVATE ${EULVGL_SAN_FLAGS})
    endif()
    add_test(NAME test_smoke COMMAND test_smoke)
    set_tests_properties(test_smoke PROPERTIES ENVIRONMENT "SDL_VIDEODRIVER=dummy")

    add_executable(test_threads test_threads.c)
    target_include_directories(test_threads PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}")
    target_link_libraries(test_threads PRIVATE eulvgl)
    if(NOT MSVC)
        target_compile_options(test_threads PRIVATE -Wall -Wextra -Wpedantic)
    endif()
    if(WIN32 AND MINGW)
        target_link_options(test_threads PRIVATE -static-libgcc)
    elseif(NOT WIN32)
        target_compile_options(test_threads PRIVATE -pthread)
        target_link_options(test_threads PRIVATE -pthread)
    endif()
    if(EULVGL_SAN_FLAGS)
        target_compile_options(test_threads PRIVATE ${EULVGL_SAN_FLAGS})
        target_link_options(test_threads PRIVATE ${EULVGL_SAN_FLAGS})
    endif()
    add_test(NAME test_threads COMMAND test_threads)
    set_tests_properties(test_threads PROPERTIES ENVIRONMENT "SDL_VIDEODRIVER=dummy")
endif()
