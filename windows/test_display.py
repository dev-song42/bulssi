"""Check the packaged app's power requests on the English Windows Actions image."""
import ctypes as ct
from ctypes import wintypes as w
from contextlib import contextmanager
from pathlib import Path
import subprocess
import sys
import time

from test_shortcut import WM_CLOSE, OPEN_TIMER, OK, api, command, find_window, get_child, pid, post, send, text, wait

TOGGLE, KEEP_DISPLAY = 1, 5
set_int = api("SetDlgItemInt", w.BOOL, w.HWND, ct.c_int, w.UINT, w.BOOL)


@contextmanager
def launch(exe):
    process = subprocess.Popen([str(exe)])
    try:
        tray = wait(lambda: find_window("Bulssi.TrayWindow", None), "tray startup")
        assert pid(tray) == process.pid
        wait(lambda: "꺼짐" in text(tray), "must launch off")
        yield tray
        assert post(tray, WM_CLOSE, 0, 0)
        assert process.wait(timeout=8) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()


def check_requests(system, display):
    deadline = time.monotonic() + 8
    while True:
        output = subprocess.check_output(["powercfg", "/requests"])
        report = output.decode("utf-16le" if b"\x00" in output else "mbcs", errors="replace")
        section = ""
        owners = set()
        sections = set()
        for line in report.splitlines():
            line = line.strip()
            if line.endswith(":"):
                section = line[:-1]
                sections.add(section)
            elif "bulssi.exe" in line.lower():
                owners.add(section)
        assert {"DISPLAY", "SYSTEM"} <= sections, report
        if ("SYSTEM" in owners, "DISPLAY" in owners) == (system, display):
            return
        if time.monotonic() >= deadline:
            raise AssertionError(f"Expected Bulssi system={system}, display={display}\n{report}")
        time.sleep(0.2)


def exercise(exe):
    with launch(exe) as tray:
        command(tray, TOGGLE)
        check_requests(True, False)
        command(tray, KEEP_DISPLAY)
        check_requests(True, True)
        command(tray, KEEP_DISPLAY)
        check_requests(True, False)
        command(tray, TOGGLE)
        check_requests(False, False)
        command(tray, KEEP_DISPLAY)
        wait(lambda: "꺼짐" in text(tray), "setting must not start a session")
        check_requests(False, False)

    with launch(exe) as tray:
        check_requests(False, False)
        command(tray, TOGGLE)
        check_requests(True, True)
        command(tray, TOGGLE)
        check_requests(False, False)
        command(tray, OPEN_TIMER)
        timer = wait(lambda: find_window("#32770", "불씨 타이머"), "timer dialog")
        minutes = wait(lambda: get_child(timer, 202), "minutes input")
        def input_text():
            buffer = ct.create_unicode_buffer(16)
            send(minutes, 0x000D, len(buffer), ct.addressof(buffer))  # WM_GETTEXT
            return buffer.value
        wait(lambda: input_text() == "30", "timer dialog initialization")
        assert set_int(timer, 202, 1, False)
        assert input_text() == "1", "minutes input did not change"
        command(timer, OK)
        wait(lambda: "남음" in text(tray), "timer start")
        assert "00:01" in text(tray), f"Expected a one-minute timer, got {text(tray)!r}"
        check_requests(True, True)
        command(tray, KEEP_DISPLAY)
        check_requests(True, False)
        command(tray, KEEP_DISPLAY)
        check_requests(True, True)
        deadline = time.monotonic() + 68
        while "꺼짐" not in text(tray):
            assert time.monotonic() < deadline, f"Timer did not expire: {text(tray)!r}"
            time.sleep(0.25)
        check_requests(False, False)


if __name__ == "__main__":
    exercise(Path(sys.argv[1]).resolve(strict=True))
    print("PASS: OS power requests, default off, live changes, restore, manual stop and one-minute expiry")
