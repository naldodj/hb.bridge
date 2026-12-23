# Package 010 — Published addon metadata

[Português](package-010.pt-BR.md) · [Active package](../../WIP.md)

The package introduced optional catalog descriptions, parameter types,
version 1 service dependencies and additional channel permissions.
Discovery and named execution use those rules. When a rule is enforced,
the catalog uses `auto` or `catalog` mode.
See the [addon contract](../addon-publication.md#describe-the-addon-contract).

Native suites passed 1,118 checks on Windows and 1,122 on WSL2. A local
SQLite fixture verified common discovery, execution and error responses
over NETIO, Protheus TCP and HTTP.

The package was integrated in [PR #8](https://github.com/naldodj/hb.bridge/pull/8).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/ce36260de85188728a0c4998b37c7bc01e192f8f/WIP.md)
records F01–F03.
