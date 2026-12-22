# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 010 — Published addon metadata

Describe the callable contract of a published addon for NETIO and
Protheus clients. Check declared requirements before the HRB loads.

- [x] F01 — Add optional metadata to the inline and external INI and JSON
  catalog formats. Preserve the existing catalog entry contract.
- [x] F02 — Expose metadata in discovery and enforce declared parameter
  type, service dependencies and additional permission at execution.
- [x] F03 — Verify compatibility, error responses and the shared contract
  over NETIO, Protheus TCP and HTTP on Windows and WSL2.

The native suites passed 1,118 checks on Windows and 1,122 on WSL2
with zero failures. The local SQLite fixture checked filtered discovery,
the three enforcement errors and successful execution across the three
transports. See the [addon contract](docs/addon-publication.md#describe-the-addon-contract).

## Previous packages

- [009 — Upstream NETIO RPC modules](docs/validation/package-009.md)
- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
