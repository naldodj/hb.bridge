# Package 004: portable credential protection

[Português](package-004.pt-BR.md) · [Active package](../../WIP.md)

Package 004 delivered the authenticated password envelope for structured MSSQL
profiles, the external file-key provider, connection testing and the local
password-update utility. Existing SQL authentication forms remain supported.
Credential resolution stays in the server. See the [credential guide](../credentials.md).

- C01–C03 covered the Harbour/C/Zig ABI, secure entropy, key lifecycle,
  portability, SQL profile binding and sanitized failures. Protected MSSQL
  queries passed on Windows and from WSL against SQL Server on Windows.
- C04 covered interactive password update, permission and metadata preservation,
  concurrent edits and recovery. Successful publication was validated on NTFS
  with audit privilege and on native WSL ext4.
- C05–C06 recorded concurrent TCP/HTTP failures, read-only MSSQL under a
  transient unprivileged systemd unit, Windows direct-path and linked-path checks,
  and the installation verification procedure for each operator's service identity.
  See [acceptance results](../acceptance.md#package-004--sql-credential-acceptance-through-2026-12-12).

The package was integrated in `main` as rebased commits. The final
[package checklist on GitHub](https://github.com/naldodj/hb.bridge/blob/b5b22371feee22c6bc1a674a51641a79b3793a25/WIP.md)
preserves the detailed engineering history. Protection for NETIO, administration,
HTTP and TLPP clients, optional vaults and channel TLS remain separately scoped.
