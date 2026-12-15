# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 005: addon catalog

Publish installed Harbour HRBs under logical names and versions. The server
chooses the installed module and, for the example bundle, its action. Addons
remain trusted code installed by the operator.

- [x] A01: Parse and validate the catalog and module mode in server
  configuration. Keep existing installations usable with the default mode.
- [x] A02: Resolve published names in `ADDON.Execute` and expose enabled
  entries through `ADDON.List` under the execution permission. Validate
  artifacts under the configured root on Windows and Linux. Preserve the
  direct HRB contract and the example bundle action envelope.
- [x] A03: Validate configuration, discovery, execution, unavailable and
  disabled entries, legacy compatibility and path refusals. Exercise the
  controlled turnover addon by its published name over TCP and HTTP.
  The native suites passed on Windows and WSL. An isolated Windows product
  run confirmed the published catalog, HTTP credentials and controlled
  turnover through both transports against protected MSSQL.
- [x] A04: Document configuration, migration, discovery and test evidence
  in both languages. See [acceptance results](docs/acceptance.md#package-005--addon-catalog-on-2026-12-13).
- [x] A05: Confirm the published names `turnover` and `turnover-report`
  in the FWWebEx fixture and monthly report over TCP and HTTP.
  The TLPP calls now use the published names. Isolated AppServer compilation,
  controlled CLI calls and both markup checks passed. The operator confirmed
  both examples in the TCP and HTTP FWWebEx entries. The screenshots show
  the fixture summary and employee view, and employee detail in the monthly
  report. See the [acceptance results](docs/acceptance.md#package-005--addon-catalog-on-2026-12-13).

Loader caching, native DLL/SO addons, live catalog reload and per-addon
authorization remain separate roadmap items. See the
[addon publication guide](docs/addon-publication.md).

## Previous package

Package 004 delivered protected MSSQL credentials and the local credential
utility within the recorded Windows and Linux scopes. See the
[package history](docs/validation/package-004.md).
