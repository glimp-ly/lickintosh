cmake_minimum_required(VERSION 3.22)
project(lickintosh-clipboard-qml LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml)
find_package(PkgConfig REQUIRED)
pkg_check_modules(WL REQUIRED IMPORTED_TARGET wayland-client)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)

set(PROTOCOL_XML "")
pkg_get_variable(WL_PROTO_DIR wayland-protocols pkgdatadir)
if(WL_PROTO_DIR AND EXISTS "${WL_PROTO_DIR}/staging/ext-data-control/ext-data-control-v1.xml")
  set(PROTOCOL_XML "${WL_PROTO_DIR}/staging/ext-data-control/ext-data-control-v1.xml")
else()
  set(PROTOCOL_XML "${CMAKE_CURRENT_SOURCE_DIR}/protocol/ext-data-control-v1.xml")
endif()

set(GEN ${CMAKE_CURRENT_BINARY_DIR}/gen)
file(MAKE_DIRECTORY ${GEN})
add_custom_command(
  OUTPUT ${GEN}/ext-data-control-v1-client-protocol.h ${GEN}/ext-data-control-v1-protocol.c
  COMMAND ${WAYLAND_SCANNER} client-header ${PROTOCOL_XML} ${GEN}/ext-data-control-v1-client-protocol.h
  COMMAND ${WAYLAND_SCANNER} private-code ${PROTOCOL_XML} ${GEN}/ext-data-control-v1-protocol.c
  DEPENDS ${PROTOCOL_XML})

qt_policy(SET QTP0001 NEW)
set(QML_OUT ${CMAKE_BINARY_DIR}/qml/Lickintosh/Clipboard)
qt_add_qml_module(lickintosh_clipboard_qml
  OUTPUT_DIRECTORY ${QML_OUT}
  URI Lickintosh.Clipboard
  VERSION 1.0
  SOURCES src/clipboardbackend.h src/clipboardbackend.cpp ${GEN}/ext-data-control-v1-protocol.c ${GEN}/ext-data-control-v1-client-protocol.h)
target_include_directories(lickintosh_clipboard_qml PRIVATE ${GEN} ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(lickintosh_clipboard_qml PRIVATE Qt6::Core Qt6::Gui Qt6::Qml PkgConfig::WL)

set_target_properties(lickintosh_clipboard_qml PROPERTIES LIBRARY_OUTPUT_DIRECTORY ${QML_OUT} BUILD_RPATH "$ORIGIN" INSTALL_RPATH "$ORIGIN")
set_target_properties(lickintosh_clipboard_qmlplugin PROPERTIES BUILD_RPATH "$ORIGIN" INSTALL_RPATH "$ORIGIN")

set(LICKINTOSH_QML_INSTALL_DIR "lib/qt6/qml" CACHE STRING "QML import directory")
install(DIRECTORY ${QML_OUT}/ DESTINATION ${LICKINTOSH_QML_INSTALL_DIR}/Lickintosh/Clipboard USE_SOURCE_PERMISSIONS)
