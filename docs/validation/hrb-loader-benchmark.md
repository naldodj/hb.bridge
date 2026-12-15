# HRB loader benchmark on 2026-12-15

[Português](hrb-loader-benchmark.pt-BR.md) · [Active package](../../WIP.md)

The `sample` action of `hbbridgeaddons.hrb` returned the same two-field
response in every mode. Both platforms used the same 12,969-byte artifact
with SHA-256 `84912DABB659B3FC5F5C1C77759026C8A8B8DBC4300D3C4E54ADBD7A236838A6`,
Harbour `r2609292008` and Zig `0.16.0`. Windows x64 used local NTFS and
QueryPerformanceCounter. Linux x64 used native ext4 in WSL2, GCC and
`CLOCK_MONOTONIC`.

The [runner](../../scripts/benchmark-hbbridge-hrb-loader.ps1) started a fresh
process for each mode in five rounds. Each process issued a first call,
200 warmup calls and 1,000 measured calls. File and memory alternated order
across rounds. The table shows medians of the five per-process statistics
in microseconds. The first call can benefit from the OS file cache. Memory
mode preloads the bytes before the first call. Every mode loads and unloads
its own HRB handle for each invocation.

| Mode | Windows first | Windows p50 | Windows p95 | WSL2 first | WSL2 p50 | WSL2 p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Catalog dispatch | 575.100 | 171.800 | 403.600 | 246.784 | 65.084 | 137.552 |
| File read and execution | 511.300 | 145.200 | 442.100 | 206.119 | 33.725 | 79.812 |
| Execution from preloaded bytes | 165.800 | 36.700 | 55.400 | 118.988 | 25.798 | 48.787 |

| Timed stage | Windows p50 | Windows p95 | WSL2 p50 | WSL2 p95 |
| --- | ---: | ---: | ---: | ---: |
| Artifact access, read and signature | 88.900 | 262.500 | 9.108 | 33.295 |
| HRB load | 17.800 | 53.200 | 17.775 | 37.852 |
| JSON input encoding and addon execution | 11.300 | 26.700 | 8.564 | 20.785 |
| HRB unload | 4.200 | 8.400 | 4.854 | 9.075 |

Stage percentiles come from a separate instrumented mode. Percentiles for
different stages can come from different calls. The median memory-mode
preload took 394.600 µs on Windows and 63.346 µs on WSL2.

The primary run's median paired p50 difference between `file` and `memory`
was 114.700 µs on Windows and 8.904 µs on WSL2. The p50 improved in all five
pairs on each platform. A sequential replay of the two modes with the
compiled probes returned 245.000 µs and 12.204 µs, respectively, and again
improved p50 in every pair. The absolute reduction varied between runs.
Both probes rejected an unknown mode and a missing artifact with exit code 1.

This workload measures a single deterministic action within the process.
Calls are serial and the timings cover artifact access, HRB lifecycle and
JSON. A production cache evaluation still requires concurrency, memory cost
and behavior across artifact replacement. SQL, sockets and the AppServer
would require their own benchmark workloads.
