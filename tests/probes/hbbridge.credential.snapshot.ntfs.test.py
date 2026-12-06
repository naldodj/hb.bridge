#!/usr/bin/env python3
"""Verify bounded NTFS reads against owned synthetic files."""

import argparse
import ctypes
import os
from pathlib import Path
import re
import runpy
import stat
import subprocess
import tempfile


NAME = "hbbridge-ntfs-snapshot.ini"
ADMISSION_NAME = "configuração.ini"
EXPECTED = "expected.bin"
LIMIT = 1024 * 1024
PAYLOAD = "ação".encode("utf-8") + b"\x00binary\r\n"
REFUSED = (-1, -1)


def run_probe(executable, args, root):
    return subprocess.run([executable, *args], cwd=root, stdin=subprocess.DEVNULL,
                          capture_output=True, text=True, check=True, timeout=20)


def encoded_path(path):
    return str(path).encode("utf-8").hex()


def snapshot(executable, path, root, compare=True, admission=False):
    args = ["--snapshot-ini" if admission else "--snapshot", encoded_path(path)]
    if compare:
        args.append(EXPECTED)
    result = run_probe(executable, args, root)
    report = re.fullmatch(r"SNAPSHOT_STATUS=(\d+);BYTES=(-?\d+);MATCH=(-?\d+)", result.stdout.strip())
    diagnostic = result.stderr.strip()
    if not report or (diagnostic and not re.fullmatch(r"SNAPSHOT_STAGE=[A-Za-z0-9.]+ WIN32=\d+", diagnostic)):
        raise AssertionError("unexpected snapshot report")
    return tuple(map(int, report.groups())), diagnostic


