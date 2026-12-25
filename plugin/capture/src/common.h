#pragma once
struct wl_client;
bool clientAuthorized(wl_client* client);
void windowFxInit();
void windowFxExit();
