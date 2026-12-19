# Package 005: addon catalog

[Português](package-005.pt-BR.md) · [Active package](../../WIP.md)

The package added an INI and JSON catalog for installed HRBs. The operator
publishes a logical name, version, artifact and entry contract. `ADDON.List`
reports eligible public entries, and `ADDON.Execute` resolves the artifact and
configured action by name. The compatibility modes support migration of
existing module-path callers. See the [addon publication guide](../addon-publication.md).

- A01–A02 covered strict configuration, catalog discovery and execution, path
  validation and compatibility on Windows and Linux.
- A03–A04 recorded native suite results, the controlled turnover fixture over
  TCP and HTTP, real protected MSSQL and HTTP authentication.
- A05 confirmed the published names `turnover` and `turnover-report` on both
  FWWebEx transports through employee detail. See the
  [acceptance results](../acceptance.md#package-005--addon-catalog-on-2026-12-13).

The catalog implementation was integrated in [PR #2](https://github.com/naldodj/hb.bridge/pull/2).
The [follow-up PR](https://github.com/naldodj/hb.bridge/pull/3) contains the TLPP
changes and final acceptance record. The
[package checklist](https://github.com/naldodj/hb.bridge/blob/381a4e5b2805272a65e4ab091887c7db2b01007a/WIP.md)
preserves the original scope.
