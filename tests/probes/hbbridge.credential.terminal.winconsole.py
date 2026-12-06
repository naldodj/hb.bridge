"""Exercise the synthetic Harbour terminal probe in disposable Win32 consoles."""

import ctypes as C
from ctypes import wintypes as W
import io
import msvcrt
import os
from pathlib import Path
import subprocess
import sys
import time


class KeyEvent(C.Structure):
    _fields_ = [
        ("down", W.BOOL), ("repeat", W.WORD), ("key", W.WORD),
        ("scan", W.WORD), ("char", W.WORD), ("control", W.DWORD),
    ]


class InputRecord(C.Structure):
    # KEY_EVENT_RECORD is the full 16-byte size of the INPUT_RECORD union.
    _fields_ = [("kind", W.WORD), ("event", KeyEvent)]


class Coord(C.Structure):
    _fields_ = [("x", C.c_short), ("y", C.c_short)]


class BufferInfo(C.Structure):
    _fields_ = [
        ("size", Coord), ("cursor", Coord), ("attributes", W.WORD),
        ("window", W.SMALL_RECT), ("max_window", Coord),
    ]


kernel = C.WinDLL("kernel32", use_last_error=True)


def bind(name, *args):
    function = getattr(kernel, name)
    function.argtypes = args
    function.restype = W.BOOL

    def checked(result, _function, _args):
        if not result:
            raise C.WinError(C.get_last_error())
        return result

    function.errcheck = checked
    return function


get_mode = bind("GetConsoleMode", W.HANDLE, C.POINTER(W.DWORD))
set_mode = bind("SetConsoleMode", W.HANDLE, W.DWORD)
get_screen_info = bind("GetConsoleScreenBufferInfo", W.HANDLE, C.POINTER(BufferInfo))
read_screen = bind("ReadConsoleOutputCharacterW", W.HANDLE, W.LPWSTR, W.DWORD, Coord, C.POINTER(W.DWORD))
write_input = bind("WriteConsoleInputW", W.HANDLE, C.POINTER(InputRecord), W.DWORD, C.POINTER(W.DWORD))
pending_input = bind("GetNumberOfConsoleInputEvents", W.HANDLE, C.POINTER(W.DWORD))
set_handler = bind("SetConsoleCtrlHandler", C.c_void_p, W.BOOL)
control_event = bind("GenerateConsoleCtrlEvent", W.DWORD, W.DWORD)
kernel.GetConsoleProcessList.argtypes = [C.POINTER(W.DWORD), W.DWORD]
kernel.GetConsoleProcessList.restype = W.DWORD

ECHO = 0x0004
CASES = {
    "unicode-spaces": ("  synthetic-é-secret  ", 0, "TERMINAL_PROBE_MATCH_PADDED"),
    "surrogate-pair": ("synthetic-🚀-secret", 0, "TERMINAL_PROBE_MATCH_SUPPLEMENTARY"),
    "empty": ("", 1, "TERMINAL_PROBE_STATUS=3"),
    "limit": ("x" * 4096, 0, "TERMINAL_LIMIT_MATCH"),
    "oversize": ("x" * 4097, 1, "TERMINAL_PROBE_STATUS=3"),
    "cancel": (None, 1, "TERMINAL_PROBE_STATUS=4"),
    "cancel-partial": ("synthetic-partial", 1, "TERMINAL_PROBE_STATUS=4"),
}


def check_members(expected):
    members = (W.DWORD * 8)()
    count = kernel.GetConsoleProcessList(members, len(members))
    if count != len(expected) or set(members[:count]) != expected:
        raise AssertionError("test worker does not own an isolated console")


def input_mode(handle):
    mode = W.DWORD()
    get_mode(handle, C.byref(mode))
    return mode.value


def screen_text(handle):
    info = BufferInfo()
    get_screen_info(handle, C.byref(info))
    length = info.size.x * (info.cursor.y + 1)
    data = C.create_unicode_buffer(length)
    copied = W.DWORD()
    read_screen(handle, data, length, Coord(0, 0), C.byref(copied))
    if copied.value != length:
        raise AssertionError("incomplete console capture")
    return data[:copied.value]


