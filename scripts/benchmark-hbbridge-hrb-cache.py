"""Measure published HRB calls over the normal loopback listeners."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
from datetime import datetime, timezone
import gzip
import hashlib
from http.client import HTTPConnection
import json
import math
from pathlib import Path
import platform
import re
import secrets
import shutil
import socket
from statistics import median
import subprocess
from tempfile import TemporaryDirectory
import time

HOST = "127.0.0.1"
TIMEOUT_SECONDS = 5
TTL_MS = 60_000
MAX_RESPONSE_BYTES = 64 * 1024
REQUEST = {"name": "sample", "params": {}}
EXPECTED = {"success": True, "addon_msg": "Executado via HRB Addon no hbBridge!"}


def json_bytes(value):
    return json.dumps(value, separators=(",", ":")).encode("utf-8")


REQUEST_BODY = json_bytes({"service": "ADDON.Execute", "params": REQUEST})
TCP_FRAME = f"HBBRIDGE/1|JSON|{len(REQUEST_BODY)}\n".encode() + REQUEST_BODY
TCP_REQUEST = gzip.compress(TCP_FRAME, mtime=0)


def tcp_call(port):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as connection:
        connection.settimeout(TIMEOUT_SECONDS)
        connection.connect((HOST, port))
        connection.sendall(TCP_REQUEST)
        response = bytearray()
        while chunk := connection.recv(4096):
            response.extend(chunk)
            if len(response) > MAX_RESPONSE_BYTES:
                raise RuntimeError("Unexpected TCP response size.")
    header, end_of_header, body = gzip.decompress(response).partition(b"\n")
    if not end_of_header or header != f"HBBRIDGE/1|JSON|{len(body)}".encode():
        raise RuntimeError("Invalid TCP response frame.")
    return json.loads(body)


def http_call(port, headers, body):
    with closing(HTTPConnection(HOST, port, timeout=TIMEOUT_SECONDS)) as connection:
        connection.request("POST", "/api/v1/rpc", body, headers)
        with connection.getresponse() as response:
            if response.status != 200 or response.getheader("Content-Encoding") != "gzip":
                raise RuntimeError(f"Expected HTTP 200 with gzip, got {response.status}.")
            payload = response.read(MAX_RESPONSE_BYTES + 1)
    if len(payload) > MAX_RESPONSE_BYTES:
        raise RuntimeError("Unexpected HTTP response size.")
    return json.loads(gzip.decompress(payload))


def allocate_ports():
    with socket.socket() as tcp, socket.socket() as http, socket.socket() as netio:
        for listener in (tcp, http, netio):
            listener.bind((HOST, 0))
        return tuple(listener.getsockname()[1] for listener in (tcp, http, netio))


def wait_for_http(process, port, headers):
    deadline = time.monotonic() + 15
    request = json_bytes({"service": "Echo", "params": None})
    while time.monotonic() < deadline and process.poll() is None:
        try:
            result = http_call(port, headers, request)
        except ConnectionRefusedError:
            time.sleep(0.05)
            continue
        if result != {"success": True, "service": "Echo", "params": None}:
            raise RuntimeError("Unexpected readiness response.")
        return
    raise RuntimeError("The isolated hbBridge did not start.")


@contextmanager
def start_server(executable, root, budget, workers):
    tcp_port, http_port, netio_port = allocate_ports()
    token = secrets.token_hex(16)
    ini = root / "fixture.ini"
    ini.write_text(f"""[General]
AddonRoot=addons
AddonModuleMode=catalog
AddonCacheMaxBytes={budget}
AddonCacheTTLms={TTL_MS}
MaxWorkers={max(8, workers * 2)}

[Addon/sample]
Module=hbbridgeaddons.hrb
Contract=bundle-action-v1
Action=sample

[Protheus]
Host={HOST}
Port={tcp_port}

[NETIO]
Host={HOST}
Port={netio_port}
Root=data

