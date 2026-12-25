cmake_minimum_required(VERSION 3.27)
project(lickintosh_capture VERSION 0.1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 26)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

find_package(PkgConfig REQUIRED)
pkg_check_modules(deps REQUIRED IMPORTED_TARGET hyprland pixman-1 libdrm libinput libudev xkbcommon wayland-server egl glesv2 gbm)
pkg_search_module(lua REQUIRED IMPORTED_TARGET lua5.5 lua-5.5 lua5.4 lua)
pkg_check_modules(wlclient REQUIRED IMPORTED_TARGET wayland-client)
pkg_check_modules(glclient REQUIRED IMPORTED_TARGET egl glesv2 libdrm)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)

# --- protocole : code serveur (plugin) et client (outil de test) ---
set(PROTO_XML ${CMAKE_SOURCE_DIR}/protocol/lickintosh-capture-v1.xml)
set(GEN ${CMAKE_BINARY_DIR}/gen)
file(MAKE_DIRECTORY ${GEN})
add_custom_command(OUTPUT ${GEN}/lickintosh-capture-v1-server.h ${GEN}/lickintosh-capture-v1.c ${GEN}/lickintosh-capture-v1-client.h
  COMMAND ${WAYLAND_SCANNER} server-header ${PROTO_XML} ${GEN}/lickintosh-capture-v1-server.h
  COMMAND ${WAYLAND_SCANNER} client-header ${PROTO_XML} ${GEN}/lickintosh-capture-v1-client.h
  COMMAND ${WAYLAND_SCANNER} private-code ${PROTO_XML} ${GEN}/lickintosh-capture-v1.c
  DEPENDS ${PROTO_XML})
set(FX_XML ${CMAKE_SOURCE_DIR}/protocol/lickintosh-window-fx-v1.xml)
add_custom_command(OUTPUT ${GEN}/lickintosh-window-fx-v1-server.h ${GEN}/lickintosh-window-fx-v1.c ${GEN}/lickintosh-window-fx-v1-client.h
  COMMAND ${WAYLAND_SCANNER} server-header ${FX_XML} ${GEN}/lickintosh-window-fx-v1-server.h
  COMMAND ${WAYLAND_SCANNER} client-header ${FX_XML} ${GEN}/lickintosh-window-fx-v1-client.h
  COMMAND ${WAYLAND_SCANNER} private-code ${FX_XML} ${GEN}/lickintosh-window-fx-v1.c
  DEPENDS ${FX_XML})
add_custom_target(lickintosh_capture_proto DEPENDS ${GEN}/lickintosh-capture-v1-server.h ${GEN}/lickintosh-window-fx-v1-server.h)

# --- plugin ---
add_library(lickintosh_capture SHARED src/main.cpp src/windowfx.cpp ${GEN}/lickintosh-capture-v1.c ${GEN}/lickintosh-window-fx-v1.c)
add_dependencies(lickintosh_capture lickintosh_capture_proto)
target_include_directories(lickintosh_capture PRIVATE ${GEN})
target_compile_options(lickintosh_capture PRIVATE -Wall -Wextra -Wno-unused-parameter -Wno-c++11-narrowing --no-gnu-unique)
target_link_libraries(lickintosh_capture PRIVATE PkgConfig::deps PkgConfig::lua)
set_target_properties(lickintosh_capture PROPERTIES PREFIX "" OUTPUT_NAME "lickintosh_capture")

# --- aide du shell pour lickintosh_window_fx_v1 ---
add_executable(lickintosh-fxd client/fxd.c ${GEN}/lickintosh-window-fx-v1.c)
add_dependencies(lickintosh-fxd lickintosh_capture_proto)
target_include_directories(lickintosh-fxd PRIVATE ${GEN})
target_link_libraries(lickintosh-fxd PRIVATE PkgConfig::wlclient)
target_compile_options(lickintosh-fxd PRIVATE -Wall -Wextra -Wno-unused-parameter)

# --- client de test (n'est pas installé avec le plugin) ---
option(BUILD_TEST_CLIENT "Compile les clients capturedump et capture" ON)
if(BUILD_TEST_CLIENT)
  add_executable(capturedump client/capturedump.c ${GEN}/lickintosh-capture-v1.c)
  add_dependencies(capturedump lickintosh_capture_proto)
  target_include_directories(capturedump PRIVATE ${GEN})
  target_link_libraries(capturedump PRIVATE PkgConfig::wlclient PkgConfig::glclient)
  pkg_get_variable(WLP_DIR wayland-protocols pkgdatadir)
  set(XDG_XML ${WLP_DIR}/stable/xdg-shell/xdg-shell.xml)
  set(LAYER_XML ${CMAKE_SOURCE_DIR}/docs/exemples/c/wlr-layer-shell-unstable-v1.xml)
  if(WLP_DIR AND EXISTS ${XDG_XML})
    add_custom_command(OUTPUT ${GEN}/xdg-shell-client.h ${GEN}/xdg-shell.c ${GEN}/wlr-layer-shell-unstable-v1-client.h ${GEN}/wlr-layer-shell-unstable-v1.c
      COMMAND ${WAYLAND_SCANNER} client-header ${XDG_XML} ${GEN}/xdg-shell-client.h
      COMMAND ${WAYLAND_SCANNER} private-code ${XDG_XML} ${GEN}/xdg-shell.c
      COMMAND ${WAYLAND_SCANNER} client-header ${LAYER_XML} ${GEN}/wlr-layer-shell-unstable-v1-client.h
      COMMAND ${WAYLAND_SCANNER} private-code ${LAYER_XML} ${GEN}/wlr-layer-shell-unstable-v1.c
      DEPENDS ${XDG_XML} ${LAYER_XML})
    add_executable(capture docs/exemples/c/capture.c ${GEN}/lickintosh-capture-v1.c ${GEN}/xdg-shell.c ${GEN}/wlr-layer-shell-unstable-v1.c
      ${GEN}/xdg-shell-client.h ${GEN}/wlr-layer-shell-unstable-v1-client.h)
    add_dependencies(capture lickintosh_capture_proto)
    target_include_directories(capture PRIVATE ${GEN})
    target_link_libraries(capture PRIVATE PkgConfig::wlclient)
    target_compile_options(capture PRIVATE -Wall -Wextra -Wno-unused-parameter)
  endif()
  target_compile_options(capturedump PRIVATE -Wall -Wextra -Wno-unused-parameter)
endif()