def exercise(executable, root, require_audit, admission=False):
    directory = root / "configuração"
    directory.mkdir()
    name = ADMISSION_NAME if admission else NAME
    target = directory / name
    expected = root / EXPECTED
    expected.write_bytes(PAYLOAD)
    target.write_bytes(PAYLOAD)
    checks = 0

    def check(report, wanted, label):
        nonlocal checks
        observed, diagnostic = report
        if observed != wanted:
            raise AssertionError(f"{label}: {observed} {diagnostic}")
        checks += 1
        print("PASS " + label)

    def probe(path, compare=True):
        return snapshot(executable, path, root, compare=compare, admission=admission)

    def verify(path, wanted, label):
        check(probe(path), wanted, label)

    def verify_reparse_ancestor():
        redirect = root / "reparse-parent"
        try:
            redirect.symlink_to(directory, target_is_directory=True)
        except OSError as error:
            if error.winerror != 1314:
                raise
            print("SKIP reparse-parent fixture requires symbolic link creation")
        else:
            try:
                verify(redirect / name, (3, *REFUSED), "reparse ancestor refused")
            finally:
                redirect.rmdir()

    verify(name, (1, *REFUSED), "relative path refused")
    verify(expected, (1, *REFUSED), "wrong extension refused" if admission else "non-fixture basename refused")
    verify(str(target) + ":synthetic", (1, *REFUSED), "named stream path refused")
    if admission:
        for path, label in (
            (f"{root.drive}{directory.name}\\{name}", "drive-relative path refused"),
            (f"{directory}\\\\{name}", "repeated separators refused"),
            (f"{directory}\\.\\{name}", "dot component refused"),
            (f"{directory}\\..\\{directory.name}\\{name}", "parent traversal refused"),
            (f"{target} ", "trailing space refused"),
            (f"{target}.", "trailing dot refused"),
            (directory / "NUL.ini", "reserved DOS device basename refused"),
            (f"\\\\localhost\\{root.drive[0]}$\\{target.relative_to(root.anchor)}", "UNC prefix refused"),
            (f"\\\\?\\{target}", "extended prefix refused"),
        ):
            verify(path, (1, *REFUSED), label)
        verify_reparse_ancestor()
    baseline = probe(target)
    if baseline[0][0] == 9 and not require_audit:
        check(baseline, (9, *REFUSED), "missing audit privilege returns no bytes")
        if target.read_bytes() != PAYLOAD or set(directory.iterdir()) != {target}:
            raise AssertionError("privilege refusal modified the fixture")
        return checks
    check(baseline, (0, len(PAYLOAD), 1), "Unicode path and binary bytes")
    check(probe(target, compare=False), (0, len(PAYLOAD), -1), "count without comparison")
    expected.write_bytes(PAYLOAD + b"x")
    verify(target, (0, len(PAYLOAD), 0), "comparison rejects different bytes")
    for size, status in ((LIMIT, 0), (0, 3), (LIMIT + 1, 3)):
        data = bytes(size)
        target.write_bytes(data)
        expected.write_bytes(data)
        verify(target, (0, size, 1) if status == 0 else (status, *REFUSED), f"size boundary {size}")
    target.write_bytes(PAYLOAD)
    expected.write_bytes(PAYLOAD)

    stream = Path(str(target) + ":synthetic")
    stream.write_bytes(b"synthetic alternate stream")
    verify(target, (3, *REFUSED), "alternate stream refused")
    if stream.read_bytes() != b"synthetic alternate stream":
        raise AssertionError("snapshot modified an alternate stream")
    stream.unlink()
    alias = directory / "hardlink.ini"
    os.link(target, alias)
    verify(target, (3, *REFUSED), "hard link refused")
    alias.unlink()

    target.chmod(stat.S_IREAD)
    try:
        verify(target, (3, *REFUSED), "read-only attribute refused")
    finally:
        target.chmod(stat.S_IREAD | stat.S_IWRITE)
    sharing = runpy.run_path(str(Path(__file__).with_name("hbbridge.credential.sharing.test.py")))
    for access, report, label in (
        (sharing["WRITE"], (5, *REFUSED), "existing writer blocks snapshot"),
        (0x00010000, (5, *REFUSED), "existing delete access blocks snapshot"),
        (sharing["READ"], (0, len(PAYLOAD), 1), "compatible reader permits snapshot"),
    ):
        handle, error = sharing["open_file"](target, access, sharing["SHARE_ALL"])
        if handle is None:
            raise ctypes.WinError(error)
        try:
            verify(target, report, label)
        finally:
            sharing["close_file"](handle)

    missing = root / name
    verify(missing, (6, *REFUSED), "missing fixture returns no bytes")
    missing.mkdir()
    verify(missing, (3, *REFUSED), "directory refused")
    missing.rmdir()
    if not admission:
        verify_reparse_ancestor()

    audit = root / "hbbridge-audit-fixture.ini"
    created = run_probe(executable, [encoded_path(audit), "audit-fixture"], root)
    if created.stdout.strip() != "AUDIT_STATUS=0" or created.stderr.strip():
        raise AssertionError("protected audit fixture creation failed")
    audit.rename(missing)
    expected.write_bytes(b"synthetic audit fixture")
    before = missing.stat()
    verify(missing, (0, before.st_size, 1), "snapshot with a protected audit ACE")
    after = missing.stat()
    if (before.st_size, before.st_mtime_ns, before.st_file_attributes) != (
            after.st_size, after.st_mtime_ns, after.st_file_attributes):
        raise AssertionError("snapshot modified audited fixture attributes")
    if target.read_bytes() != PAYLOAD or missing.read_bytes() != expected.read_bytes():
        raise AssertionError("snapshot modified a fixture")
    if set(root.iterdir()) != {directory, expected, missing} or set(directory.iterdir()) != {target}:
        raise AssertionError("snapshot left unexpected files")
    return checks


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("probe")
    parser.add_argument("--require-audit", action="store_true")
    parser.add_argument("--admission", action="store_true", help="test typed INI snapshot admission")
    args = parser.parse_args()
    if os.name != "nt":
        raise SystemExit("This snapshot test requires Windows")
    executable = str(Path(args.probe).resolve(strict=True))
    with tempfile.TemporaryDirectory(prefix="hbbridge-ntfs-snapshot-") as directory:
        checks = exercise(executable, Path(directory), args.require_audit, admission=args.admission)
    print(f"Credential NTFS snapshot checks: {checks}; failures: 0")


if __name__ == "__main__":
    main()
