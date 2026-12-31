# Package 018 validation

[Português](package-018.pt-BR.md) · [Active package](../../WIP.md)

## Package 018 — Stream blocks on the wire

Define a v1 representation for binary blocks with a common shape across
Protheus TCP, HTTP and NETIO.

- [x] N01 — Define the fields, correlation and byte limits.
- [x] N02 — Implement the shared codec and test invalid input.
- [x] N03 — Verify round trips through all three transports in the Windows
  and WSL2 native suites.

The native suites passed 1,339 checks on Windows and 1,343 on Ubuntu WSL2,
with zero failures. Each run included 90 wire codec checks and three
round trips through `Echo` over Protheus TCP framing, HTTP and NETIO. Each
transport preserved 65,539 binary bytes in two ordered data blocks followed
by an empty EOF block.

[Wire block contract](../byte-streams.md#wire-blocks-v1).
