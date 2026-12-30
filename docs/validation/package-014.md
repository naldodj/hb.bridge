# Package 014 validation

[Português](package-014.pt-BR.md) · [Active package](../../WIP.md)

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
[Static linkage](../native-abi.md#static-linkage-and-native-modules).
