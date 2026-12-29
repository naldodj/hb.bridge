#!/usr/bin/env python3
"""Exercise initial enrollment with one disposable key and SQL profile."""

import argparse
import os
from pathlib import Path
import re
import runpy
import subprocess
import tempfile


CONFIG = "credential-create-cli.ini"
KEY = "credential-create clé.key"
LOCK = CONFIG + ".hbbridge.lock"
PASSWORD = "  synthetic-é-new-password  ".encode("utf-8")
OLD_PASSWORD = b"synthetic-old-password"
PROFILE = "--profile=MSSQL/Example"
ARGS = ("--credential-create", PROFILE, "--credential=example-reader",
        "--key-id=primary", "--user=synthetic.reader")
DISPLAY_CONTROLS = re.compile(rb"\x1b(?:\[[0-?]*[ -/]*[@-~]|\([0-9A-Za-z])")
SECTION = (rb"\[Credential/example-reader\]\nUser=synthetic\.reader\n"
           rb"KeyId=primary\nPassword=enc:v1:[A-Za-z0-9+/]+={0,2}\n")


def run(executable, args, directory, data=b""):
    result = subprocess.run([executable, *args], cwd=directory, input=data,
                            capture_output=True, timeout=15, check=False)
    stdout = DISPLAY_CONTROLS.sub(b"", result.stdout).replace(b"\r\n", b"\n")
    stderr = DISPLAY_CONTROLS.sub(b"", result.stderr).replace(b"\r\n", b"\n")
    for secret in (PASSWORD.strip(), OLD_PASSWORD, b"synthetic-argv-value"):
        if secret in stdout or secret in stderr:
            raise AssertionError("synthetic password appeared in command output")
    return result.returncode, stdout, stderr


def expect_refusal(result, message=b"FAIL"):
    code, stdout, stderr = result
    if code != 1 or stdout or stderr.strip() != b"Credential creation: " + message:
        raise AssertionError(f"unexpected credential creation refusal (exit {code})")


def expect_section(result):
    code, stdout, stderr = result
    if code != 0 or stderr or not re.fullmatch(SECTION, stdout):
        raise AssertionError(f"credential stdout was not a complete INI section (exit {code})")
    return stdout


def expect_fixture(fixture, directory, action):
    code, stdout, stderr = run(fixture, ("--credential-create-fixture=" + action,), directory)
    if action == "setup-windows" and code == 9 and not stderr and \
            stdout.strip() == b"CREDENTIAL_CREATE_FIXTURE_AUDIT_UNAVAILABLE":
        return False
    expected = ("CREDENTIAL_CREATE_FIXTURE_" + action.upper() + "_OK").encode("ascii")
    if code != 0 or stderr or stdout.strip() != expected:
        raise AssertionError(f"credential fixture {action} failed (exit {code})")
    return True


def verify_envelope(fixture, product, directory):
    expect_fixture(fixture, directory, "verify")
    code, stdout, stderr = run(product, ("--config-info", "-config=" + str(directory / CONFIG)), directory)
    if code != 0 or stderr or b"enc:v1:" in stdout:
        raise AssertionError("product did not accept the protected INI or exposed an envelope")


