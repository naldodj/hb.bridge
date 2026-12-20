# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 008 — Addon catalog file

Allow the main hbBridge configuration to reference a dedicated INI for
published addons and their runtime settings.

- [x] D01 — Resolve the referenced INI at startup. Support legacy inline
  catalogs and validate settings, paths, and a single source of catalog entries.
- [x] D02 — Run configuration and service regressions in Windows and WSL2.
- [x] D03 — Migrate the five installed example entries and validate the
  external catalog and the effective cache settings on Windows.

Windows passed 1,061 checks and WSL2 passed 1,065. A Windows loopback
smoke test executed a published addon from the external INI over TCP and
gzip HTTP with the cache enabled and disabled. The deployed configuration
was split and its five entries and cache settings passed `--config-info`.

## Previous packages

- [007 — Optional HRB byte cache](docs/validation/package-007.md)
- [006 — HRB loader benchmark](docs/validation/package-006.md)
- [005 — Addon catalog](docs/validation/package-005.md)
