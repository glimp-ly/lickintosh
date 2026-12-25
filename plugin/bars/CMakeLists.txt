cmake_minimum_required(VERSION 3.27)

project(lickintosh_bars
    DESCRIPTION "Lickintosh title bars, based on hyprbars"
    VERSION 0.1
)

set(CMAKE_CXX_STANDARD 23)

file(GLOB_RECURSE SRC "*.cpp")

add_library(lickintosh_bars SHARED ${SRC})

find_package(PkgConfig REQUIRED)
pkg_check_modules(deps REQUIRED IMPORTED_TARGET
    hyprland
    libdrm
    libinput
    libudev
    pixman-1
    wayland-server
    xkbcommon
)
target_link_libraries(lickintosh_bars PRIVATE rt PkgConfig::deps)

install(TARGETS lickintosh_bars)
