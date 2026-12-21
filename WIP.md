# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 009 — Upstream NETIO RPC modules

Validate the source and precompiled module paths used by the pinned
Harbour NETIO utility. Use a loopback fixture with one registered echo
operation and compare its startup and request lifecycle with hbBridge
addon execution.

- [x] E01 — Review source compilation, force-local loading, and lookup of
  `HBNETIOSRV_RPCMAIN` in the pinned utility.
- [x] E02 — Add a reproducible probe for `.hb`, `.prg` and `.hrb`. Verify
  typed echo, the filter entry point, initialization and clean shutdown.
- [x] E03 — Run the probe on Windows and WSL2 and record the compatibility
  findings and the implications for the hbBridge addon contract.

All three module formats passed on Windows and WSL2. The test-linked
host supplied the echo selector and the module filter handled both
calls. See the [probe results](docs/validation/netio-rpc-modules.md).

## Previous packages

- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
