# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 015 — Native byte buffers

Migrate the native Health bridge to an explicit byte range in both
directions and verify its behavior through the Harbour adapter.

- [x] K01 — Version the C/Zig entry point with pointer and byte length,
  fixed-width status and an immutable borrowed result.
- [x] K02 — Keep the Harbour entry point binary-safe and reject lengths
  outside the VM range before copying a result.
- [x] K03 — Verify ABI and adapter boundaries and run the native suites
  on Windows and WSL2.

The native suite passed 1,209 checks on Windows and 1,213 on WSL2, with
zero failures. A separate adapter fixture passed seven checks on each
platform, including embedded NUL, a 65,539-byte response, an empty result
and rejection above the VM length limit before copying. The native suite
also verified invalid C ABI arguments, the borrowed result and the exact
Health JSON through the Harbour entry point.

Acceptance covers the native bridge and the existing Health call.
Service streams and file-backed buffers have their own roadmap items.
[Native ABI](docs/native-abi.md#health-byte-buffers).

## Previous packages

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
