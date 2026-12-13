cmake_minimum_required(VERSION 3.24)
project(minizip_external LANGUAGES C)
include(ExternalProject)
include(ProcessorCount)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "minizip configuration" FORCE)
endif()
if(NOT CMAKE_BUILD_TYPE MATCHES "^(Debug|Release|RelWithDebInfo|MinSizeRel)$")
    message(FATAL_ERROR "Unsupported CMAKE_BUILD_TYPE: ${CMAKE_BUILD_TYPE}")
endif()

set(MINIZIP_VERSION "1.3.1" CACHE STRING "Pinned zlib release providing contrib/minizip")
set(MINIZIP_SHA256 "" CACHE STRING "SHA256 for a custom release")
set(MINIZIP_URL "" CACHE STRING "Optional minizip URL or local file")
set(MINIZIP_SOURCE_DIR "" CACHE PATH "Optional existing unmodified sources")
set(MINIZIP_INSTALL_DIR "${CMAKE_CURRENT_BINARY_DIR}/install" CACHE PATH "Installed minizip SDK")

ProcessorCount(default_jobs)
if(NOT default_jobs)
    set(default_jobs 4)
endif()
set(MINIZIP_JOBS "${default_jobs}" CACHE STRING "Parallel build jobs")
if(NOT MINIZIP_JOBS MATCHES "^[1-9][0-9]*$")
    message(FATAL_ERROR "MINIZIP_JOBS must be positive")
endif()

get_filename_component(MINIZIP_INSTALL_DIR "${MINIZIP_INSTALL_DIR}" ABSOLUTE)

set(hash_1.3.1 9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23)
if(MINIZIP_SHA256)
    set(minizip_hash "${MINIZIP_SHA256}")
else()
    set(minizip_hash "${hash_${MINIZIP_VERSION}}")
endif()
if(NOT minizip_hash AND NOT MINIZIP_SOURCE_DIR)
    message(FATAL_ERROR "Supply MINIZIP_SHA256 for unlisted releases")
endif()

get_filename_component(default_external_root
    "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/external_build" ABSOLUTE)
set(EXTERNAL_BUILD_ROOT "${default_external_root}" CACHE PATH "Shared external_build root")
get_filename_component(EXTERNAL_BUILD_ROOT "${EXTERNAL_BUILD_ROOT}" ABSOLUTE)

if(NOT MINIZIP_URL)
    set(MINIZIP_URL "https://github.com/madler/zlib/releases/download/v${MINIZIP_VERSION}/zlib-${MINIZIP_VERSION}.tar.gz")
endif()

if(CMAKE_SYSTEM_NAME STREQUAL "Darwin")
    include(macos.cmake)
    return()
endif()

if(NOT WIN32 OR CMAKE_CONFIGURATION_TYPES)
    message(FATAL_ERROR "Use Windows with a single-configuration generator (Ninja) and separate Debug/Release directories")
