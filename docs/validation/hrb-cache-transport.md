# HRB byte cache over TCP and HTTP

[Português](hrb-cache-transport.pt-BR.md) · [Package 007](package-007.md)

The transport benchmark measured the published `sample` action on the
hbBridge server at commit `d5d2ae9`. Both platforms used Harbour
`r2609292008`, Zig `0.16.0` and the same 12,969-byte HRB as the
[loader benchmark](hrb-loader-benchmark.md). Windows x64 used NTFS. Kali
GNU/Linux x64 under WSL2 used native ext4 and the GCC Harbour build.
The [per-round data](hrb-cache-transport.json) identifies the operating
system builds, Python versions and the shared artifact's SHA-256.

Each of the five paired rounds started a separate server process per mode
with a private loopback INI. Cache budgets were zero and 12,969 bytes.
The 60-second TTL kept the warmed artifact eligible throughout each
timed run. Each transport ran 200 warm-up calls and 1,000 measured calls
per mode and round, with four clients. Cache order and transport order
alternated across rounds.

Each sample opened one connection and included sending, server dispatch,
receiving, decompression and JSON validation. TCP used a gzip-framed
`HBBRIDGE/1` request and response. HTTP sent the same JSON through
`POST /api/v1/rpc` and required a gzip response, including for this small
fixture. The request was encoded before timing. Every call checked the
same response. SQL and the Protheus AppServer were outside this fixture.

## Results

Values are in milliseconds. Each p50 or p95 is the median of five
per-round nearest-rank percentiles. A paired change is the median of
the five within-round differences (cache on minus off). Parentheses
show how many pairs were faster with the cache.

| Environment | Transport | p50 off → on | p95 off → on | Paired p50 change | Paired p95 change |
| --- | --- | ---: | ---: | ---: | ---: |
| Windows | TCP | 4.742 → 2.766 | 25.909 → 24.918 | −2.116 (5/5) | −2.067 (3/5) |
| Windows | HTTP | 4.878 → 3.014 | 25.658 → 25.516 | −2.025 (5/5) | −0.461 (3/5) |
| WSL2 | TCP | 7.195 → 7.353 | 20.013 → 21.952 | −0.238 (3/5) | +4.116 (2/5) |
| WSL2 | HTTP | 10.263 → 10.524 | 20.331 → 22.432 | +0.505 (2/5) | +1.028 (2/5) |

On Windows the p50 improved in every pair for both transports. The p95
improved in three of five pairs for each. On WSL2 no latency improvement
was consistent. The p95 median was higher with the cache in both
transports, with a lower p95 in two of five pairs each. The WSL2 TCP
p50 median was slightly higher, while the median of paired differences
was slightly lower.

The results describe this sample and load. They support evaluating the
cache as an opt-in on Windows. A deployment decision also depends on
the actual addon, workload and filesystem.

## Reproduce

Build the server and example bundle with the managed toolchain and run
the [benchmark client](../../scripts/benchmark-hbbridge-hrb-cache.py) with
Python 3.8 or newer. Use the same bundle copy on each platform. Set
`--workdir` to a directory on the filesystem under test. Run the two series
sequentially when they share a machine.

```powershell
pwsh ./scripts/build-hbbridge.ps1 -OutputDirectory out/cache-benchmark
pwsh ./scripts/build-hbbridge-addons.ps1 -Output out/cache-benchmark/hbbridgeaddons.hrb
python ./scripts/benchmark-hbbridge-hrb-cache.py out/cache-benchmark/hbbridge.exe out/cache-benchmark/hbbridgeaddons.hrb --workdir out/cache-benchmark
```

Under Linux, use the executable name `hbbridge` and invoke `python3`.
Set `HBBRIDGE_HARBOUR_COMPILER=gcc` for the reference WSL2 build.
