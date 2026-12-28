# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 013 — Versioned native ABI

Distinguish the build toolchain from the language used to implement native
extensions. Define the first versioned C ABI for the existing numeric codec.

- [x] I01 — Document the C ABI version, pointer and length conventions,
  statuses, alignment, ownership, lifetime and threading.
- [x] I02 — Use v1 in the shared JSON codec and verify the contract from C
  with independent buffers, including concurrent calls and error paths.
- [x] I03 — Run the native suites on Windows and WSL2 and record the results.

The Zig 0.16.0 codec passed all three unit tests on Windows and WSL2. The
native suite passed 1,206 checks on Windows and 1,210 on WSL2, with zero
failures. The C fixture exercised length-bounded reads, exact-fit writes,
binary64 round trips including signed zero and unchanged outputs on errors.
Two Harbour workers ran 1,024 rounds each with independent buffers.
The standalone JSON benchmark smoke run produced byte-identical results
between serializer variants on both platforms.
See the [native ABI contract](docs/native-abi.md).

## Previous packages

- [012 — Published HRB lifecycle](docs/validation/package-012.md)
- [011 — Addon directory policy](docs/validation/package-011.md)
- [010 — Published addon metadata](docs/validation/package-010.md)
- [009 — Upstream NETIO RPC modules](docs/validation/package-009.md)
- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
