find_package(PkgConfig REQUIRED)
# FindPkgConfig caches the library path by name even when the requested
# version changes. Resolve the archive in the current build's prefix.
unset(pkgcfg_lib_SMBD_VKD3D_vkd3d-shader CACHE)
pkg_check_modules(SMBD_VKD3D REQUIRED IMPORTED_TARGET smbd-vkd3d-shader=2.2)

# Native headers come from the same release as the shared libraries. DXVK
# publishes prebuilt Native archives for only some of its releases.
set(smbd_dxvk_version 3.2.1)
FetchContent_Declare(smbd_dxvk_source
    URL "https://codeload.github.com/doitsujin/dxvk/tar.gz/refs/tags/v${smbd_dxvk_version}"
    URL_HASH SHA256=232E5F2F31528C0426A95664F29E5525B61B102F5FFD2AB02CB77B6BFD3DBCE7
    SOURCE_DIR "${CMAKE_BINARY_DIR}/_deps/dxvk-${smbd_dxvk_version}-src"
    SOURCE_SUBDIR smbd-no-cmake DOWNLOAD_EXTRACT_TIMESTAMP FALSE)
FetchContent_MakeAvailable(smbd_dxvk_source)

function(smbd_dxvk_submodule name destination repository revision checksum)
    FetchContent_Declare(${name}
        URL "https://codeload.github.com/${repository}/tar.gz/${revision}"
        URL_HASH "SHA256=${checksum}"
        SOURCE_DIR "${smbd_dxvk_source_SOURCE_DIR}/${destination}"
        SOURCE_SUBDIR smbd-no-cmake DOWNLOAD_EXTRACT_TIMESTAMP FALSE)
    FetchContent_MakeAvailable(${name})
endfunction()
smbd_dxvk_submodule(smbd_dxvk_directx include/native/directx Joshua-Ashton/mingw-directx-headers
    9df86f2341616ef1888ae59919feaa6d4fad693d 9C1B8BBFD2D6C758FAC4D93C2808A46BC1EEE429FE656B4F21B29E02615AA8AA)
set(smbd_dxvk_headers "${smbd_dxvk_source_SOURCE_DIR}/include/native")
add_library(smbd-dxvk-headers INTERFACE)
target_include_directories(smbd-dxvk-headers SYSTEM INTERFACE
    "${smbd_dxvk_headers}" "${smbd_dxvk_headers}/windows" "${smbd_dxvk_headers}/directx")
target_compile_definitions(smbd-dxvk-headers INTERFACE DXVK_WSI_SDL3)
target_compile_options(smbd-dxvk-headers INTERFACE "$<$<COMPILE_LANGUAGE:CXX>:-fms-extensions;-Wno-ignored-attributes>")
include("${CMAKE_CURRENT_LIST_DIR}/ui-dependencies.cmake")
