# Remove unused CXX requirement on Windows MinGW builds (GameInput is disabled;
# pure C99 avoids requiring g++-mingw-w64 or risking libstdc++ DLL deps).
if(DEFINED SDL3_SRC_DIR AND EXISTS "${SDL3_SRC_DIR}/CMakeLists.txt")
    file(READ "${SDL3_SRC_DIR}/CMakeLists.txt" _sdl_cmake)
    set(_orig "${_sdl_cmake}")
    string(REPLACE
        "elseif(WINDOWS)\n  enable_language(CXX)"
        "elseif(WINDOWS)\n  # eu-lvgl: C-only build (GameInput disabled)"
        _sdl_cmake "${_sdl_cmake}"
    )
    string(REPLACE
        "\"\${SDL3_SOURCE_DIR}/src/core/windows/*.cpp\""
        ""
        _sdl_cmake "${_sdl_cmake}"
    )
    string(REPLACE
        "\"\${SDL3_SOURCE_DIR}/src/video/windows/SDL_windowsgameinput.cpp\""
        ""
        _sdl_cmake "${_sdl_cmake}"
    )
    string(REPLACE
        "\"\${SDL3_SOURCE_DIR}/src/core/windows/pch_cpp.cpp\""
        ""
        _sdl_cmake "${_sdl_cmake}"
    )
    if(NOT _sdl_cmake STREQUAL _orig)
        file(WRITE "${SDL3_SRC_DIR}/CMakeLists.txt" "${_sdl_cmake}")
        message(STATUS "Patched SDL3 CMakeLists.txt for C-only Windows build")
    endif()
endif()
