# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 011 — Addon directory policy

Allow operators to constrain published HRBs to named directories under
`AddonRoot`. Use the verified artifact loader and exercise the lifetime
of simultaneously active published modules.

- [x] G01 — Normalize and validate optional directory rules in INI and
  JSON and verify that every configured module belongs to the policy.
- [x] G02 — Apply the policy to the shared registry and test symbol and
  STATIC isolation between two simultaneously active published HRBs.
- [x] G03 — Run the native suites on Windows and WSL2 and document the
  publication and trust model.

The native suite (`scripts/test-hbbridge.ps1`) passed with 1,168 checks on
Windows and 1,172 on WSL2, with zero failures. The contract fixture held
two published HRBs active concurrently. Each resolved its own helper and
kept an independent STATIC counter through the staggered release.
See the [directory policy](docs/addon-publication.md#restrict-published-addon-directories).

## Previous packages

- [010 — Published addon metadata](docs/validation/package-010.md)
- [009 — Upstream NETIO RPC modules](docs/validation/package-009.md)
- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
