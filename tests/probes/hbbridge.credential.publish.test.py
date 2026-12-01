#!/usr/bin/env python3
"""Exercise the Linux publisher with disposable, synthetic files only."""
import fcntl
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time


def main():
    if len(sys.argv) != 3 or not sys.platform.startswith("linux"):
        raise SystemExit("Usage: publish.test.py <probe executable> <private existing directory>")
    executable = str(Path(sys.argv[1]).resolve(strict=True))
    root = Path(sys.argv[2]).resolve(strict=True)
    checks = 0
    with tempfile.TemporaryDirectory(prefix="hbbridge-publish-test-", dir=root) as name:
        work = Path(name)
        expected = work / "expected"
        replacement = work / "replacement"
        target = work / "configuration.ini"
        lock = work / "configuration.ini.hbbridge.lock"
        old = b"[fixture]\nvalue=old\n"
        new = b"[fixture]\nvalue=new\n"
        expected.write_bytes(old)
        replacement.write_bytes(new)

        def run(path=target, extra=None):
            env = os.environ.copy()
            if extra:
                env.update(extra)
            result = subprocess.run([executable, str(path), str(expected), str(replacement)],
                                    stdin=subprocess.DEVNULL, check=True, capture_output=True,
                                    text=True, env=env, timeout=20)
            line = result.stdout.strip()
            if not line.startswith("PUBLISH_STATUS="):
                raise AssertionError("Unexpected probe result")
            return int(line.split("=", 1)[1])

        def check(condition, label):
            nonlocal checks
            checks += 1
            if not condition:
                raise AssertionError(label)
            print("PASS " + label)

        def snapshot(path, status, size=-1):
            result = subprocess.run([executable, "--snapshot", str(path)], stdin=subprocess.DEVNULL,
                                    check=True, capture_output=True, text=True, timeout=5)
            return result.stdout.strip() == f"SNAPSHOT_STATUS={status};BYTES={size}"

        def no_stages():
            return not list(work.glob(".hbbridge-stage-*"))

        def start_paused(read_snapshot=False):
            env = os.environ.copy()
            if read_snapshot:
                env["HBBRIDGE_TEST_SNAPSHOT_PAUSE_BEFORE_RECHECK"] = "1"
                args = [executable, "--snapshot", str(target)]
            else:
                env["HBBRIDGE_TEST_PUBLISH_PAUSE_BEFORE_RECHECK"] = "1"
                args = [executable, str(target), str(expected), str(replacement)]
            process = subprocess.Popen(args, stdin=subprocess.DEVNULL,
                                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env)
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    raise AssertionError("Publisher exited before the staged-file check")
                state = Path(f"/proc/{process.pid}/status").read_text()
                if "State:\tT" in state:
                    return process
                time.sleep(0.02)
            process.kill()
            process.communicate(timeout=5)
            raise AssertionError("Publisher did not reach the staged-file check")

        target.write_bytes(old)
        target.chmod(0o640)
        check(snapshot(target, 0, len(old)) and not lock.exists() and no_stages(),
              "snapshot reads without a lock or stage")
        check(snapshot(target.name, 1), "snapshot rejects relative paths")
        boundary = work / "boundary.ini"
        boundary.touch()
        check(snapshot(boundary, 1), "empty snapshot rejected")
        with boundary.open("wb") as stream:
            stream.truncate(1024 * 1024)
        check(snapshot(boundary, 0, 1024 * 1024), "maximum binary snapshot accepted")
        with boundary.open("ab") as stream:
            stream.write(b"x")
        check(snapshot(boundary, 1), "oversize snapshot refused")
        fifo = work / "fifo"
        os.mkfifo(fifo)
        check(snapshot(fifo, 3), "snapshot rejects FIFO without waiting for a writer")
        paused = start_paused(read_snapshot=True)
        try:
            os.replace(boundary, target)
            os.kill(paused.pid, signal.SIGCONT)
            out, _ = paused.communicate(timeout=10)
            check(paused.returncode == 0 and out.strip() == "SNAPSHOT_STATUS=4;BYTES=-1" and
                  not lock.exists(), "replaced snapshot returns no bytes")
        finally:
            if paused.poll() is None:
                paused.kill()
                paused.communicate(timeout=5)
        target.write_bytes(old)
        target.chmod(0o640)
        boundary.write_bytes(old)
        maximum = b"x" * (1024 * 1024)
        replacement.write_bytes(maximum + b"x")
        check(run(boundary) == 1 and boundary.read_bytes() == old and
              not (work / "boundary.ini.hbbridge.lock").exists(),
              "oversize replacement rejected before locking")
        replacement.write_bytes(maximum)
        check(run(boundary) == 0 and boundary.read_bytes() == maximum and
              snapshot(boundary, 0, len(maximum)), "maximum replacement remains readable")
        replacement.write_bytes(new)
        if shutil.which("chattr"):
            flags = subprocess.run(["chattr", "+d", str(target)], capture_output=True)
            if flags.returncode == 0:
                check(snapshot(target, 3) and not lock.exists(), "snapshot refuses nodump inode flag")
                before = target.stat()
                check(run() == 3 and target.stat().st_ino == before.st_ino and target.read_bytes() == old,
                      "publication retains the nodump inode")
                subprocess.run(["chattr", "-d", str(target)], check=True)
            else:
                print("SKIP filesystem does not accept nodump")
        else:
            print("SKIP chattr unavailable")
        before = target.stat()
        with target.open("rb") as reader:
            check(run() == 0, "publish")
            check(reader.read() == old and target.read_bytes() == new, "reader snapshot")
        after = target.stat()
        check((before.st_uid, before.st_gid, before.st_mode & 0o7777) ==
              (after.st_uid, after.st_gid, after.st_mode & 0o7777), "owner and mode")
        check(lock.is_file() and no_stages(), "stable lock and stage cleanup")

        target.write_bytes(b"[fixture]\nvalue=ext\n")
        check(run() == 4 and target.read_bytes() != new and no_stages(), "stale snapshot")
        target.write_bytes(old)
        no_status = subprocess.run(
            [executable, str(target), str(expected), str(replacement), "--without-status"],
            stdin=subprocess.DEVNULL, check=True, capture_output=True, text=True, timeout=5,
        )
        check(no_status.stdout.strip() == "PUBLISH_NO_STATUS=REFUSED" and
              target.read_bytes() == old and no_stages(), "publication requires status output")
        with lock.open("rb+") as held:
            fcntl.flock(held, fcntl.LOCK_EX | fcntl.LOCK_NB)
            check(run() == 5 and target.read_bytes() == old, "cooperative lock")

        check(run(extra={"HBBRIDGE_TEST_PUBLISH_BEFORE_RENAME": "1"}) == 6 and
              target.read_bytes() == old and no_stages(), "failure before rename")
        check(run(extra={"HBBRIDGE_TEST_PUBLISH_DIRSYNC_FAIL": "1"}) == 8 and
              target.read_bytes() == new and no_stages(), "published but not durable")
        target.write_bytes(old)

        paused = start_paused()
        try:
            target.write_bytes(b"[fixture]\nvalue=ext\n")
            os.kill(paused.pid, signal.SIGCONT)
            out, _ = paused.communicate(timeout=10)
            check(paused.returncode == 0 and out.strip() == "PUBLISH_STATUS=4" and
                  target.read_bytes() != new and no_stages(), "change after staging is rejected")
        finally:
            if paused.poll() is None:
                paused.kill()
                paused.communicate(timeout=5)
        target.write_bytes(old)

        paused = start_paused()
        retired_lock = work / "retired-lock"
        try:
            lock.rename(retired_lock)
            lock.touch(mode=0o600, exist_ok=False)
            os.kill(paused.pid, signal.SIGCONT)
            out, _ = paused.communicate(timeout=10)
            check(paused.returncode == 0 and out.strip() == "PUBLISH_STATUS=4" and
                  target.read_bytes() == old and lock.is_file() and no_stages(),
                  "replaced lock refuses publication")
        finally:
            if paused.poll() is None:
                paused.kill()
                paused.communicate(timeout=5)
        retired_lock.unlink()

        paused = start_paused()
        try:
            paused.kill()
            paused.communicate(timeout=10)
            stages = list(work.glob(".hbbridge-stage-*"))
            check(target.read_bytes() == old and len(stages) == 1 and
                  (stages[0].stat().st_mode & 0o7777) == (target.stat().st_mode & 0o7777),
                  "interrupted staging leaves original and restricted orphan")
            stages[0].unlink()
        finally:
            if paused.poll() is None:
                paused.kill()
                paused.communicate(timeout=5)

        linked = work / "hardlink"
        os.link(target, linked)
        check(snapshot(target, 3), "snapshot rejects a hard-linked file")
        check(run() == 3 and target.read_bytes() == old, "hard link rejected")
        linked.unlink()
        target.unlink()
        target.symlink_to(expected)
        check(snapshot(target, 3), "snapshot rejects a symbolic file")
        check(run() == 3 and target.is_symlink() and expected.read_bytes() == old, "symbolic link rejected")
        target.unlink()
        target.write_bytes(old)
        target.chmod(0o660)
        check(snapshot(target, 3), "snapshot rejects a writable file")
        check(run() == 3 and target.read_bytes() == old, "writable target rejected")
        target.chmod(0o640)
        try:
            os.setxattr(target, "user.hbbridge.test", b"synthetic")
        except OSError:
            print("SKIP extended attributes unsupported")
        else:
            check(snapshot(target, 3), "snapshot rejects visible extended attributes")
            check(run() == 3 and target.read_bytes() == old, "extended attributes rejected")
            os.removexattr(target, "user.hbbridge.test")

        bad_dir = work / "untrusted"
        bad_dir.mkdir(mode=0o770)
        bad_dir.chmod(0o770)
        bad_target = bad_dir / "configuration.ini"
        bad_target.write_bytes(old)
        check(run(bad_target) == 3 and bad_target.read_bytes() == old, "writable directory rejected")

        nested = bad_dir / "private"
        nested.mkdir(mode=0o700)
        nested_target = nested / target.name
        nested_lock = nested / lock.name
        nested_target.write_bytes(old)
        check(run(nested_target) == 3 and nested_target.read_bytes() == old and
              not nested_lock.exists(), "writable ancestor rejected before locking")
        bad_dir.chmod(0o1777)
        check(run(bad_target) == 3 and bad_target.read_bytes() == old,
              "sticky writable publication directory rejected")
        check(run(nested_target) == 0 and nested_target.read_bytes() == new,
              "private directory within a trusted sticky ancestor")

        linked_dir = work / "linked-directory"
        linked_dir.symlink_to(bad_dir, target_is_directory=True)
        check(snapshot(linked_dir / nested.name / target.name, 3), "snapshot rejects a symbolic ancestor")
        nested_target.write_bytes(old)
        nested_lock.unlink()
        check(run(linked_dir / nested.name / target.name) == 3 and
              nested_target.read_bytes() == old and not nested_lock.exists(),
              "symbolic ancestor rejected before locking")
        check(run(nested / ".." / nested.name / target.name) == 3 and
              nested_target.read_bytes() == old and not nested_lock.exists(),
              "parent traversal rejected before locking")
        bad_dir.chmod(0o111)
        check(run(nested_target) == 0 and nested_target.read_bytes() == new,
              "trusted search-only ancestor permits publication")
        bad_dir.chmod(0o755)

        if os.geteuid() == 0:
            import pwd
            nested_target.write_bytes(old)
            nested_lock.unlink()
            os.chown(bad_dir, pwd.getpwnam("nobody").pw_uid, -1)
            check(run(nested_target) == 3 and nested_target.read_bytes() == old and
                  not nested_lock.exists(), "foreign-owned ancestor rejected before locking")

        lock.unlink()
        lock.symlink_to(expected)
        check(run() == 3 and expected.read_bytes() == old and target.read_bytes() == old,
              "symbolic lock rejected")
        lock.unlink()

        unicode_target = work / "configuração.ini"
        unicode_target.write_bytes(old)
        check(run(unicode_target) == 0 and unicode_target.read_bytes() == new, "UTF-8 file name")

        target.write_bytes(old)
        processes = [subprocess.Popen([executable, str(target), str(expected), str(replacement)],
                                      stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                      stderr=subprocess.PIPE, text=True)
                     for _ in range(2)]
        outcomes = []
        for process in processes:
            out, err = process.communicate(timeout=20)
            if process.returncode or not out.strip().startswith("PUBLISH_STATUS="):
                raise AssertionError("Concurrent probe failed: " + err)
            outcomes.append(int(out.strip().split("=", 1)[1]))
        check(outcomes.count(0) == 1 and set(outcomes) <= {0, 4, 5} and
              target.read_bytes() == new and no_stages(), "concurrent cooperative publishers")
        print("Credential publication synthetic checks:", checks, "; failures: 0")


if __name__ == "__main__":
    main()