[HTTP]
Enabled=true
Host={HOST}
Port={http_port}
Password={token}
Compression=auto
CompressionMinBytes=0
""", encoding="utf-8")
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
        "Accept-Encoding": "gzip, identity;q=0",
        "Connection": "close",
    }
    args = [str(executable), f"-config={ini}"]
    no_window = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    config_info = subprocess.run(
        [*args, "--config-info"], cwd=root, capture_output=True, timeout=10,
        check=True, creationflags=no_window,
    )
    # Read the config-info line before the terminal driver's exit output.
    config_stdout = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", config_info.stdout)
    settings = json.loads(config_stdout.splitlines()[0])
    if settings["addonCacheMaxBytes"] != budget or settings["addonCacheTTLms"] != TTL_MS:
        raise RuntimeError("The server did not accept the selected cache mode.")

    with (root / "server.log").open("w+", encoding="utf-8", errors="replace") as log:
        process = subprocess.Popen(
            args, cwd=root, stdin=subprocess.DEVNULL, stdout=log,
            stderr=subprocess.STDOUT, creationflags=no_window,
        )
        try:
            wait_for_http(process, http_port, headers)
            yield {
                "tcp": lambda: tcp_call(tcp_port),
                "http": lambda: http_call(http_port, headers, REQUEST_BODY),
            }
        except Exception as error:
            log.seek(0)
            diagnostic = log.read(8192).replace(token, "[fixture token]")
            raise RuntimeError(f"{error}\nBenchmark server output:\n{diagnostic}") from None
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


def measure(invoke, executor, total, workers):
    def worker(count):
        durations = []
        for _ in range(count):
            started = time.perf_counter_ns()
            result = invoke()
            if result != EXPECTED or result["success"] is not True:
                raise RuntimeError("The sample addon returned an unexpected result.")
            durations.append((time.perf_counter_ns() - started) / 1000)
        return durations

    counts = [total // workers + int(index < total % workers) for index in range(workers)]
    return sorted(duration for batch in executor.map(worker, counts) for duration in batch)


def percentile(samples, fraction):
    return samples[math.ceil(len(samples) * fraction) - 1]


def run_trial(executable, bundle, workdir, budget, routes, workers, warmup, calls):
    with TemporaryDirectory(prefix="hbbridge-transport-", dir=workdir) as directory:
        root = Path(directory)
        (root / "addons").mkdir()
        shutil.copyfile(bundle, root / "addons/hbbridgeaddons.hrb")
        with start_server(executable, root, budget, workers) as invoke:
            with ThreadPoolExecutor(max_workers=workers) as executor:
                started = time.monotonic()
                result = {}
                for route in routes:
                    measure(invoke[route], executor, warmup, workers)
                    samples = measure(invoke[route], executor, calls, workers)
                    result[route] = {
                        "p50Us": round(percentile(samples, 0.50), 3),
                        "p95Us": round(percentile(samples, 0.95), 3),
                    }
                if budget and (time.monotonic() - started) * 1000 >= TTL_MS:
                    raise RuntimeError("The trial ran long enough for the cache to expire.")
                return result


def summarize(rounds):
    summary = {}
    for route in ("tcp", "http"):
        summary[route] = {}
        for percentile_name in ("p50Us", "p95Us"):
            off = [trial["off"][route][percentile_name] for trial in rounds]
            on = [trial["on"][route][percentile_name] for trial in rounds]
            differences = [enabled - disabled for enabled, disabled in zip(on, off)]
            summary[route][percentile_name] = {
                "off": round(median(off), 3),
                "on": round(median(on), 3),
                "pairedDelta": round(median(differences), 3),
                "fasterRounds": sum(difference < 0 for difference in differences),
            }
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("server", type=Path)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--workdir", type=Path, default=Path.cwd())
    parser.add_argument("--rounds", type=int, default=5)
    parser.add_argument("--warmup", type=int, default=200)
    parser.add_argument("--calls", type=int, default=1000)
    parser.add_argument("--workers", type=int, default=4)
    args = parser.parse_args()
    if not 1 <= args.rounds <= 20 or not 1 <= args.workers <= 16:
        parser.error("Use 1–20 rounds and 1–16 workers.")
    if not args.workers <= args.warmup <= 10_000 or not args.workers <= args.calls <= 10_000:
        parser.error("Warm-up and measured calls must be between the worker count and 10000.")
    bundle = args.bundle.resolve(strict=True)
    server = args.server.resolve(strict=True)
    workdir = args.workdir.resolve(strict=True)
    artifact = bundle.read_bytes()
    if not artifact:
        parser.error("The HRB bundle is empty.")

    rounds = []
    for index in range(args.rounds):
        mode_order = ("off", "on") if index % 2 == 0 else ("on", "off")
        route_order = ("tcp", "http") if index % 2 == 0 else ("http", "tcp")
        trial = {"round": index + 1, "modeOrder": mode_order, "routeOrder": route_order}
        for mode in mode_order:
            trial[mode] = run_trial(
                server, bundle, workdir, len(artifact) if mode == "on" else 0,
                route_order, args.workers, args.warmup, args.calls,
            )
        rounds.append(trial)

    print(json.dumps({
        "dateUtc": datetime.now(timezone.utc).date().isoformat(),
        "platform": platform.platform(),
        "python": platform.python_version(),
        "artifactBytes": len(artifact),
        "artifactSha256": hashlib.sha256(artifact).hexdigest(),
        "cacheTTLms": TTL_MS,
        "warmupPerTrialRoute": args.warmup,
        "callsPerTrialRoute": args.calls,
        "workers": args.workers,
        "rounds": rounds,
        "summary": summarize(rounds),
    }, indent=2))


if __name__ == "__main__":
    main()
