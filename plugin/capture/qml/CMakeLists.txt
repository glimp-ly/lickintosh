cmake_minimum_required(VERSION 3.22)
project(lickintosh-capture-qml LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(PkgConfig REQUIRED)
pkg_check_modules(WL REQUIRED IMPORTED_TARGET wayland-client)
pkg_check_modules(EGL REQUIRED IMPORTED_TARGET egl)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)

# Une seule copie du protocole : celle du plugin.
set(LICKINTOSH_PROTOCOL_XML ${CMAKE_CURRENT_SOURCE_DIR}/../protocol/lickintosh-capture-v1.xml)

set(GEN ${CMAKE_CURRENT_BINARY_DIR}/gen)
file(MAKE_DIRECTORY ${GEN})
add_custom_command(
  OUTPUT ${GEN}/lickintosh-capture-v1-client-protocol.h ${GEN}/lickintosh-capture-v1-protocol.c
  COMMAND ${WAYLAND_SCANNER} client-header ${LICKINTOSH_PROTOCOL_XML} ${GEN}/lickintosh-capture-v1-client-protocol.h
  COMMAND ${WAYLAND_SCANNER} private-code ${LICKINTOSH_PROTOCOL_XML} ${GEN}/lickintosh-capture-v1-protocol.c
  DEPENDS ${LICKINTOSH_PROTOCOL_XML})

qt_policy(SET QTP0001 NEW)
set(QML_OUT ${CMAKE_BINARY_DIR}/qml/Lickintosh/Capture)
qt_add_qml_module(lickintosh_capture_qml
  OUTPUT_DIRECTORY ${QML_OUT}
  URI Lickintosh.Capture
  VERSION 1.0
  SOURCES src/capturescene.h src/capturescene.cpp ${GEN}/lickintosh-capture-v1-protocol.c ${GEN}/lickintosh-capture-v1-client-protocol.h)
target_include_directories(lickintosh_capture_qml PRIVATE ${GEN} ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(lickintosh_capture_qml PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick PkgConfig::WL PkgConfig::EGL)

# La bibliothèque de support et le greffon vivent côte à côte dans le dossier du module.
set_target_properties(lickintosh_capture_qml PROPERTIES LIBRARY_OUTPUT_DIRECTORY ${QML_OUT} BUILD_RPATH "$ORIGIN" INSTALL_RPATH "$ORIGIN")
set_target_properties(lickintosh_capture_qmlplugin PROPERTIES BUILD_RPATH "$ORIGIN" INSTALL_RPATH "$ORIGIN")

# Installation dans le dossier d'import QML standard de Qt : aucun QML_IMPORT_PATH nécessaire.
#   sudo cmake --install build            (préfixe /usr/local par défaut : ajouter --prefix /usr sur Arch)
set(LICKINTOSH_QML_INSTALL_DIR "lib/qt6/qml" CACHE STRING "Dossier d'import QML (relatif au préfixe, ou absolu)")
install(DIRECTORY ${QML_OUT}/ DESTINATION ${LICKINTOSH_QML_INSTALL_DIR}/Lickintosh/Capture USE_SOURCE_PERMISSIONS)

set(FX_XML ${CMAKE_CURRENT_SOURCE_DIR}/../protocol/lickintosh-window-fx-v1.xml)
add_custom_command(
  OUTPUT ${GEN}/lickintosh-window-fx-v1-client.h ${GEN}/lickintosh-window-fx-v1.c
  COMMAND ${WAYLAND_SCANNER} client-header ${FX_XML} ${GEN}/lickintosh-window-fx-v1-client.h
  COMMAND ${WAYLAND_SCANNER} private-code ${FX_XML} ${GEN}/lickintosh-window-fx-v1.c
  DEPENDS ${FX_XML})
add_executable(lickintosh-fxd ${CMAKE_CURRENT_SOURCE_DIR}/../client/fxd.c ${GEN}/lickintosh-window-fx-v1.c ${GEN}/lickintosh-window-fx-v1-client.h)
target_include_directories(lickintosh-fxd PRIVATE ${GEN})
target_link_libraries(lickintosh-fxd PRIVATE PkgConfig::WL)
set(LICKINTOSH_BIN_DIR "bin" CACHE STRING "Dossier d'installation de lickintosh-fxd")
install(TARGETS lickintosh-fxd RUNTIME DESTINATION ${LICKINTOSH_BIN_DIR})
