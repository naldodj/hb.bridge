# Package 008 — Addon catalog file

[Português](package-008.pt-BR.md) · [Active package](../../WIP.md)

The package added `AddonCatalogFile` in the host INI and
`addonCatalogFile` in JSON. A dedicated INI holds published entries
and optional addon runtime settings. Relative paths are resolved from
their declaring files. An existing inline catalog can still be used.
See the [publication guide](../addon-publication.md#store-the-catalog-in-a-dedicated-ini).

Native tests passed 1,061 checks on Windows and 1,065 on WSL2. The
Windows loopback fixture executed a published addon over TCP and gzip
HTTP. The split deployment reported five entries and its configured
cache settings through `--config-info`.

The package was integrated in [PR #6](https://github.com/naldodj/hb.bridge/pull/6).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/101ab7e6b1d6144cb32ff0da78d85e41be0aaacd/WIP.md)
records D01–D03.
