#include <windows.h>
#include <commctrl.h>
#include <shellapi.h>
#include <windowsx.h>

#include <array>
#include <cwchar>
#include <ctime>
#include <string>
#include "resources.h"
#include "shortcut.h"

namespace {
constexpr wchar_t windowClass[] = L"Bulssi.TrayWindow";
constexpr UINT trayMessage = WM_APP + 1;
constexpr UINT_PTR clockId = 1;
enum Command { toggle = 1, setTimer, quit, setShortcut, toggleDisplay };
constexpr wchar_t settingsPath[] = L"Software\\Bulssi";
constexpr wchar_t displayValue[] = L"KeepDisplayAwake";

struct TrayApp {
    HWND window{};
    HINSTANCE instance{};
    UINT taskbarCreated{};
    HICON logs{};
    std::array<HICON, FLAME_COUNT> flames{};
    bool on = false;
    bool keepDisplayAwake = false;
    bool animate = true;
    bool modernTray = false;
    unsigned frame = 0;
    ULONGLONG deadline = 0; // Monotonic milliseconds; zero means no timer.
    std::wstring lastTip;
    unsigned hoursInput = 0;
    unsigned minutesInput = 30;

    ULONGLONG remainingMinutes() const {
        const auto now = GetTickCount64();
        return deadline > now ? (deadline - now + 59999) / 60000 : 0;
    }

    std::wstring status() const {
        if (!on) return L"꺼짐";
        if (!deadline) return L"켜짐 · 직접 끌 때까지";
        const auto minutes = remainingMinutes();
        wchar_t text[80];
        swprintf_s(text, L"켜짐 · %02llu:%02llu 남음", minutes / 60, minutes % 60);
        return text;
    }

    std::wstring menuStatus() const {
        if (!deadline) return status();
        const auto now = GetTickCount64();
        const auto seconds = deadline > now ? (deadline - now + 999) / 1000 : 0;
        const std::time_t end = std::time(nullptr) + static_cast<std::time_t>(seconds);
        std::tm local{};
        wchar_t time[8];
        if (localtime_s(&local, &end) || !std::wcsftime(time, 8, L"%H:%M", &local)) return status();
        return status() + L" · " + time + L"에 꺼짐";
    }

    NOTIFYICONDATAW notification() const {
        NOTIFYICONDATAW data{};
        data.cbSize = sizeof(data);
        data.hWnd = window;
        data.uID = 1;
        return data;
    }

    void drawTray(bool add = false) {
        auto data = notification();
        data.uFlags = NIF_ICON | NIF_TIP | NIF_SHOWTIP;
        data.hIcon = on ? flames[frame] : logs;
        const auto tip = L"불씨 · " + status();
        if (tip != lastTip) {
            SetWindowTextW(window, tip.c_str());
            lastTip = tip;
        }
        wcscpy_s(data.szTip, tip.c_str());
        if (add) {
            data.uFlags |= NIF_MESSAGE;
            data.uCallbackMessage = trayMessage;
            if (Shell_NotifyIconW(NIM_ADD, &data)) {
                data.uVersion = NOTIFYICON_VERSION_4;
                modernTray = Shell_NotifyIconW(NIM_SETVERSION, &data) != FALSE;
            }
        } else {
            Shell_NotifyIconW(NIM_MODIFY, &data);
        }
    }

    bool configureClock(bool enabled, bool timed) const {
        if (enabled && (animate || timed))
            return SetTimer(window, clockId, animate ? 120 : 1000, nullptr) != 0;
        KillTimer(window, clockId);
        return true;
    }

    void refreshAnimationSetting() {
        BOOL enabled = TRUE;
        SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &enabled, 0);
        animate = enabled != FALSE;
        if (window) configureClock(on, deadline != 0);
    }

    void loadDisplayPreference() {
        DWORD value{}, bytes = sizeof(value);
        keepDisplayAwake = RegGetValueW(HKEY_CURRENT_USER, settingsPath, displayValue, RRF_RT_REG_DWORD,
                                        nullptr, &value, &bytes) == ERROR_SUCCESS && value == 1;
    }

    static bool requestPower(bool enable, bool display) {
        EXECUTION_STATE flags = ES_CONTINUOUS;
        if (enable) {
            flags |= ES_SYSTEM_REQUIRED;
            if (display) flags |= ES_DISPLAY_REQUIRED;
        }
        return SetThreadExecutionState(flags) != 0;
    }

    void toggleDisplayPreference() {
        const bool next = !keepDisplayAwake;
        if (on && !requestPower(true, next)) {
            MessageBoxW(window, L"화면 유지 상태를 바꾸지 못했어요.", L"불씨", MB_ICONWARNING);
            return;
        }
        keepDisplayAwake = next;
        const DWORD value = next ? 1 : 0;
        if (RegSetKeyValueW(HKEY_CURRENT_USER, settingsPath, displayValue, REG_DWORD, &value, sizeof(value)) != ERROR_SUCCESS)
            MessageBoxW(window, L"이번 실행에 적용했지만 다음 실행을 위해 저장하지 못했어요.", L"불씨", MB_ICONWARNING);
    }

