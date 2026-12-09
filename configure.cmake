include("${SETTINGS_FILE}")

if(PHASE STREQUAL "configure")
    if(MSVC)
        set(zlib_library "${MINIZIP_DEPENDENCY_DIR}/library/zlib.lib")
    else()
        set(zlib_library "${MINIZIP_DEPENDENCY_DIR}/library/libzlib.dll.a")
    endif()
    if(NOT EXISTS "${zlib_library}" OR NOT EXISTS "${MINIZIP_DEPENDENCY_DIR}/include/zlib.h")
        message(FATAL_ERROR "minizip requires port/base/zlib staged in ${MINIZIP_DEPENDENCY_DIR}")
    endif()

    # zlib's contrib/minizip has no usable CMake project of its own in 1.3.1;
    # build it through a small driver so upstream sources stay untouched.
    set(driver_dir "${BINARY_DIR}/driver")
    file(MAKE_DIRECTORY "${driver_dir}")
    file(WRITE "${driver_dir}/CMakeLists.txt" [=[
cmake_minimum_required(VERSION 3.24)
project(minizip LANGUAGES C)
set(minizip_dir "${MINIZIP_UPSTREAM_DIR}/contrib/minizip")
set(minizip_sources
    "${minizip_dir}/ioapi.c"
    "${minizip_dir}/unzip.c"
    "${minizip_dir}/zip.c"
    "${minizip_dir}/mztools.c")
set(minizip_headers
    "${minizip_dir}/crypt.h"
    "${minizip_dir}/ioapi.h"
    "${minizip_dir}/unzip.h"
    "${minizip_dir}/zip.h"
    "${minizip_dir}/mztools.h")
if(WIN32)
    list(APPEND minizip_sources "${minizip_dir}/iowin32.c")
    list(APPEND minizip_headers "${minizip_dir}/iowin32.h")
endif()
add_library(minizip SHARED ${minizip_sources})
target_include_directories(minizip PRIVATE "${minizip_dir}" "${ZLIB_INCLUDE_DIR}")
target_link_libraries(minizip PRIVATE "${ZLIB_LIBRARY}")
target_compile_definitions(minizip PRIVATE _CRT_SECURE_NO_WARNINGS ZLIB_DLL)
if(MSVC)
    set(import_prefix "")
else()
    set(import_prefix "lib")
endif()
set_target_properties(minizip PROPERTIES
    OUTPUT_NAME "minizip"
    PDB_NAME "minizip"
    PREFIX ""
    IMPORT_PREFIX "${import_prefix}"
    SUFFIX ".dll"
    DEBUG_POSTFIX ""
    WINDOWS_EXPORT_ALL_SYMBOLS ON)
include(GNUInstallDirs)
install(TARGETS minizip
    RUNTIME DESTINATION bin
    LIBRARY DESTINATION lib
    ARCHIVE DESTINATION lib)
install(FILES ${minizip_headers} DESTINATION include/minizip)
if(MSVC)
    install(FILES "$<TARGET_PDB_FILE:minizip>" DESTINATION bin OPTIONAL)
endif()
]=])
    set(configure_args
        -G Ninja
        "-DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}"
        "-DCMAKE_INSTALL_PREFIX=${MINIZIP_INSTALL_DIR}"
        "-DMINIZIP_UPSTREAM_DIR=${SOURCE_DIR}"
        "-DZLIB_INCLUDE_DIR=${MINIZIP_DEPENDENCY_DIR}/include"
        "-DZLIB_LIBRARY=${zlib_library}")
    foreach(name IN ITEMS CMAKE_C_COMPILER CMAKE_RC_COMPILER CMAKE_MAKE_PROGRAM)
        if(${name})
            list(APPEND configure_args "-D${name}=${${name}}")
        endif()
    endforeach()
    if(MSVC)
        if(CMAKE_BUILD_TYPE STREQUAL "Debug")
            list(APPEND configure_args "-DCMAKE_C_FLAGS_DEBUG=/MDd /Zi /Ob0 /Od /RTC1")
            list(APPEND configure_args "-DCMAKE_SHARED_LINKER_FLAGS_DEBUG=/DEBUG")
        else()
            list(APPEND configure_args "-DCMAKE_C_FLAGS_RELEASE=/MD /O2 /Ob2 /DNDEBUG")
        endif()
    endif()
    execute_process(
        COMMAND "${CMAKE_COMMAND}" -S "${driver_dir}" -B "${BINARY_DIR}" ${configure_args}
        RESULT_VARIABLE result)
    if(NOT result EQUAL 0)
        message(FATAL_ERROR "minizip configure failed with exit code ${result}")
    endif()
elseif(PHASE STREQUAL "build")
    execute_process(
        COMMAND "${CMAKE_COMMAND}" --build "${BINARY_DIR}" --parallel "${MINIZIP_JOBS}"
        RESULT_VARIABLE result)
    if(NOT result EQUAL 0)
        message(FATAL_ERROR "minizip build failed with exit code ${result}")
    endif()
elseif(PHASE STREQUAL "install")
    execute_process(
        COMMAND "${CMAKE_COMMAND}" --install "${BINARY_DIR}"
        RESULT_VARIABLE result)
    if(NOT result EQUAL 0)
        message(FATAL_ERROR "minizip install failed with exit code ${result}")
    endif()
else()
    message(FATAL_ERROR "Unknown PHASE: ${PHASE}")
endif()
