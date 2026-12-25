#pragma once

#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/helpers/Color.hpp>
#include <optional>

std::optional<CHyprColor> sampleWindowTopColor(PHLWINDOW window);
void                      destroyAutoColor();
void                      destroyResample();