    bool change(bool enable, ULONGLONG durationMinutes = 0) {
        // All power requests and releases run on the same UI thread.
        if (!configureClock(enable, durationMinutes != 0)) {
            MessageBoxW(window, L"타이머를 시작할 수 없습니다.", L"불씨", MB_ICONWARNING);
            return false;
        }
        if (!requestPower(enable, keepDisplayAwake)) {
            configureClock(on, deadline != 0);
            MessageBoxW(window, L"자동 절전 방지 상태를 바꾸지 못했습니다.", L"불씨", MB_ICONWARNING);
            return false;
        }
        on = enable;
        deadline = enable && durationMinutes ? GetTickCount64() + durationMinutes * 60000 : 0;
        frame = 0;
        drawTray();
        return true;
    }

    void tick() {
        if (!on) return;
        if (deadline && GetTickCount64() >= deadline) {
            // Avoid nested expiration messages if Windows presents a release error.
            if (requestPower(false, false)) {
                on = false;
                deadline = 0;
                configureClock(false, false);
                drawTray();
            }
            return;
        }
        if (animate) frame = (frame + 1) % flames.size();
        drawTray();
    }
} app;

bool readNumber(HWND dialog, int id, unsigned& value) {
    wchar_t text[16]{};
    GetDlgItemTextW(dialog, id, text, ARRAYSIZE(text));
    value = 0;
    for (const auto* ch = text; *ch; ++ch) {
        if (*ch < L'0' || *ch > L'9') return false;
        value = value * 10 + (*ch - L'0');
    }
    return true;
}

COLORREF timerBackground() {
    HIGHCONTRASTW contrast{};
    contrast.cbSize = sizeof(contrast);
    if (SystemParametersInfoW(SPI_GETHIGHCONTRAST, sizeof(contrast), &contrast, 0) &&
        (contrast.dwFlags & HCF_HIGHCONTRASTON)) return CLR_DEFAULT;

    DWORD light = 1, size = sizeof(light);
    const auto result = RegGetValueW(HKEY_CURRENT_USER,
        L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
        L"AppsUseLightTheme", RRF_RT_REG_DWORD, nullptr, &light, &size);
    return result == ERROR_SUCCESS && !light ? RGB(48, 41, 36) : RGB(255, 242, 230);
}

INT_PTR CALLBACK timerDialog(HWND dialog, UINT message, WPARAM wp, LPARAM) {
    if (message == WM_INITDIALOG || message == WM_SETTINGCHANGE || message == WM_THEMECHANGED) {
        SetWindowLongPtrW(dialog, DWLP_USER, timerBackground());
        if (message != WM_INITDIALOG) InvalidateRect(dialog, nullptr, TRUE);
    }
    if (message == WM_CTLCOLORDLG || message == WM_CTLCOLORSTATIC) {
        const auto color = static_cast<COLORREF>(GetWindowLongPtrW(dialog, DWLP_USER));
        if (color == CLR_DEFAULT) return FALSE;
        const auto dc = reinterpret_cast<HDC>(wp);
        SetDCBrushColor(dc, color);
        SetBkColor(dc, color);
        SetTextColor(dc, GetRValue(color) < 128 ? RGB(245, 237, 232) : RGB(52, 44, 39));
        return reinterpret_cast<INT_PTR>(GetStockObject(DC_BRUSH));
    }
    if (message == WM_INITDIALOG) {
        SendDlgItemMessageW(dialog, ID_HOURS, EM_SETLIMITTEXT, 7, 0);
        SendDlgItemMessageW(dialog, ID_MINUTES, EM_SETLIMITTEXT, 7, 0);
        SetDlgItemInt(dialog, ID_HOURS, app.hoursInput, FALSE);
        SetDlgItemInt(dialog, ID_MINUTES, app.minutesInput, FALSE);
        SetFocus(GetDlgItem(dialog, ID_MINUTES));
        SendDlgItemMessageW(dialog, ID_MINUTES, EM_SETSEL, 0, -1);
        return FALSE;
    }
    if (message == WM_CLOSE || (message == WM_COMMAND && LOWORD(wp) == IDCANCEL)) {
        EndDialog(dialog, IDCANCEL);
        return TRUE;
    }
    if (message != WM_COMMAND) return FALSE;
    unsigned hours, minutes;
    const bool valid = readNumber(dialog, ID_HOURS, hours) &&
                       readNumber(dialog, ID_MINUTES, minutes) && (hours || minutes);
    if (HIWORD(wp) == EN_CHANGE) EnableWindow(GetDlgItem(dialog, IDOK), valid);
    if (LOWORD(wp) == IDOK && valid && app.change(true, hours * 60ULL + minutes)) {
        app.hoursInput = hours;
        app.minutesInput = minutes;
        EndDialog(dialog, IDOK);
    }
    return TRUE;
}

