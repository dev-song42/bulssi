"""Exercise the packaged tray app on an isolated Windows Actions runner."""
from contextlib import contextmanager
import ctypes as ct
from ctypes import wintypes as w
from pathlib import Path
import subprocess
import sys
import time

user = ct.WinDLL("user32", use_last_error=True)


def api(name, result, *arguments):
    fn = getattr(user, name)
    fn.restype, fn.argtypes = result, arguments
    return fn


find_window = api("FindWindowW", w.HWND, w.LPCWSTR, w.LPCWSTR)
window_text = api("GetWindowTextW", ct.c_int, w.HWND, w.LPWSTR, ct.c_int)
get_pid = api("GetWindowThreadProcessId", w.DWORD, w.HWND, ct.POINTER(w.DWORD))
get_child = api("GetDlgItem", w.HWND, w.HWND, ct.c_int)
post = api("PostMessageW", w.BOOL, w.HWND, w.UINT, w.WPARAM, w.LPARAM)
send = api("SendMessageW", w.LPARAM, w.HWND, w.UINT, w.WPARAM, w.LPARAM)
register = api("RegisterHotKey", w.BOOL, w.HWND, ct.c_int, w.UINT, w.UINT)
unregister = api("UnregisterHotKey", w.BOOL, w.HWND, ct.c_int)
foreground = api("GetForegroundWindow", w.HWND)
# keybd_event feeds the system input stream so Windows must route the registered hotkey.
keyboard = api("keybd_event", None, w.BYTE, w.BYTE, w.DWORD, ct.c_size_t)

WM_COMMAND, WM_CLOSE = 0x111, 0x10
HKM_SETHOTKEY, HKM_GETHOTKEY = 0x401, 0x402
OPEN_TIMER, OPEN_SHORTCUT = 2, 4
FIELD, HINT, CLEAR = 211, 212, 213
OK, CANCEL = 1, 2
CTRL_ALT = 0x06  # HOTKEYF_CONTROL | HOTKEYF_ALT in the native control
B, J = ord("B"), ord("J")


def wait(read, description):
    deadline = time.monotonic() + 8
    while time.monotonic() < deadline:
        value = read()
        if value:
            return value
        time.sleep(0.05)
    raise AssertionError(description)


def text(hwnd):
    buffer = ct.create_unicode_buffer(160)
    window_text(hwnd, buffer, len(buffer))
    return buffer.value


def pid(hwnd):
    value = w.DWORD()
    get_pid(hwnd, ct.byref(value))
    return value.value


def command(hwnd, action):
    assert post(hwnd, WM_COMMAND, action, 0)


@contextmanager
def other_foreground():
    # A fresh runner may return focus to the tray owner when its dialog closes.
    # Put a real, separate-process window under the cursor and click to focus it.
    create = api("CreateWindowExW", w.HWND, w.DWORD, w.LPCWSTR, w.LPCWSTR, w.DWORD,
                 ct.c_int, ct.c_int, ct.c_int, ct.c_int, w.HWND, w.HMENU, w.HINSTANCE, w.LPVOID)
    destroy = api("DestroyWindow", w.BOOL, w.HWND)
    move = api("SetCursorPos", w.BOOL, ct.c_int, ct.c_int)
    mouse = api("mouse_event", None, w.DWORD, w.DWORD, w.DWORD, w.DWORD, ct.c_size_t)
    # WS_EX_TOPMOST and WS_POPUP | WS_VISIBLE make the click independent of Explorer.
    window = create(8, "STATIC", "Bulssi shortcut test", 0x90000000, 20, 20, 180, 80,
                    None, None, None, None)
    assert window
    try:
        assert move(60, 50)
        mouse(2, 0, 0, 0, 0)
        mouse(4, 0, 0, 0, 0)
        wait(lambda: foreground() == window, "Could not focus the other app")
        yield
        assert foreground() == window, "Bulssi stole focus"
    finally:
        destroy(window)


def press(key):
    for code in (0x11, 0x12, key):
        keyboard(code, 0, 0, 0)
    for code in (key, 0x12, 0x11):
        keyboard(code, 0, 2, 0)


def exercise(exe, second_launch):
    process = subprocess.Popen([str(exe)])
    try:
        tray = wait(lambda: find_window("Bulssi.TrayWindow", None), "tray startup")
        assert pid(tray) == process.pid

        def dialog(action, title):
            command(tray, action)
            handle = wait(lambda: find_window("#32770", title), title)
            assert pid(handle) == process.pid
            return handle

        def state(label):
            wait(lambda: label in text(tray), "Expected tray state " + label + ", got " + text(tray))

        def closed(title):
            wait(lambda: not find_window("#32770", title), "Dialog did not close: " + title)

        title = "불씨 단축키"
        state("꺼짐")
        settings = dialog(OPEN_SHORTCUT, title)
        field = get_child(settings, FIELD)
        assert field
        if not second_launch:
            assert send(field, HKM_GETHOTKEY, 0, 0) == 0
            send(field, HKM_SETHOTKEY, B | CTRL_ALT << 8, 0)
            command(settings, OK)
            closed(title)

            # Another owner occupies J. A failed replacement must leave B registered.
            assert register(None, 19, 3, J)
            try:
                settings = dialog(OPEN_SHORTCUT, title)
                send(get_child(settings, FIELD), HKM_SETHOTKEY, J | CTRL_ALT << 8, 0)
                command(settings, OK)
                wait(lambda: "사용 중" in text(get_child(settings, HINT)), "Missing conflict feedback")
                command(settings, CANCEL)
                closed(title)
            finally:
                unregister(None, 19)
            with other_foreground():
                press(B)
                state("직접 끌 때까지")
                press(B)
                state("꺼짐")
            settings = dialog(OPEN_SHORTCUT, title)
            send(get_child(settings, FIELD), HKM_SETHOTKEY, J | CTRL_ALT << 8, 0)
            command(settings, OK)
            closed(title)
            assert register(None, 20, 3, B), "Previous combination was not released"
            unregister(None, 20)
        else:
            assert send(field, HKM_GETHOTKEY, 0, 0) == J | CTRL_ALT << 8
            command(settings, CANCEL)
            closed(title)
            timer = dialog(OPEN_TIMER, "불씨 타이머")
            command(timer, OK)
            closed("불씨 타이머")
            state("남음")
            press(J)
            state("꺼짐")
            press(J)
            state("직접 끌 때까지")
            settings = dialog(OPEN_SHORTCUT, title)
            command(settings, CLEAR)
            closed(title)
            assert register(None, 21, 3, J), "Removed combination is still registered"
            unregister(None, 21)
            settings = dialog(OPEN_SHORTCUT, title)
            assert send(get_child(settings, FIELD), HKM_GETHOTKEY, 0, 0) == 0
            command(settings, CANCEL)
            closed(title)

        assert post(tray, WM_CLOSE, 0, 0)
        assert process.wait(timeout=8) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()


if __name__ == "__main__":
    executable = Path(sys.argv[1]).resolve(strict=True)
    exercise(executable, False)
    exercise(executable, True)
    print("PASS: packaged global shortcut toggles on/off, conflict, replace, restore, timer cancellation, clear")
