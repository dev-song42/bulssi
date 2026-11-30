#pragma once
#include <windows.h>

void restoreShortcut(HWND owner);
void showShortcutSettings(HWND owner, HINSTANCE instance);
bool shouldToggleForShortcut(WPARAM id, LPARAM chord);
void releaseShortcut(HWND owner);
