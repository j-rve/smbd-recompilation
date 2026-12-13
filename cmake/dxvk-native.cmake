# Muon builds the pinned sources without requiring Python/Meson.
FetchContent_Declare(smbd_muon
    URL https://codeload.github.com/muon-build/muon/tar.gz/refs/tags/0.7.1
    URL_HASH SHA256=967A99ADE648A850807D5637C80D55043DED34556E9DCBFEC8736D6DE52F96C5
    SOURCE_SUBDIR smbd-no-cmake DOWNLOAD_EXTRACT_TIMESTAMP FALSE)
FetchContent_MakeAvailable(smbd_muon)

# Submodule revisions recorded by the DXVK release and its dxbc-spirv tree.
smbd_dxvk_submodule(smbd_dxvk_vulkan include/vulkan KhronosGroup/Vulkan-Headers
    6802bb4733b63ed5efd3adb308a6c885ef180ea1 9044FBB356160E43201DC2094ACB44C8A906722A63A35F48FC0F051579DB9BB6)
smbd_dxvk_submodule(smbd_dxvk_spirv include/spirv KhronosGroup/SPIRV-Headers
    04f10f650d514df88b76d25e83db360142c7b174 1B220E3EEC1714F0451B0E3652979BD280EDF10893F617837B88E6359A804DED)
smbd_dxvk_submodule(smbd_dxvk_spv subprojects/dxbc-spirv doitsujin/dxbc-spirv
    2ecf5bc90a18faf8ed54d2e54f5bb973fdfc445f DD9A0F1500139ACEDA7FA2703A95BAACF5923860CAD843EFB6B7A3A9B7008E43)
smbd_dxvk_submodule(smbd_dxvk_spv_headers subprojects/dxbc-spirv/submodules/spirv_headers KhronosGroup/SPIRV-Headers
    c8ad050fcb29e42a2f57d9f59e97488f465c436d 5B6F38B430F1C68C7395C570053403DA14EB4CECC7FCB4040E7A5248C2F63874)

# DXVK's bundled display-info snapshot is a development version. Use the
# stable library and a pinned vendor table with its build-time generator.
find_program(smbd_dxvk_patch patch REQUIRED)
FetchContent_Declare(smbd_dxvk_display
    URL https://gitlab.freedesktop.org/emersion/libdisplay-info/-/releases/0.4.0/downloads/libdisplay-info-0.4.0.tar.xz
    URL_HASH SHA256=43B180BAA143E2035654759D84E2B2F5EE77D5FE817C423838C7FE59C0D68459
    SOURCE_DIR "${smbd_dxvk_source_SOURCE_DIR}/subprojects/libdisplay-info"
    SOURCE_SUBDIR smbd-no-cmake DOWNLOAD_EXTRACT_TIMESTAMP FALSE
    PATCH_COMMAND "${smbd_dxvk_patch}" -d "${smbd_dxvk_source_SOURCE_DIR}"
        -p1 -i "${CMAKE_CURRENT_LIST_DIR}/dxvk-native.patch")
FetchContent_Declare(smbd_hwdata
    URL https://raw.githubusercontent.com/vcrhonek/hwdata/v0.414/pnp.ids
    URL_HASH SHA256=9827492E10F12E44E6B73DD372501CEF31DFFAC783644CC6D4ADC8B7FE656852
    DOWNLOAD_NO_EXTRACT TRUE)
FetchContent_MakeAvailable(smbd_dxvk_display smbd_hwdata)
configure_file("${smbd_hwdata_SOURCE_DIR}/pnp.ids" "${smbd_dxvk_display_SOURCE_DIR}/pnp.ids" COPYONLY)
find_program(smbd_dxvk_ninja ninja REQUIRED)
find_program(smbd_dxvk_glslang NAMES glslang glslangValidator REQUIRED)
find_program(smbd_dxvk_perl perl REQUIRED)
configure_file("${CMAKE_CURRENT_LIST_DIR}/dxvk-pnp.pl"
    "${smbd_dxvk_source_SOURCE_DIR}/subprojects/libdisplay-info/tool/gen-search-table.pl" COPYONLY)