void showMenu(POINT point) {
    const auto menu = CreatePopupMenu();
    if (!menu) return;
    AppendMenuW(menu, MF_STRING, toggle, app.menuStatus().c_str());
    AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(menu, MF_STRING | (app.keepDisplayAwake ? MF_CHECKED : MF_UNCHECKED),
                toggleDisplay, L"화면도 켜두기");
    AppendMenuW(menu, MF_STRING, setTimer, L"타이머 설정…");
    AppendMenuW(menu, MF_STRING, setShortcut, L"단축키 설정…");
    AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
    AppendMenuW(menu, MF_STRING, quit, L"불씨 종료");
    SetForegroundWindow(app.window);
    const int command = TrackPopupMenuEx(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON,
                                        point.x, point.y, app.window, nullptr);
    DestroyMenu(menu);
    PostMessageW(app.window, WM_NULL, 0, 0);
    if (command) SendMessageW(app.window, WM_COMMAND, command, 0);
}

void handleCommand(UINT command) {
    switch (command) {
        case toggleDisplay: app.toggleDisplayPreference(); break;
        case setShortcut: showShortcutSettings(app.window, app.instance); break;
        case toggle: app.change(!app.on); break;
        case setTimer: DialogBoxW(app.instance, MAKEINTRESOURCEW(ID_TIMER_DIALOG),
                                  app.window, timerDialog); break;
        case quit: DestroyWindow(app.window); break;
    }
}

LRESULT CALLBACK windowProc(HWND window, UINT message, WPARAM wp, LPARAM lp) {
    if (message == app.taskbarCreated && app.taskbarCreated) {
        app.drawTray(true);
        return 0;
    }
    switch (message) {
        case trayMessage: {
            const UINT event = LOWORD(lp);
            if (app.modernTray ? (event == NIN_SELECT || event == NIN_KEYSELECT)
                               : event == WM_LBUTTONUP) {
                app.change(!app.on);
            } else if (app.modernTray ? event == WM_CONTEXTMENU : event == WM_RBUTTONUP) {
                POINT p = { GET_X_LPARAM(wp), GET_Y_LPARAM(wp) };
                if (!app.modernTray || (p.x == -1 && p.y == -1)) GetCursorPos(&p);
                showMenu(p);
            }
            return 0;
        }
        case WM_COMMAND: handleCommand(LOWORD(wp)); return 0;
        case WM_HOTKEY:
            if (shouldToggleForShortcut(wp, lp)) app.change(!app.on);
            return 0;
        case WM_TIMER: if (wp == clockId) app.tick(); return 0;
        case WM_SETTINGCHANGE: app.refreshAnimationSetting(); return 0;
        case WM_CLOSE: DestroyWindow(window); return 0;
        case WM_DESTROY: {
            releaseShortcut(window);
            KillTimer(window, clockId);
            if (app.on) SetThreadExecutionState(ES_CONTINUOUS);
            auto data = app.notification();
            Shell_NotifyIconW(NIM_DELETE, &data);
            PostQuitMessage(0);
            return 0;
        }
    }
    return DefWindowProcW(window, message, wp, lp);
}
} // namespace

int WINAPI wWinMain(HINSTANCE instance, HINSTANCE, PWSTR, int) {
    HANDLE singleton = CreateMutexW(nullptr, FALSE, L"Local\\Bulssi.Windows.Tray");
    if (!singleton) return 1;
    if (GetLastError() == ERROR_ALREADY_EXISTS) { CloseHandle(singleton); return 0; }
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
    app.instance = instance;
    auto load = [instance](int id) {
        return static_cast<HICON>(LoadImageW(instance, MAKEINTRESOURCEW(id), IMAGE_ICON,
            GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), LR_SHARED));
    };
    app.logs = load(ID_LOGS);
    if (!app.logs) return 1;
    for (unsigned i = 0; i < app.flames.size(); ++i) {
        app.flames[i] = load(ID_FIRST_FLAME + i);
        if (!app.flames[i]) return 1;
    }
    WNDCLASSW cls{};
    cls.hInstance = instance;
    cls.lpszClassName = windowClass;
    cls.lpfnWndProc = windowProc;
    cls.hIcon = load(ID_APP_ICON);
    if (!RegisterClassW(&cls)) return 1;
    app.window = CreateWindowExW(WS_EX_TOOLWINDOW, windowClass, L"불씨", WS_POPUP,
                                 0, 0, 0, 0, nullptr, nullptr, instance, nullptr);
    if (!app.window) return 1;
    app.loadDisplayPreference();
    restoreShortcut(app.window);
    app.taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
    app.refreshAnimationSetting();
    app.drawTray(true);
    MSG msg{};
    int result;
    while ((result = GetMessageW(&msg, nullptr, 0, 0)) > 0) {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
    }
    CloseHandle(singleton);
    return result < 0 ? 1 : 0;
}
