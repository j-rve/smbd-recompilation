foreach(option IN ITEMS SDL_TEST_LIBRARY SDL_TESTS SDL_EXAMPLES SDL_INSTALL SDL_GPU SDL_OPENGL SDL_OPENGLES)
    set(${option} OFF CACHE BOOL "" FORCE)
endforeach()
set(SDL_RENDER OFF CACHE BOOL "" FORCE)
if(WIN32)
    set(SDL_SHARED OFF CACHE BOOL "" FORCE)
    set(SDL_STATIC ON CACHE BOOL "" FORCE)
    set(SDL_VULKAN OFF CACHE BOOL "" FORCE)
elseif(SMBD_LINUX_INSTALLER)
    # The Linux installer is one self-contained executable drawn by SDL's
    # software renderer, so it needs no GPU driver. It has its own build tree.
    set(SDL_SHARED OFF CACHE BOOL "" FORCE)
    set(SDL_STATIC ON CACHE BOOL "" FORCE)
    set(SDL_RENDER ON CACHE BOOL "" FORCE)
    set(SDL_VULKAN OFF CACHE BOOL "" FORCE)
else()
    # The renderer and the DXVK WSI must see the same SDL window objects.
    set(SDL_SHARED ON CACHE BOOL "" FORCE)
    set(SDL_STATIC OFF CACHE BOOL "" FORCE)
    set(SDL_VULKAN ON CACHE BOOL "" FORCE)
endif()
set(smbd_sdl_version 3.4.22)
FetchContent_Declare(sdl3
    URL https://codeload.github.com/libsdl-org/SDL/tar.gz/refs/tags/release-${smbd_sdl_version}
    URL_HASH SHA256=57F2E10625FCC9190E3393D1C28DC9162E86C72414C50FFF679D3E3C3519C349
    DOWNLOAD_EXTRACT_TIMESTAMP FALSE)
FetchContent_Declare(imgui
    URL https://codeload.github.com/ocornut/imgui/tar.gz/refs/tags/v1.93.1
    URL_HASH SHA256=AB054563B427B32D3096A1BD975813D355AAABECFEB537F13CFDA9D1DEDFE2AF
    DOWNLOAD_EXTRACT_TIMESTAMP FALSE)
FetchContent_MakeAvailable(imgui)
if(SMBD_BATCH OR SMBD_LINUX_INSTALLER)
    FetchContent_MakeAvailable(sdl3)
endif()
