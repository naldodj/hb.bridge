#!/usr/bin/env python3
"""Exercise the product credential editor with a disposable synthetic profile."""

import argparse
import os
from pathlib import Path
import re
import runpy
import signal
import stat
import subprocess
import sys
import tempfile


PASSWORD = "  synthetic-é-replacement  ".encode("utf-8")
MODE = "--credential-update"
PROFILE = "--profile=mssql/example"
CONFIG = "credential-update-cli.ini"
KEY = "credential-update-cli.key"
LOCK = CONFIG + ".hbbridge.lock"
TRUSTED_ATTRIBUTE = "trusted.hbbridge_acceptance"
DISPLAY_CONTROLS = re.compile(rb"\x1b(?:\[[0-?]*[ -/]*[@-~]|\([0-9A-Za-z])")


def run(executable, args, directory, payload=b""):
    result = subprocess.run([executable, *args], cwd=directory, input=payload,
                            capture_output=True, timeout=15, check=False)
    return result.returncode, result.stdout + result.stderr


def expect(result, exit_code, status, prompted=False):
    code, output = result
    # The product's Harbour terminal driver may emit display controls on exit.
    output = DISPLAY_CONTROLS.sub(b"", output)
    prompt = b"Password: "
    if any(secret in output for secret in
           (PASSWORD.strip(), b"synthetic old password", b"synthetic-argv-value", b"enc:v1:")):
        raise AssertionError("credential data appeared in command output")
    if output.count(prompt) != int(prompted):
        raise AssertionError("unexpected password prompt count")
    if prompted:
        # GTTRM can probe terminal capabilities before the native reader prompts.
        output = output.partition(prompt)[2]
    if code != exit_code or output.strip() != b"Credential update: " + status:
        raise AssertionError(f"unexpected credential command outcome (exit {code})")


def check_fixture(fixture, mode, directory):
    code, output = run(fixture, ["--credential-update-fixture=" + mode], directory)
    expected = b"CREDENTIAL_UPDATE_FIXTURE_" + mode.upper().encode("ascii") + b"_OK"
    if code != 0 or output.strip() != expected:
        raise AssertionError(f"synthetic profile fixture failed ({mode})")


def metadata(path):
    info = path.stat()
    return info.st_uid, info.st_gid, stat.S_IMODE(info.st_mode)


def check_artifacts(directory, locked=False):
    expected = {CONFIG, KEY}
    if locked:
        expected.add(LOCK)
    if {item.name for item in Path(directory).iterdir()} != expected:
        raise AssertionError("unexpected fixture artifacts")


def exercise_linux(product, fixture, root, refusal):
    import fcntl

    run_terminal = runpy.run_path(str(Path(__file__).with_name(
        "hbbridge.credential.terminal.pty.py")))["run_terminal"]
    cases = ("admission-refusal",) if refusal else (
        "invalid-arguments", "redirect", "cancel", "conflict", "busy", "unsafe-mode",
        "trusted-xattr", "publish",
    )
    for case in cases:
        with tempfile.TemporaryDirectory(prefix="hbbridge-update-cli-", dir=root) as directory:
            check_fixture(fixture, "setup", directory)
            target = Path(directory, CONFIG)
            key = Path(directory, KEY)
            args = (MODE, "--config=" + str(target), PROFILE)
            if case == "unsafe-mode":
                target.chmod(0o640)
            original = target.read_bytes()
            key_bytes = key.read_bytes()
            original_mode = metadata(target)
            original_inode = target.stat().st_ino
            if case == "admission-refusal":
                expect(run(product, args, directory), 1, refusal)
            elif case == "invalid-arguments":
                expect(run(product, (*args, "--password=synthetic-argv-value"), directory), 1, b"FAIL")
                expect(run(product, (*args, PROFILE), directory), 1, b"FAIL")
                expect(run(product, (MODE, "--config=" + CONFIG, PROFILE), directory), 1, b"FAIL")
            elif case == "redirect":
                expect(run(product, args, directory, PASSWORD + b"\n"), 1, b"FAIL")
            elif case == "cancel":
                result = run_terminal(product, args=args, cwd=directory, interrupt=signal.SIGINT)
                expect(result, 1, b"FAIL", prompted=True)
            elif case == "conflict":
                original += b"# synthetic edit while prompting\n"
                result = run_terminal(product, PASSWORD + b"\n", args=args, cwd=directory,
                                      on_prompt=lambda: target.write_bytes(original))
                expect(result, 1, b"CONFIG CHANGED", prompted=True)
            elif case == "busy":
                lock = Path(directory, LOCK)
                lock.touch(mode=0o600, exist_ok=False)
                with lock.open("rb") as guard:
                    fcntl.flock(guard, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    result = run_terminal(product, PASSWORD + b"\n", args=args, cwd=directory)
                    expect(result, 1, b"FAIL", prompted=True)
            elif case == "unsafe-mode":
                expect(run(product, args, directory), 1, b"FAIL")
            elif case == "trusted-xattr":
                os.setxattr(target, TRUSTED_ATTRIBUTE, b"synthetic metadata")
                expect(run(product, args, directory), 1, b"FAIL")
                if os.getxattr(target, TRUSTED_ATTRIBUTE) != b"synthetic metadata":
                    raise AssertionError("original extended attribute was changed")
            else:
                with target.open("rb") as reader:
                    result = run_terminal(product, PASSWORD + b"\n", args=args, cwd=directory)
                    expect(result, 0, b"PASS", prompted=True)
                    if reader.read() != original:
                        raise AssertionError("open reader lost the previous INI")
                check_fixture(fixture, "verify", directory)
            if key.read_bytes() != key_bytes or metadata(target) != original_mode:
                raise AssertionError("key bytes or INI ownership and mode changed")
            published = case == "publish"
            if (target.stat().st_ino != original_inode) != published:
                raise AssertionError("unexpected INI identity")
            if not published and target.read_bytes() != original:
                raise AssertionError("refused update changed the INI")
            check_artifacts(directory, locked=published or case == "busy")
        print(f"PASS credential update {case}")
    return len(cases)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("product")
    parser.add_argument("fixture")
    parser.add_argument("--fixture-root", default="/var/tmp")
    refusal = parser.add_mutually_exclusive_group()
    refusal.add_argument("--expect-metadata-refusal", dest="refusal",
                         action="store_const", const=b"METADATA ACCESS UNAVAILABLE")
    refusal.add_argument("--expect-unsupported", dest="refusal",
                         action="store_const", const=b"UNSUPPORTED")
    args = parser.parse_args()
    product = str(Path(args.product).resolve(strict=True))
    fixture = str(Path(args.fixture).resolve(strict=True))
    if sys.platform.startswith("linux"):
        root = Path(args.fixture_root).resolve(strict=True)
        checks = exercise_linux(product, fixture, root, args.refusal)
    elif sys.platform == "win32":
        with tempfile.TemporaryDirectory(prefix="hbbridge-update-cli-") as directory:
            target = Path(directory, CONFIG)
            expect(run(product, (MODE, "--config=" + str(target), PROFILE), directory), 1, b"UNSUPPORTED")
            if list(Path(directory).iterdir()):
                raise AssertionError("unsupported command created files")
        print("PASS credential update Windows refusal")
        checks = 1
    else:
        raise SystemExit("The product credential update test requires Linux or Windows")
    print(f"Credential update CLI checks: {checks}; failures: 0")


if __name__ == "__main__":
    main()
