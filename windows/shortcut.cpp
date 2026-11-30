#include "shortcut.h"
#include <commctrl.h>
#include "resources.h"

namespace {
constexpr wchar_t settingsPath[] = L"Software\\Bulssi";
constexpr wchar_t valueName[] = L"ToggleShortcut";
constexpr int firstId = 10, secondId = 11;
WORD saved{}, active{};
int activeId{};
HWND settings{};

UINT modifiers(WORD chord) {
    const BYTE flags = HIBYTE(chord);
    return ((flags & HOTKEYF_CONTROL) ? MOD_CONTROL : 0) |
           ((flags & HOTKEYF_ALT) ? MOD_ALT : 0) |
           ((flags & HOTKEYF_SHIFT) ? MOD_SHIFT : 0);
}

bool valid(WORD chord) {
    const BYTE key = LOBYTE(chord);
    return (modifiers(chord) & (MOD_CONTROL | MOD_ALT)) && key && key != VK_F12 &&
           key != VK_CONTROL && key != VK_MENU && key != VK_SHIFT &&
           key != VK_LWIN && key != VK_RWIN;
}

const wchar_t* apply(HWND owner, WORD chord, bool persist) {
    if (chord && !valid(chord)) return L"Ctrl 또는 Alt와 다른 키를 함께 눌러 주세요. F12는 사용할 수 없어요.";
    const bool unchanged = active && LOBYTE(chord) == LOBYTE(active) && modifiers(chord) == modifiers(active);
    const int nextId = activeId == firstId ? secondId : firstId;
    if (chord && !unchanged && !RegisterHotKey(owner, nextId, modifiers(chord) | MOD_NOREPEAT, LOBYTE(chord))) {
        return GetLastError() == ERROR_HOTKEY_ALREADY_REGISTERED
            ? L"이미 사용 중인 단축키예요. 다른 조합을 눌러 주세요."
            : L"이 단축키를 등록할 수 없어요. 다른 조합을 눌러 주세요.";
    }
    if (persist) {
        const DWORD value = chord;
        if (RegSetKeyValueW(HKEY_CURRENT_USER, settingsPath, valueName, REG_DWORD, &value, sizeof(value)) != ERROR_SUCCESS) {
            if (chord && !unchanged) UnregisterHotKey(owner, nextId);
            return L"단축키 설정을 저장할 수 없어요. 다시 시도해 주세요.";
        }
        saved = chord;
    }
    if (!unchanged) {
        if (active) UnregisterHotKey(owner, activeId);
        activeId = nextId;
    }
    active = chord;
    return nullptr;
}

INT_PTR CALLBACK shortcutDialog(HWND dialog, UINT message, WPARAM wp, LPARAM) {
    if (message == WM_INITDIALOG) {
        settings = dialog;
        SendDlgItemMessageW(dialog, ID_CHORD, HKM_SETHOTKEY, saved, 0);
        if (saved && !active) SetDlgItemTextW(dialog, ID_SHORTCUT_HINT, L"저장한 단축키를 등록할 수 없어요. 다른 조합을 선택해 주세요.");
        EnableWindow(GetDlgItem(dialog, ID_CLEAR_SHORTCUT), saved != 0);
        SetFocus(GetDlgItem(dialog, ID_CHORD));
        return FALSE;
    }
    if (message == WM_DESTROY) { settings = nullptr; return FALSE; }
    if (message == WM_CLOSE || (message == WM_COMMAND && LOWORD(wp) == IDCANCEL)) {
        EndDialog(dialog, IDCANCEL);
        return TRUE;
    }
    if (message != WM_COMMAND) return FALSE;
    const WORD command = LOWORD(wp);
    if (command != IDOK && command != ID_CLEAR_SHORTCUT) return FALSE;
    const WORD chord = static_cast<WORD>(SendDlgItemMessageW(dialog, ID_CHORD, HKM_GETHOTKEY, 0, 0));
    if (command == IDOK && !valid(chord)) {
        SetDlgItemTextW(dialog, ID_SHORTCUT_HINT, L"Ctrl 또는 Alt와 다른 키를 함께 눌러 주세요. F12는 사용할 수 없어요.");
        return TRUE;
    }
    const auto error = apply(GetParent(dialog), command == IDOK ? chord : 0, true);
    if (error) SetDlgItemTextW(dialog, ID_SHORTCUT_HINT, error);
    else EndDialog(dialog, IDOK);
    return TRUE;
}
} // namespace

void restoreShortcut(HWND owner) {
    DWORD value{}, size = sizeof(value);
    if (RegGetValueW(HKEY_CURRENT_USER, settingsPath, valueName, RRF_RT_REG_DWORD,
                     nullptr, &value, &size) == ERROR_SUCCESS && value <= 0xffff && valid(static_cast<WORD>(value))) {
        saved = static_cast<WORD>(value);
        apply(owner, saved, false);
    }
}

void showShortcutSettings(HWND owner, HINSTANCE instance) {
    if (settings) { SetForegroundWindow(settings); return; }
    INITCOMMONCONTROLSEX controls{sizeof(controls), ICC_HOTKEY_CLASS};
    if (!InitCommonControlsEx(&controls) ||
        DialogBoxW(instance, MAKEINTRESOURCEW(ID_SHORTCUT_DIALOG), owner, shortcutDialog) == -1)
        MessageBoxW(owner, L"단축키 설정 창을 열 수 없어요.", L"불씨", MB_ICONWARNING);
}

bool shouldToggleForShortcut(WPARAM id, LPARAM chord) {
    if (!active || id != static_cast<WPARAM>(activeId) ||
        HIWORD(chord) != LOBYTE(active) || (LOWORD(chord) & ~MOD_NOREPEAT) != modifiers(active)) return false;
    if (settings && GetForegroundWindow() == settings) {
        SendDlgItemMessageW(settings, ID_CHORD, HKM_SETHOTKEY, active, 0);
        return false;
    }
    return true;
}

void releaseShortcut(HWND owner) {
    if (active) UnregisterHotKey(owner, activeId);
    active = 0;
}
