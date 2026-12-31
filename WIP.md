# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 019 — Stream receiver limits and lifecycle

Negotiate byte limits and control block delivery across calls with one
receiver per stream and a trusted local owner identity.

- [x] O01 — Define effective limits per block, Base64 value and stream.
- [x] O02 — Implement ownership, sequence, one in-flight block, close and
  expiration.
- [x] O03 — Verify concurrency, failures and consumption over TCP, HTTP
  and NETIO on Windows and WSL2.

The native suites passed 1,402 checks on Windows and 1,406 on Ubuntu WSL2,
with zero failures. The 60 negotiation and receiver checks include a blocked
sink, a concurrent block refused while busy and acknowledgment suppression
on close and expiry. Protheus TCP framing, HTTP and NETIO each preserved
65,539 bytes and EOF through `Echo` at the 64 KiB limit and after negotiating
32 KiB. The local receiver acknowledged every block in order.

[Receiver contract](docs/byte-streams.md#receiver-lifecycle-v1).

## Previous packages

- [018 — Stream blocks on the wire](docs/validation/package-018.md)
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