def exercise_sealing(product, fixture, directory):
    expect_fixture(fixture, directory, "setup")
    ini = directory / CONFIG
    key = directory / KEY
    original = ini.read_bytes()
    key_bytes = key.read_bytes()
    key_args = (*ARGS, "--key=" + str(key), "--password-stdin")
    config_args = (*ARGS, "--config=" + str(ini), "--password-stdin")

    code, overview, stderr = run(product, ("--help",), directory)
    if code != 0 or stderr or b"--credential-create --profile=" not in overview:
        raise AssertionError("credential creation is missing from CLI help")
    for invalid in (key_args[:-2], key_args[:-3] + key_args[-2:],
                    (*key_args, PROFILE), (*key_args, "--password=synthetic-argv-value"),
                    (*key_args, "--config=" + str(ini)), (*key_args, "--write"),
                    (*key_args, "--help")):
        expect_refusal(run(product, invalid, directory, PASSWORD + b"\n"))
    for invalid in ("--credential=example-reader]", "--user=other\nDriver=MSSQL", "--key-id="):
        option = invalid.split("=", 1)[0] + "="
        invalid_args = tuple(invalid if arg.startswith(option) else arg for arg in key_args)
        expect_refusal(run(product, invalid_args, directory, PASSWORD + b"\n"))
    for invalid in (b"", b"\xff\n", b"\x00\n", PASSWORD + b"\nextra\n", b"x" * 4097 + b"\n"):
        expect_refusal(run(product, key_args, directory, invalid))
    expect_refusal(run(product, key_args[:-1], directory, PASSWORD + b"\n"))
    print("PASS credential creation rejects invalid options and secret input")

    missing = (*ARGS, "--key=" + str(directory / "missing.key"), "--password-stdin")
    expect_refusal(run(product, missing, directory, PASSWORD + b"\n"), b"KEY_UNAVAILABLE")

    unsafe = directory / "unsafe.key"
    unsafe.write_bytes(key_bytes)
    if os.name == "nt":
        subprocess.run(["icacls", str(unsafe), "/grant", "*S-1-1-0:(R)"],
                       capture_output=True, check=True, timeout=15)
    else:
        unsafe.chmod(0o644)
    unsafe_args = (*ARGS, "--key=" + str(unsafe), "--password-stdin")
    expect_refusal(run(product, unsafe_args, directory, PASSWORD + b"\n"), b"KEY_PERMISSIONS_UNSAFE")
    unsafe.unlink()
    print("PASS credential creation reports missing and unsafe key files")

    block = expect_section(run(product, key_args, directory, PASSWORD + b"\r\n"))
    configured_block = expect_section(run(product, config_args, directory, PASSWORD + b"\n"))
    if block == configured_block:
        raise AssertionError("separate invocations produced the same envelope")
    if ini.read_bytes() != original or key.read_bytes() != key_bytes or (directory / LOCK).exists():
        raise AssertionError("printing the envelope changed the INI, key or sidecar")
    expect_section(run(product, key_args, directory, PASSWORD))
    print("PASS credential creation prints only the generated block and leaves the INI intact")

    if os.name != "nt":
        run_terminal = runpy.run_path(str(Path(__file__).with_name(
            "hbbridge.credential.terminal.pty.py")))["run_terminal"]
        prompt = b"Confirm password: "
        code, output = run_terminal(product, PASSWORD + b"\n", args=key_args[:-1], cwd=directory,
                                    confirmation=PASSWORD + b"\n")
        if code != 0 or prompt not in output or b"enc:v1:" not in output or PASSWORD.strip() in output:
            raise AssertionError("interactive enrollment failed or echoed the synthetic password")
        wrong = b"synthetic-mismatched-confirmation"
        code, output = run_terminal(product, PASSWORD + b"\n", args=key_args[:-1], cwd=directory,
                                    confirmation=wrong + b"\n")
        if (code != 1 or prompt not in output or b"enc:v1:" in output or
                PASSWORD.strip() in output or wrong in output):
            raise AssertionError("interactive enrollment did not reject mismatched confirmation safely")
        print("PASS interactive confirmation is required and both prompts disable echo")

    profile_reference = b"Credential=example-reader\r\n"
    inline = b"Username=synthetic.reader\r\nPassword=" + OLD_PASSWORD + b"\r\n"
    if original.count(inline) != 1:
        raise AssertionError("synthetic INI is missing the inline credentials")
    ini.write_bytes(original.replace(inline, profile_reference) + b"\r\n" +
                    configured_block.replace(b"\n", b"\r\n"))
    verify_envelope(fixture, product, directory)
    print("PASS printed envelope opens using its exact context and rejects each changed field")


