# Package 013 — Versioned native ABI

[Português](package-013.pt-BR.md) · [Active package](../../WIP.md)

The binary64 codec adopted versioned C symbols and caller-owned buffers.
The C fixture verified explicit lengths, exact-fit output, preservation on
error and concurrent calls with independent storage. See the
[ABI contract](../native-abi.md).

The Zig codec passed three tests on each platform. The native suite passed
1,206 checks on Windows and 1,210 on WSL2, with zero failures. The standalone
JSON benchmark smoke run returned byte-identical results between variants.

The changes were integrated in [PR #11](https://github.com/naldodj/hb.bridge/pull/11).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/4124f9b2ad571108c0bd4fe23a853743cfa6821c/WIP.md)
records I01–I03.