set(smbd_dxvk_so_version 0.30201)
set(smbd_dxvk_work "${CMAKE_BINARY_DIR}/_deps/dxvk-${smbd_dxvk_version}/$<CONFIG>")
set(smbd_dxvk_library_dir "${smbd_dxvk_work}/lib")
set(smbd_dxvk_libraries "${smbd_dxvk_library_dir}/libdxvk_d3d11.so.${smbd_dxvk_so_version}"
    "${smbd_dxvk_library_dir}/libdxvk_dxgi.so.${smbd_dxvk_so_version}")
add_custom_command(OUTPUT ${smbd_dxvk_libraries}
    COMMAND "${CMAKE_COMMAND}"
        "-DSMBD_DXVK_SOURCE=${smbd_dxvk_source_SOURCE_DIR}"
        "-DSMBD_MUON_SOURCE=${smbd_muon_SOURCE_DIR}"
        "-DSMBD_WORK=${smbd_dxvk_work}"
        "-DSMBD_CC=${CMAKE_C_COMPILER}" "-DSMBD_CXX=${CMAKE_CXX_COMPILER}"
        "-DSMBD_NINJA=${smbd_dxvk_ninja}" "-DSMBD_STRIP=${CMAKE_STRIP}" "-DSMBD_JOBS=${SMBD_BUILD_WORKERS}"
        "-DSMBD_DXVK_SO_VERSION=${smbd_dxvk_so_version}" "-DSMBD_SDL_VERSION=${smbd_sdl_version}"
        "-DSMBD_SDL_INCLUDE=${sdl3_SOURCE_DIR}/include"
        "-DSMBD_SDL_LIB=$<TARGET_FILE_DIR:SDL3-shared>"
        -P "${CMAKE_CURRENT_LIST_DIR}/build-dxvk.cmake"
    DEPENDS SDL3-shared "${CMAKE_CURRENT_LIST_FILE}" "${CMAKE_CURRENT_LIST_DIR}/build-dxvk.cmake"
        "${CMAKE_CURRENT_LIST_DIR}/dxvk-native.patch" "${CMAKE_CURRENT_LIST_DIR}/dxvk-pnp.pl"
        "${smbd_dxvk_source_SOURCE_DIR}/meson.build" "${smbd_dxvk_display_SOURCE_DIR}/pnp.ids"
        "${smbd_dxvk_source_SOURCE_DIR}/subprojects/libdisplay-info/tool/gen-search-table.pl"
        "${smbd_dxvk_source_SOURCE_DIR}/subprojects/libdisplay-info/meson.build"
    USES_TERMINAL VERBATIM)
add_custom_target(smbd-dxvk-native DEPENDS ${smbd_dxvk_libraries})
foreach(component IN ITEMS d3d11 dxgi)
    add_library(smbd-dxvk-${component} SHARED IMPORTED GLOBAL)
    set_target_properties(smbd-dxvk-${component} PROPERTIES
        IMPORTED_SONAME "libdxvk_${component}.so.0"
        IMPORTED_CONFIGURATIONS "${CMAKE_CONFIGURATION_TYPES}")
    foreach(config IN ITEMS "${CMAKE_BUILD_TYPE}" ${CMAKE_CONFIGURATION_TYPES})
        string(REPLACE "$<CONFIG>" "${config}" location "${smbd_dxvk_library_dir}/libdxvk_${component}.so.${smbd_dxvk_so_version}")
        set(property IMPORTED_LOCATION)
        if(config)
            string(TOUPPER "${config}" upper)
            string(APPEND property "_${upper}")
        endif()
        set_property(TARGET smbd-dxvk-${component} PROPERTY ${property} "${location}")
    endforeach()
    add_dependencies(smbd-dxvk-${component} smbd-dxvk-native)
endforeach()
