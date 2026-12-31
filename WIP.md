# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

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

[Wire block contract](docs/byte-streams.md#wire-blocks-v1).

## Previous packages

- [017 — Versioned byte streams](docs/validation/package-017.md)
- [016 — Native worker ownership](docs/validation/package-016.md)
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