def exercise_write(product, fixture, directory, require_audit):
    ini = directory / CONFIG
    key = directory / KEY
    if os.name == "nt" and not expect_fixture(fixture, directory, "setup-windows"):
        if require_audit:
            raise AssertionError("Windows publication fixture requires SeSecurityPrivilege")
        expect_fixture(fixture, directory, "setup")
        original = ini.read_bytes()
        args = (*ARGS, "--config=" + str(ini), "--password-stdin", "--write")
        expect_refusal(run(product, args, directory, PASSWORD + b"\n"), b"METADATA ACCESS UNAVAILABLE")
        if ini.read_bytes() != original or {entry.name for entry in directory.iterdir()} != {CONFIG, KEY}:
            raise AssertionError("missing audit privilege changed the INI or created artifacts")
        print("PASS Windows enrollment refuses to modify the INI without audit privilege")
        return
    if os.name != "nt":
        expect_fixture(fixture, directory, "setup")

    original = ini.read_bytes()
    key_bytes = key.read_bytes()
    args = (*ARGS, "--config=" + str(ini), "--password-stdin", "--write")
    wrong_login = tuple("--user=other" if arg.startswith("--user=") else arg for arg in args)
    expect_refusal(run(product, wrong_login, directory, PASSWORD + b"\n"))
    if ini.read_bytes() != original:
        raise AssertionError("rejected login changed the INI")
    if os.name == "nt":
        stage = directory / (CONFIG + ".stage")
        sentinel = b"existing synthetic stage"
        with stage.open("xb") as existing:
            existing.write(sentinel)
        expect_refusal(run(product, args, directory, PASSWORD + b"\n"),
                       b"FAIL [stage=replace.createStage code=80]")
        if ini.read_bytes() != original or stage.read_bytes() != sentinel:
            raise AssertionError("stage collision changed the INI or the existing stage")
        stage.unlink()
    code, stdout, stderr = run(product, args, directory, PASSWORD + b"\n")
    if code != 0 or stderr or stdout.strip() != b"Credential creation: PASS":
        raise AssertionError(f"credential enrollment did not publish the INI (exit {code})")
    published = ini.read_bytes()
    untouched = original.replace(b"Username=synthetic.reader\r\n", b"").replace(
        b"Password=" + OLD_PASSWORD + b"\r\n", b"")
    if (b"Credential=example-reader\r\n" not in published or OLD_PASSWORD in published or
            PASSWORD.strip() in published or key.read_bytes() != key_bytes or
            published.split(b"[Credential/example-reader]", 1)[0].replace(
                b"Credential=example-reader\r\n", b"", 1).rstrip(b"\r\n") != untouched.rstrip(b"\r\n")):
        raise AssertionError("publication changed unrelated INI bytes or kept an inline password")
    verify_envelope(fixture, product, directory)
    expect_refusal(run(product, args, directory, PASSWORD + b"\n"))
    if ini.read_bytes() != published or {entry.name for entry in directory.iterdir()} - {CONFIG, KEY, LOCK}:
        raise AssertionError("repeated enrollment modified the INI or left a staging file")
    print("PASS first enrollment publishes the whole INI and refuses to overwrite it")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("product", type=lambda value: str(Path(value).resolve()))
    parser.add_argument("fixture", type=lambda value: str(Path(value).resolve()))
    parser.add_argument("--require-windows-audit", action="store_true")
    options = parser.parse_args()
    fixture_root = "/var/tmp" if os.name != "nt" else None
    with tempfile.TemporaryDirectory(prefix="hbbridge-create-cli-", dir=fixture_root) as root:
        sealed = Path(root, "sealed")
        sealed.mkdir(mode=0o700)
        exercise_sealing(options.product, options.fixture, sealed)
        published = Path(root, "published")
        published.mkdir(mode=0o700)
        exercise_write(options.product, options.fixture, published, options.require_windows_audit)
    checks = 5 if os.name == "nt" else 6
    print(f"Credential creation CLI checks: {checks}; failures: 0")


if __name__ == "__main__":
    main()
