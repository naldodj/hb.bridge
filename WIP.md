# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 007 — Optional HRB byte cache

Validate a bounded in-memory cache for published HRBs. The server retains
artifact bytes and still loads a separate HRB handle per call.

- [x] C01 — Add opt-in cache settings and integrate the cache with the shared
  service registry. See the [addon publication guide](docs/addon-publication.md).
- [x] C02 — Verify the default, cache budget, expiry, artifact replacement
  and concurrency on Windows and Linux under WSL2.
  Native suites passed 1,039 checks on Windows and 1,043 on WSL2.
  A second call used the replacement after expiry while the first
  completed on the original HRB.
- [x] C03 — Compare TCP and HTTP p50/p95 with the cache enabled and disabled
  in five paired rounds on each platform. The Windows p50 fell in every
  pair for both transports. WSL2 did not show a consistent gain and the
  median p95 rose on both transports.
  See the [transport results and reproduction steps](docs/validation/hrb-cache-transport.md).

## Previous packages

- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
