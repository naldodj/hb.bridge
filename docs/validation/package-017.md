# Package 017 validation

[Português](package-017.pt-BR.md) · [Active package](../../WIP.md)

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

[Byte stream contract](../byte-streams.md).
