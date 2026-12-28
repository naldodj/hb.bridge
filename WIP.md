# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 014 — Static native linkage

Link the Zig runtime by its exact archive path and verify the resulting
Windows and Linux executables. Record the conditions for dynamic linkage.

- [x] J01 — Select the exact static archive in `hbbridge.hbm` and standalone
  launchers that link the Zig runtime.
- [x] J02 — Validate the linker inputs, executable imports and isolated
  startup on Windows and WSL2.
- [x] J03 — Run the native suites and document when a separately loaded
  native module would be justified.

The x64 product builds using Zig 0.16.0 on Windows and GCC with Zig on
WSL2 used the exact archive paths in the `hbmk2 -trace` linker commands.
`PEReader` found 21 Windows import libraries and `readelf -dW` found seven
Linux dependencies, all platform libraries. Each executable returned
success for `--help` from a directory containing only that executable.

The native suite passed 1,206 checks on Windows and 1,210 on WSL2 with
zero failures, including Health via C/Zig and the versioned numeric ABI.
The standalone JSON benchmark smoke run passed on both systems. The Windows
credential provider probe also passed all 48 checks with synthetic inputs.
[Static linkage](docs/native-abi.md#static-linkage-and-native-modules).

## Previous packages

- [013 — Versioned native ABI](docs/validation/package-013.md)
- [012 — Published HRB lifecycle](docs/validation/package-012.md)
- [011 — Addon directory policy](docs/validation/package-011.md)
- [010 — Published addon metadata](docs/validation/package-010.md)
- [009 — Upstream NETIO RPC modules](docs/validation/package-009.md)
- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
