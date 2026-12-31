# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 017 — Versioned byte streams

Consume binary Harbour buffers and open files in blocks with a sequence,
byte count and an explicit final event.

- [x] M01 — Define the v1 contract, buffer ownership and behavior on EOF,
  consumer refusal and read failure.
- [x] M02 — Implement synchronous consumption in Harbour for binary strings
  and open VF files, with one block pending at a time.
- [x] M03 — Test the native adapter, limits and failures on Windows and WSL2.

The contract serves calls within the Harbour process. The roadmap covers
remote access, negotiation and ownership between calls.

The native suites passed 1,246 checks on Windows and 1,250 on Ubuntu WSL2,
with zero failures. Each run included 35 stream checks covering binary data,
limits, short reads, EOF, refusals and VF handle ownership. The isolated
Health adapter passed nine checks per platform, including delivery of
65,539 bytes in two data blocks followed by the empty final frame.

[Byte stream contract](docs/byte-streams.md).

## Previous packages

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