def type_keys(handle, text):
    encoded = text.encode("utf-16-le")
    units = [int.from_bytes(encoded[i:i + 2], "little") for i in range(0, len(encoded), 2)]
    for offset in range(0, len(units), 64):
        events = []
        for unit in units[offset:offset + 64]:
            key = 0x0D if unit == 0x0D else 0
            for down in (True, False):
                events.append(InputRecord(1, KeyEvent(down, 1, key, 0, unit, 0)))
        records = (InputRecord * len(events))(*events)
        written = W.DWORD()
        write_input(handle, records, len(records), C.byref(written))
        if written.value != len(records):
            raise AssertionError("incomplete console input")


def interact(executable, args=(), payload=None, cancel=False, on_prompt=None, prompted=True):
    check_members({os.getpid()})
    with io.FileIO("CONIN$", "r+b") as source, io.FileIO("CONOUT$", "r+b") as screen:
        in_handle = msvcrt.get_osfhandle(source.fileno())
        out_handle = msvcrt.get_osfhandle(screen.fileno())
        # Some parent processes start with Ctrl+C ignored. Enable it for the
        # probe, then immunize only this worker after the child has started.
        set_handler(None, False)
        set_mode(in_handle, input_mode(in_handle) | ECHO)
        original = input_mode(in_handle)
        child = subprocess.Popen([executable, *args], stdin=source, stdout=screen, stderr=screen)
        try:
            set_handler(None, True)
            if not prompted:
                return child.wait(timeout=12), screen_text(out_handle)
            deadline = time.monotonic() + 12
            while "Password: " not in screen_text(out_handle):
                if child.poll() is not None or time.monotonic() >= deadline:
                    raise AssertionError("prompt did not appear")
                time.sleep(0.02)
            if input_mode(in_handle) & ECHO:
                raise AssertionError("echo was enabled at the prompt")
            if on_prompt is not None:
                on_prompt()
            if cancel and payload is not None:
                type_keys(in_handle, payload)
                count = W.DWORD()
                while True:
                    pending_input(in_handle, C.byref(count))
                    if count.value == 0:
                        break
                    if time.monotonic() >= deadline:
                        raise AssertionError("reader did not consume partial input")
                    time.sleep(0.02)
            if cancel:
                check_members({os.getpid(), child.pid})
                control_event(0, 0)  # CTRL_C_EVENT to this private console only
            else:
                type_keys(in_handle, payload + "\r")
            code = child.wait(timeout=12)
            transcript = screen_text(out_handle)
            if input_mode(in_handle) != original:
                raise AssertionError("the console input mode was not restored")
            return code, transcript
        finally:
            if child.poll() is None:
                child.kill()
                child.wait(timeout=5)


def run_worker(executable, case):
    payload, expected_exit, marker = CASES[case]
    code, transcript = interact(executable, payload=payload,
                                cancel=case in ("cancel", "cancel-partial"))
    if code != expected_exit or marker not in transcript:
        raise AssertionError(f"unexpected probe outcome (exit {code})")
    # A full allowlist catches even one echoed character. Never print the screen.
    if transcript.split() != ["Password:", "TERMINAL_MODE_RESTORED", marker]:
        raise AssertionError("unexpected text in the private console")


def run_isolated(script, *args, cwd=None):
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = subprocess.SW_HIDE
    return subprocess.run(
        [sys.executable, script, *args], cwd=cwd,
        creationflags=subprocess.CREATE_NEW_CONSOLE, startupinfo=startup,
        stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=35,
    )


def main():
    if len(sys.argv) == 4 and sys.argv[1] == "--worker":
        run_worker(sys.argv[2], sys.argv[3])
        return
    if len(sys.argv) != 2:
        raise SystemExit("Usage: terminal.winconsole.py <probe-executable>")
    executable = str(Path(sys.argv[1]).resolve(strict=True))
    script = str(Path(__file__).resolve())
    for case in CASES:
        result = run_isolated(script, "--worker", executable, case)
        if result.returncode:
            raise SystemExit(f"Win32 console case {case} failed:\n{result.stderr}")
        print(f"PASS Win32 console {case}")
    print(f"Credential Win32 console checks: {len(CASES)}; failures: 0")


if __name__ == "__main__":
    main()
