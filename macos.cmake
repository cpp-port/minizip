include("${CMAKE_CURRENT_LIST_DIR}/../cmake/ExternalPort.cmake")
external_port_source(minizip "${MINIZIP_SOURCE_DIR}" "${MINIZIP_URL}" "${minizip_hash}" upstream_source)

find_package(ZLIB REQUIRED)
set(source_dir "${upstream_source}/contrib/minizip")
add_library(minizip SHARED "${source_dir}/ioapi.c" "${source_dir}/unzip.c"
    "${source_dir}/zip.c" "${source_dir}/mztools.c")
target_link_libraries(minizip PRIVATE ZLIB::ZLIB)
external_port_install_macos_library(minizip minizip)
foreach(header IN ITEMS crypt.h ioapi.h unzip.h zip.h mztools.h)
    install(FILES "${source_dir}/${header}" DESTINATION include/minizip)
endforeach()
