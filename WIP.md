# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 016 — Native worker ownership

Define how work crosses from a Harbour-managed caller to a native worker
and when the caller may publish the result or release its resources.

- [x] L01 — Document VM entry, ownership of input and output, synchronization
  and cleanup after launch or join failures.
- [x] L02 — Exercise the Health ABI from raw native workers with copied
  binary input and separate results.
- [x] L03 — Run the native suites on Windows and WSL2.

The native suite passed 1,211 checks on Windows and 1,215 on WSL2, with
zero failures. In each run, two Harbour-managed callers passed distinct
65,539-byte inputs containing NUL to raw native workers. The test
verified each private copy, the result collected after join and the
original Harbour strings. The isolated Health adapter fixture passed
all seven checks on each platform.

The package validates the worker boundary with the existing ABI. Service
streams have their own versioned contract on the roadmap.
[Native worker rules](docs/native-abi.md#vm-entry-and-native-workers).

## Previous packages

- [015 — Native byte buffers](docs/validation/package-015.md)
- [014 — Static native linkage](docs/validation/package-014.md)
- [013 — Versioned native ABI](docs/validation/package-013.md)
- [012 — Published HRB lifecycle](docs/validation/package-012.md)
- [011 — Addon directory policy](docs/validation/package-011.md)
- [010 — Published addon metadata](docs/validation/package-010.md)
- [009 — Upstream NETIO RPC modules](docs/validation/package-009.md)
- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