endif()
option(__REACTOS__ "Target Windows XP/ReactOS" OFF)
if(__REACTOS__)
    if(NOT MINGW OR NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
        message(FATAL_ERROR "XP requires 32-bit MinGW targeting MSVCRT, without UCRT")
    endif()
    include(CheckCSourceCompiles)
    check_c_source_compiles("#include <_mingw.h>\n#ifdef _UCRT\n#error UCRT is unavailable on XP\n#endif\nint main(void) { return 0; }" MINIZIP_XP_MSVCRT_TOOLCHAIN)
    if(NOT MINIZIP_XP_MSVCRT_TOOLCHAIN)
        message(FATAL_ERROR "The XP toolchain must use MSVCRT, not UCRT")
    endif()
    set(profile xp)
else()
    if(NOT MSVC AND NOT MINGW)
        message(FATAL_ERROR "Supported Windows compilers: MSVC and MinGW")
    endif()
    set(profile windows)
endif()

# Classic minizip ships in zlib's contrib/minizip; pin the zlib release.
if(CMAKE_C_COMPILER_ARCHITECTURE_ID STREQUAL "ARM64")
    set(target_arch arm64)
elseif(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(target_arch x64)
else()
    set(target_arch Win32)
endif()

if(MSVC)
    set(toolchain_name msvc)
else()
    set(toolchain_name mingw)
endif()

if(DEFINED EXTERNAL_BUILD_HEADER_STORAGE_ROOT)
    set(storage_root "${EXTERNAL_BUILD_HEADER_STORAGE_ROOT}")
else()
    get_filename_component(storage_root
        "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/storage-windows" ABSOLUTE)
endif()
# zlib is consumed from storage (port/base/zlib must be built/installed first).
set(MINIZIP_DEPENDENCY_DIR "${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}")

set(build_root "${EXTERNAL_BUILD_ROOT}/.build/minizip/${toolchain_name}/${target_arch}/${CMAKE_BUILD_TYPE}")
set(settings "${CMAKE_CURRENT_BINARY_DIR}/minizip-settings.cmake")
set(settings_content "# Generated minizip settings\n")
foreach(name IN ITEMS CMAKE_C_COMPILER CMAKE_RC_COMPILER CMAKE_MAKE_PROGRAM
        CMAKE_SIZEOF_VOID_P CMAKE_C_COMPILER_ARCHITECTURE_ID CMAKE_BUILD_TYPE
        MSVC MINGW __REACTOS__ MINIZIP_VERSION MINIZIP_INSTALL_DIR MINIZIP_JOBS MINIZIP_DEPENDENCY_DIR)
    string(APPEND settings_content "set(${name} [==[${${name}}]==])\n")
endforeach()
file(CONFIGURE OUTPUT "${settings}" CONTENT "${settings_content}" @ONLY)

if(MINIZIP_SOURCE_DIR)
    if(NOT EXISTS "${MINIZIP_SOURCE_DIR}/contrib/minizip/unzip.h")
        message(FATAL_ERROR "MINIZIP_SOURCE_DIR must contain minizip sources")
    endif()
    set(source_arguments SOURCE_DIR "${MINIZIP_SOURCE_DIR}" DOWNLOAD_COMMAND "")
else()
    set(source_arguments
        SOURCE_DIR "${EXTERNAL_BUILD_ROOT}/minizip"
        DOWNLOAD_DIR "${EXTERNAL_BUILD_ROOT}/.downloads/minizip"
        URL "${MINIZIP_URL}"
        URL_HASH "SHA256=${minizip_hash}"
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
endif()

file(MAKE_DIRECTORY "${MINIZIP_INSTALL_DIR}/include")
if(MSVC)
    set(implib "${MINIZIP_INSTALL_DIR}/lib/minizip.lib")
else()
    set(implib "${MINIZIP_INSTALL_DIR}/lib/libminizip.dll.a")
endif()
set(dll "${MINIZIP_INSTALL_DIR}/bin/minizip.dll")

add_library(minizip SHARED IMPORTED GLOBAL)
set_target_properties(minizip PROPERTIES
    IMPORTED_IMPLIB "${implib}"
    IMPORTED_LOCATION "${dll}"
    INTERFACE_INCLUDE_DIRECTORIES "${MINIZIP_INSTALL_DIR}/include"
    IMPORTED_NO_SYSTEM TRUE)
add_library(MINIZIP::minizip ALIAS minizip)

ExternalProject_Add(minizip_build ${source_arguments}
    PREFIX "${build_root}"
    BINARY_DIR "${build_root}/build"
    CONFIGURE_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DSOURCE_DIR=<SOURCE_DIR>" "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=configure
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    BUILD_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=build
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    INSTALL_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=install
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    BUILD_BYPRODUCTS "${implib}" "${dll}"
    LOG_DOWNLOAD ON LOG_CONFIGURE ON LOG_BUILD ON LOG_INSTALL ON LOG_OUTPUT_ON_FAILURE ON)

ExternalProject_Add_StepDependencies(minizip_build configure "${settings}"
    "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake")

ExternalProject_Add_Step(minizip_build stage_outputs
    COMMAND "${CMAKE_COMMAND}"
        "-DSDK_DIR=${MINIZIP_INSTALL_DIR}"
        "-DSTORAGE_PROFILE_DIR=${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}"
        "-DMSVC=${MSVC}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/stage-outputs.cmake"
    DEPENDEES install
    ALWAYS TRUE
    COMMENT "Staging minizip outputs into ${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}")

add_dependencies(minizip minizip_build)
message(STATUS "minizip ${MINIZIP_VERSION}: ${profile}, ${target_arch}, ${CMAKE_BUILD_TYPE}, install=${MINIZIP_INSTALL_DIR}")
