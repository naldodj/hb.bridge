# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 012 — Published HRB lifecycle

Verify replacement, cache expiry and unload while published addons are in
use. Document deployment and the conditions that warrant process isolation.

- [x] H01 — Verify replacement during an active call with the cache enabled
  and disabled, and ensure a late cache rejection preserves a newer snapshot.
- [x] H02 — Verify unload after an execution error and graceful stop with an
  active published addon over loopback Protheus TCP.
- [x] H03 — Run the native suites on Windows and WSL2 and document the
  deployment and process isolation decision.

The native suite (`scripts/test-hbbridge.ps1`) passed with 1,183 checks on
Windows and 1,187 on WSL2, with zero failures. An active call completed on
the original HRB while a second call executed the replacement in both cache
modes. Late rejection preserved the replacement snapshot. Protheus TCP stop
closed admission, drained the active worker and returned after HRB unload.
The exit observer uses an HRB without module statics so VM reuse cannot
suppress the observation. See [replacement and rollback](docs/addon-publication.md#replace-or-roll-back-a-published-hrb).

## Previous packages

- [011 — Addon directory policy](docs/validation/package-011.md)
- [010 — Published addon metadata](docs/validation/package-010.md)
- [009 — Upstream NETIO RPC modules](docs/validation/package-009.md)
- [008 — Addon catalog file](docs/validation/package-008.md)
- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
