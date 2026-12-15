# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 006: HRB loader benchmark

Measure the cost of loading the published example bundle on Windows and
Linux under WSL2. Run in an isolated Harbour process with a deterministic
addon and no SQL or network activity.

- [x] B01: Add a reproducible benchmark for the full catalog path, direct
  file reading followed by execution, and execution from identical bytes
  read before timing. Verify that the modes return the same addon response.
- [x] B02: Measure the first call in each process and steady-state p50 and
  p95. Separately measure artifact access and reading, VM loading, JSON
  execution and unloading. Each invocation owns its HRB handle.
- [x] B03: Run on Windows and native Linux storage under WSL2 and document
  the test environments, measurements and limits.
  The p50 with preloaded bytes fell in every paired round on both platforms.
  See the [benchmark results](docs/validation/hrb-loader-benchmark.md).

The file versus memory comparison isolates the cost of retrieving the HRB
for this artifact and workload. The full catalog mode provides an
end-to-end reference within the process. The first call in a new process
can still benefit from the operating system's file cache. Concurrency,
production caching, catalog reload and native DLL/SO loading are separate
roadmap items. See the [addon publication guide](docs/addon-publication.md).

## Previous package

Package 005 delivered the addon catalog and acceptance of named turnover
examples in FWWebEx over TCP and HTTP. See the [package history](docs/validation/package-005.md).
